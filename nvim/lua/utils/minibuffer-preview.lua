local M = {}
local debounce_ms = 80
local path_tail_components = 2

---Shorten middle directories while keeping the first and last path components.
---@param path string Relative path to display.
---@return string shortened Display path.
function M.shorten_path(path)
  local parts = vim.split(path, "/", { plain = true })
  for i = 2, #parts - path_tail_components do
    parts[i] = vim.fn.strcharpart(parts[i], 0, parts[i]:sub(1, 1) == "." and 2 or 1)
  end
  return table.concat(parts, "/")
end

---Highlight a single displayed line using its filename's parser.
---@param text string Displayed line.
---@param path string? Filename used to detect the language.
---@return table[] segments Highlighted text segments.
function M.grep_highlights(text, path)
  local ft = path and path ~= "" and vim.filetype.match({ filename = path })
  local lang = ft and (vim.treesitter.language.get_lang(ft) or ft)
  if not lang or #vim.api.nvim_get_runtime_file("parser/" .. lang .. ".*", false) == 0 then
    return { { text = text, hl = "Normal" } }
  end
  vim.treesitter.language.add(lang)
  local query = vim.treesitter.query.get(lang, "highlights")
  if not query then
    return { { text = text, hl = "Normal" } }
  end
  local parser = vim.treesitter.get_string_parser(text, lang)
  local tree = parser:parse()[1]
  local captures, edges = {}, { 0, #text }
  for id, node, metadata in query:iter_captures(tree:root(), text, 0, 1) do
    local name = query.captures[id]
    local range = vim.treesitter.get_range(node, text, metadata and metadata[id])
    local row, first, last_row, last = range[1], range[2], range[4], range[5]
    if row == 0 and name:sub(1, 1) ~= "_" and name ~= "spell" and name ~= "conceal" then
      last = last_row > 0 and #text or math.min(last, #text)
      if first < last then
        captures[#captures + 1] = { first, last, "@" .. name .. "." .. lang }
        edges[#edges + 1], edges[#edges + 2] = first, last
      end
    end
  end
  table.sort(edges)
  local segments = {}
  for i = 2, #edges do
    local first, last = edges[i - 1], edges[i]
    if first < last then
      local hl = "Normal"
      for _, capture in ipairs(captures) do
        if capture[1] <= first and capture[2] >= last then
          hl = capture[3]
        end
      end
      segments[#segments + 1] = { text = text:sub(first + 1, last), hl = hl }
    end
  end
  return segments
end

---Overlay FFF's zero-based, end-exclusive byte ranges on syntax segments.
---@param segments table[] Syntax-highlighted segments.
---@param ranges number[][]? FFF match ranges in the displayed line.
---@return table[] segments Segments with search matches highlighted.
local function match_highlights(segments, ranges)
  local text = table.concat(vim.tbl_map(function(segment)
    return segment.text
  end, segments))
  -- FFF can report offsets from bytes before lossy UTF-8 conversion.
  if text:find("\239\191\189", 1, true) then
    return segments
  end
  for _, range in ipairs(ranges or {}) do
    local first, last = range[1], range[2]
    if first < 0 or last < first or last > #text then
      return segments
    end
    for _, offset in ipairs({ first, last }) do
      local byte = text:byte(offset + 1)
      if byte and byte >= 128 and byte < 192 then
        return segments
      end
    end
  end
  local result, offset = {}, 0
  for _, segment in ipairs(segments) do
    local edges = { offset, offset + #segment.text }
    for _, range in ipairs(ranges or {}) do
      local first, last = math.max(offset, range[1]), math.min(offset + #segment.text, range[2])
      if first < last then
        edges[#edges + 1], edges[#edges + 2] = first, last
      end
    end
    table.sort(edges)
    for i = 2, #edges do
      local first, last = edges[i - 1], edges[i]
      if first < last then
        local hl = segment.hl
        for _, range in ipairs(ranges or {}) do
          if range[1] <= first and range[2] >= last then
            hl = "IncSearch"
            break
          end
        end
        result[#result + 1] = { text = segment.text:sub(first - offset + 1, last - offset), hl = hl }
      end
    end
    offset = offset + #segment.text
  end
  return result
end

---Add live previews to a select session, restoring the original buffer and view on close.
---@param opts minibuffer.core.SelectSessionOpts Select options, modified in place.
---@param resolve fun(item: any): integer?, integer? Resolve an item to a buffer and optional 1-based line.
---@param target_window? fun(active: integer|nil): integer? Choose the window to preview in at session start.
---@return minibuffer.core.SelectSessionOpts opts The modified options.
function M.attach(opts, resolve, target_window)
  local start, change, close, fetch = opts.on_start, opts.on_change, opts.on_close, opts.fetch_fn
  local generation, state, session = 0, nil, nil

  ---Restore the saved buffer and view when the displayed buffer is safe to replace.
  ---@param current {win: integer, buf: integer, view: table}
  local function restore_view(current)
    if not vim.api.nvim_win_is_valid(current.win) or not vim.api.nvim_buf_is_valid(current.buf) then
      vim.notify("Cannot restore minibuffer preview: original window or buffer no longer exists", vim.log.levels.WARN)
      return
    end
    local shown = vim.api.nvim_win_get_buf(current.win)
    if shown ~= current.buf and (vim.bo[shown].modified or vim.bo[shown].bufhidden ~= "") then
      vim.notify("Cannot restore minibuffer preview: displayed buffer is modified or unsafe", vim.log.levels.WARN)
      return
    end
    vim.api.nvim_win_set_buf(current.win, current.buf)
    vim.api.nvim_win_call(current.win, function()
      vim.fn.winrestview(current.view)
    end)
  end

  ---Invalidate pending previews and restore the saved window state.
  local function restore()
    local current = state
    state = nil
    generation = generation + 1
    if current then
      restore_view(current)
    end
  end

  ---Schedule a preview, discarding stale requests and leaving unsafe buffers untouched.
  ---@param item any|nil Current item, or nil to restore the saved view.
  local function preview(item)
    generation = generation + 1
    local id, current = generation, state
    vim.defer_fn(function()
      if not current or state ~= current or id ~= generation or current.session._closed then
        return
      end
      local ok, err = xpcall(function()
        if not item then
          restore_view(current)
          return
        end
        if not vim.api.nvim_win_is_valid(current.win) then
          return
        end
        local buf, line = resolve(item)
        if not buf then
          return
        end
        local shown = vim.api.nvim_win_get_buf(current.win)
        if
          shown ~= buf and (vim.bo[shown].modified or vim.bo[shown].bufhidden ~= "" or vim.bo[buf].bufhidden ~= "")
        then
          if not current.warned then
            vim.notify("Minibuffer preview skipped: displayed buffer is modified or unsafe", vim.log.levels.WARN)
            current.warned = true
          end
          return
        end
        vim.fn.bufload(buf)
        vim.api.nvim_win_set_buf(current.win, buf)
        local count = vim.api.nvim_buf_line_count(buf)
        vim.api.nvim_win_set_cursor(current.win, { math.max(1, math.min(line or 1, count)), 0 })
        vim.api.nvim_win_call(current.win, function()
          vim.cmd("normal! zz")
        end)
      end, debug.traceback)
      if not ok then
        vim.notify("Minibuffer preview failed: " .. err, vim.log.levels.ERROR)
      end
    end, debounce_ms)
  end

  ---Invalidate pending previews as soon as a new fetch begins.
  ---@param input string Search query.
  ---@param cb fun(items: table[]|nil, err: string|nil) Result callback.
  opts.fetch_fn = function(input, cb)
    generation = generation + 1
    fetch(input, cb)
  end
  opts.on_start = function(current_session, keyset)
    restore()
    session = current_session
    local active = require("minibuffer").get_active_window()
    local win = target_window and target_window(active) or active
    if win and vim.api.nvim_win_is_valid(win) then
      state = { win = win, buf = vim.api.nvim_win_get_buf(win), session = current_session }
      state.view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
    else
      vim.notify("Minibuffer preview window no longer exists", vim.log.levels.WARN)
    end
    if start then
      start(current_session, keyset)
    end
    preview(current_session:get_selected())
  end
  opts.on_change = function(input, item)
    if change then
      change(input, item)
    end
    preview(item)
  end
  opts.on_close = function()
    if session and not session._closed then
      return
    end
    local ok, err = xpcall(restore, debug.traceback)
    if not ok then
      vim.notify("Minibuffer preview restore failed: " .. err, vim.log.levels.ERROR)
    end
    if close then
      close()
    end
  end
  return opts
end

---Find a buffer for a path or add an unlisted buffer without loading it.
---@param path string
---@return integer bufnr
function M.buffer(path)
  local existing = vim.fn.bufnr(path)
  if existing ~= -1 then
    return existing
  end
  local buf = vim.fn.bufadd(path)
  vim.bo[buf].buflisted = false
  return buf
end

---Run an fff integration with previews in the active window.
---@param kind 'file_search'|'content_search'
---@param opts? (minibuffer.integrations.FFFindOpts|minibuffer.integrations.FFFGrepOpts)&{initial_query?: string}
function M.fff(kind, opts)
  opts = opts or {}
  local cwd = vim.fn.fnamemodify(opts.cwd or vim.fn.getcwd(), ":p")
  local minibuffer = require("minibuffer")
  local select = minibuffer.select
  minibuffer.select = function(selection, force)
    local format = selection.format_fn
    local highlights = setmetatable({}, { __mode = "k" })
    ---Prepend a file or directory icon to an FFF result.
    ---@param item table? FFF result.
    ---@return table[] segments Formatted result segments.
    selection.format_fn = function(item)
      local segments = format(item)
      if item then
        segments[1].text = M.shorten_path(item.relative_path)
        local icon, hl = require("mini.icons").get(item.is_dir and "directory" or "file", item.relative_path)
        table.insert(segments, 1, { text = icon .. " ", hl = hl })
        if kind == "content_search" then
          if not highlights[item] then
            highlights[item] = match_highlights(
              M.grep_highlights(item.line_content, item.relative_path),
              not item.is_binary_content and item.match_ranges or nil
            )
          end
          segments[3] = { text = ": ", hl = "Comment" }
          vim.list_extend(segments, highlights[item])
        end
      end
      return segments
    end
    local fetch, start, close = selection.fetch_fn, selection.on_start, selection.on_close
    local session
    local mode = opts.mode or "regex"
    local initial_query = opts.initial_query
    local page, resuming
    if kind == "content_search" then
      ---Show the search mode and whether more results can be loaded.
      ---@param ctx table Select session context.
      ---@return table[] footer Footer segments.
      selection.footer_fn = function(ctx)
        local more = page and page.offset ~= 0 and " C-l load more" or ""
        return {
          { #ctx.items .. " items, " .. mode .. " mode", "Normal" },
          { more .. " C-t toggle-mode, C-x toggle, C-a toggle-all, C-y accept, C-n next, C-p prev", "Comment" },
        }
      end
    end
    ---Release cached result highlights when the picker closes.
    selection.on_close = function()
      highlights = setmetatable({}, { __mode = "k" })
      if close then
        close()
      end
    end
    ---Capture the active session for fetch cancellation.
    ---@param current table Active select session.
    ---@param keyset function Session keymap setter.
    selection.on_start = function(current, keyset)
      session = current
      if start then
        start(current, keyset)
      end
      if kind == "content_search" then
        if initial_query then
          current._input = initial_query
          initial_query = nil
        end
        if page then
          resuming = true
          current:refresh_results()
          resuming = false
        end
        keyset("i", "<C-t>", function()
          local modes = { plain = "regex", regex = "fuzzy", fuzzy = "plain" }
          mode = modes[mode]
          current:refresh_results()
          current:render()
        end)
        keyset("i", "<C-l>", function()
          if page and page.offset ~= 0 and not page.loading then
            page.load()
          end
        end)
      end
    end
    ---Delay FFF searches until input stops changing.
    ---@param input string Search query.
    ---@param cb fun(items: table[]|nil, err: string|nil) Result callback.
    selection.fetch_fn = function(input, cb)
      local current = session
      local generation = current._fetch_generation
      local previous = resuming and page and page.input == input and #page.items > 0 and page or nil
      local index, scroll, selected = current._current_index, current._scroll_offset, current._selected_indices
      page = nil
      cb(previous and previous.items or {})
      if previous and index > 0 then
        current._current_index, current._scroll_offset, current._selected_indices = index, scroll, selected
      end
      if kind == "content_search" then
        local search = previous or { input = input, offset = 0, loading = false, items = {} }
        search.loading = false
        page = search
        ---Load one page on the next event loop turn, discarding stale searches.
        function search.load()
          search.loading = true
          vim.schedule(function()
            if current._closed or current._fetch_generation ~= generation or page ~= search then
              return
            end
            local offset = search.offset
            local ok, result = xpcall(function()
              return require("fff").content_search(input, {
                cwd = cwd,
                mode = mode,
                smart_case = opts.smart_case,
                file_offset = offset,
                max_matches_per_file = 0,
              })
            end, debug.traceback)
            search.loading = false
            if not ok then
              vim.notify("FFF search failed: " .. result, vim.log.levels.ERROR)
              return
            end
            if result.regex_fallback_error then
              vim.notify("FFF regex fallback: " .. result.regex_fallback_error, vim.log.levels.WARN)
            end
            search.offset = result.next_file_offset
            if search.offset ~= 0 and search.offset <= offset then
              search.offset = 0
              vim.notify("FFF pagination stopped: file offset did not advance", vim.log.levels.ERROR)
            end
            vim.list_extend(search.items, result.items)
            -- The select callback resets navigation and multi-selection; preserve them when appending.
            local index, scroll, selected = current._current_index, current._scroll_offset, current._selected_indices
            cb(search.items)
            if offset ~= 0 and index > 0 then
              current._current_index, current._scroll_offset, current._selected_indices = index, scroll, selected
            end
          end)
        end
        if not previous then
          vim.defer_fn(function()
            if not current._closed and current._fetch_generation == generation and page == search then
              search.load()
            end
          end, debounce_ms)
        end
      else
        vim.defer_fn(function()
          if current._closed or current._fetch_generation ~= generation then
            return
          end
          local ok, err = xpcall(function()
            fetch(input, cb)
          end, debug.traceback)
          if not ok then
            vim.notify("FFF search failed: " .. err, vim.log.levels.ERROR)
            cb({})
          end
        end, debounce_ms)
      end
    end
    M.attach(selection, function(item)
      local path = vim.fs.joinpath(cwd, item.relative_path)
      if vim.fn.isdirectory(path) == 1 then
        return nil
      end
      return M.buffer(path), item.line_number
    end)
    return select(selection, force)
  end
  local ok, err = xpcall(function()
    require("minibuffer.integrations.fff")[kind](opts)
  end, debug.traceback)
  minibuffer.select = select
  if not ok then
    error(err)
  end
end

return M
