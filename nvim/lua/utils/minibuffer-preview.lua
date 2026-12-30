local M = {}
local debounce_ms = 80
local path_tail_components = 2
local max_preview_bytes = 1024 * 1024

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

---Overlay byte ranges on formatted segments while retaining their other highlights.
---@param segments table[] Formatted result segments.
---@param ranges number[][] Zero-based, end-exclusive byte ranges.
---@return table[] segments Segments with matches highlighted.
local function match_highlights(segments, ranges)
  local result, offset = {}, 0
  for _, segment in ipairs(segments) do
    local edges = { offset, offset + #segment.text }
    for _, range in ipairs(ranges) do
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
        for _, range in ipairs(ranges) do
          if range[1] <= first and range[2] >= last then
            hl = { segment.hl, "DiagnosticWarn" }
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
---@param resolve fun(item: any): integer|string|nil, integer? Resolve an item to a buffer or path and optional 1-based line.
---@param target_window? fun(active: integer|nil): integer? Choose the window to preview in at session start.
---@return minibuffer.core.SelectSessionOpts opts The modified options.
function M.attach(opts, resolve, target_window)
  local start, change, close, fetch = opts.on_start, opts.on_change, opts.on_close, opts.fetch_fn
  local generation, state, session = 0, nil, nil

  ---Suppress mini.visits only while preview window transitions fire their events.
  ---@param fn fun() Preview or restore operation.
  local function without_visit(fn)
    local disabled = vim.g.minivisits_disable
    vim.g.minivisits_disable = true
    local ok, err = xpcall(fn, debug.traceback)
    vim.g.minivisits_disable = disabled
    if not ok then
      error(err)
    end
  end

  ---Delete unchanged, hidden preview buffers without touching buffers adopted by the user.
  ---@param current table Preview session state.
  local function cleanup(current)
    for buf, tick in pairs(current.scratch) do
      if not vim.api.nvim_buf_is_valid(buf) then
        current.scratch[buf] = nil
      elseif
        #vim.fn.win_findbuf(buf) == 0
        and not vim.bo[buf].buflisted
        and vim.bo[buf].buftype == "nofile"
        and vim.api.nvim_buf_get_name(buf) == ""
        and vim.api.nvim_buf_get_changedtick(buf) == tick
      then
        vim.api.nvim_buf_delete(buf, {})
        current.scratch[buf] = nil
      end
    end
  end

  ---Restore the saved buffer and view when the displayed buffer is safe to replace.
  ---@param current table Preview session state.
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
    without_visit(function()
      vim.api.nvim_win_set_buf(current.win, current.buf)
      vim.api.nvim_win_call(current.win, function()
        vim.fn.winrestview(current.view)
      end)
    end)
  end

  ---Invalidate pending previews and restore the saved window state.
  local function restore()
    local current = state
    state = nil
    generation = generation + 1
    if current then
      local ok, err = xpcall(function()
        restore_view(current)
      end, debug.traceback)
      cleanup(current)
      if not ok then
        error(err)
      end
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
        local target, line = resolve(item)
        if not target then
          return
        end
        local buf = type(target) == "number" and target or -1
        local loaded = buf ~= -1 and vim.api.nvim_buf_is_loaded(buf)
        local shown = vim.api.nvim_win_get_buf(current.win)
        if
          shown ~= buf
          and (vim.bo[shown].modified or vim.bo[shown].bufhidden ~= "" or (loaded and vim.bo[buf].bufhidden ~= ""))
        then
          if not current.warned then
            vim.notify("Minibuffer preview skipped: displayed buffer is modified or unsafe", vim.log.levels.WARN)
            current.warned = true
          end
          return
        end
        if not loaded then
          local path = type(target) == "string" and target or vim.api.nvim_buf_get_name(buf)
          local stat, stat_err = vim.uv.fs_stat(path)
          if not stat then
            error("Cannot stat " .. path .. ": " .. stat_err)
          end
          if stat.type ~= "file" then
            error("Cannot preview non-file: " .. path)
          end
          local file, open_err = io.open(path, "r")
          if not file then
            error("Cannot open " .. path .. ": " .. open_err)
          end
          local data, read_err = file:read(max_preview_bytes + 1)
          local closed, close_err = file:close()
          if read_err then
            error("Cannot read " .. path .. ": " .. read_err)
          end
          if not closed then
            error("Cannot close " .. path .. ": " .. close_err)
          end
          data = data or ""
          -- shortcut: skip files over 1 MiB; use asynchronous range reads to preview large files.
          if #data > max_preview_bytes then
            restore_view(current)
            vim.notify("Minibuffer preview skipped: file exceeds 1 MiB: " .. path, vim.log.levels.WARN)
            return
          end
          local lines = vim.split(data:gsub("^\239\187\191", ""), "\n", { plain = true })
          if #lines > 1 and lines[#lines] == "" then
            table.remove(lines)
          end
          for i, text in ipairs(lines) do
            lines[i] = text:gsub("\r$", "")
          end
          local ft = vim.filetype.match({ filename = path })
          buf = vim.api.nvim_create_buf(false, true)
          current.scratch[buf] = vim.api.nvim_buf_get_changedtick(buf)
          vim.bo[buf].bufhidden = ""
          vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
          current.scratch[buf] = vim.api.nvim_buf_get_changedtick(buf)
          vim.bo[buf].modifiable = false
          if ft then
            -- Setting filetype would run LSP and ftplugin autocmds on the scratch buffer.
            vim.bo[buf].syntax = ft
            local lang = vim.treesitter.language.get_lang(ft) or ft
            if #vim.api.nvim_get_runtime_file("parser/" .. lang .. ".*", false) > 0 then
              vim.treesitter.start(buf, lang)
            end
          end
        end
        without_visit(function()
          vim.api.nvim_win_set_buf(current.win, buf)
          local count = vim.api.nvim_buf_line_count(buf)
          vim.api.nvim_win_set_cursor(current.win, { math.max(1, math.min(line or 1, count)), 0 })
          vim.api.nvim_win_call(current.win, function()
            vim.cmd("normal! zz")
          end)
        end)
      end, debug.traceback)
      local cleaned, cleanup_err = xpcall(function()
        cleanup(current)
      end, debug.traceback)
      if not ok then
        vim.notify("Minibuffer preview failed: " .. err, vim.log.levels.ERROR)
      end
      if not cleaned then
        vim.notify("Minibuffer preview cleanup failed: " .. cleanup_err, vim.log.levels.ERROR)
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
      state = { win = win, buf = vim.api.nvim_win_get_buf(win), session = current_session, scratch = {} }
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

---Find an existing buffer for a path without creating or loading one.
---@param path string File path.
---@return integer|string target Existing buffer or the original path.
function M.buffer(path)
  local buf = vim.fn.bufnr(path)
  if buf ~= -1 and vim.api.nvim_buf_get_name(buf) == vim.fn.fnamemodify(path, ":p") then
    return buf
  end
  return path
end

---Run a built-in picker with live previews and syntax-highlighted grep results.
---Press Ctrl-Space to fuzzy-filter the currently shown results; repeat to narrow further.
---Refinement resets the query and marks, cannot be undone, and does not search newly added files.
---@param kind 'files'|'live-grep' Built-in picker name.
---@param initial_query? string Initial grep query.
function M.builtin(kind, initial_query)
  local cwd = vim.fn.getcwd()
  local minibuffer = require("minibuffer")
  local select = minibuffer.select
  minibuffer.select = function(opts, force)
    opts.quickfix_cwd = cwd
    local start = opts.on_start
    local refined, session, completed_input
    local cached_input, match_cache, search, wrapped_session, resume_search, search_status
    opts.quickfix_loading = function()
      return search ~= nil
    end
    local candidates, project_loading, project_callback
    local visit_bonus = {}
    local refinement_count = 0
    local parsed_input, parsed_query, parsed_rules, parsed_error, has_include

    ---Split the search input and compile its space-separated path globs.
    ---@param input string Picker input.
    ---@return string query Search text before the separator.
    ---@return table[] rules Ordered glob rules.
    ---@return boolean invalid Whether any glob is invalid.
    local function parse_input(input)
      if input ~= parsed_input then
        parsed_input = input
        local globs
        parsed_query, globs = input:match("^(.-)%s+%-%-%s+(.*)$")
        if not parsed_query then
          globs = input:match("^%-%-%s+(.*)$")
          parsed_query = globs and "" or input
        end
        parsed_rules, parsed_error, has_include = {}, false, false
        if globs then
          local words, word, escaped = {}, {}, false
          for i = 1, #globs do
            local char = globs:sub(i, i)
            if escaped then
              word[#word + 1] = char:match("%s") and char or "\\" .. char
              escaped = false
            elseif char == "\\" then
              escaped = true
            elseif char:match("%s") then
              if #word > 0 then
                words[#words + 1] = table.concat(word)
                word = {}
              end
            else
              word[#word + 1] = char
            end
          end
          if escaped then
            parsed_error = true
          end
          if #word > 0 then
            words[#words + 1] = table.concat(word)
          end
          for _, glob in ipairs(words) do
            local exclude = glob:sub(1, 1) == "!"
            local pattern = exclude and glob:sub(2) or glob
            has_include = has_include or not exclude
            if pattern == "" then
              parsed_error = true
              break
            end
            local anchored = pattern:sub(1, 1) == "/"
            pattern = pattern:gsub("^/", "")
            local directory = pattern:sub(-1) == "/"
            local base = directory and pattern:sub(1, -2) or pattern
            if not anchored and not base:find("/", 1, true) then
              pattern = "**/" .. pattern
            end
            if directory then
              pattern = pattern .. "**"
            end
            local ok, matcher = pcall(vim.glob.to_lpeg, pattern)
            if not ok then
              parsed_error = true
              break
            end
            parsed_rules[#parsed_rules + 1] = { matcher = matcher, exclude = exclude }
          end
        end
      end
      return parsed_query, parsed_rules, parsed_error
    end

    ---Check ordered path globs, with later matches overriding earlier matches.
    ---@param path string Relative file path.
    ---@return boolean matches Whether the path is allowed.
    local function matches_glob(path)
      if parsed_error then
        return false
      end
      local allowed = not has_include
      for _, rule in ipairs(parsed_rules) do
        local matches = rule.matcher:match(path) ~= nil
        if rule.exclude and not matches then
          for position in path:gmatch("()/") do
            if rule.matcher:match(path:sub(1, position - 1)) then
              matches = true
              break
            end
          end
        end
        if matches then
          allowed = not rule.exclude
        end
      end
      return allowed
    end

    ---Combine listed file buffers, readable recent files and project files, preserving source order.
    ---@param files string[] Project paths relative to cwd.
    ---@return string[] paths Deduplicated paths within cwd.
    local function file_candidates(files)
      local paths, seen = {}, {}
      local root = vim.fs.normalize(cwd, { plain = true })
      local root_prefix = root == "/" and root or root .. "/"
      ---Add an in-cwd path once using its normalized absolute name as the identity.
      ---@param path string File path, absolute or relative to cwd.
      ---@return string? relative Path relative to cwd, or nil if outside it.
      local function add(path)
        local absolute =
          vim.fs.normalize(path:sub(1, 1) == "/" and path or vim.fs.joinpath(cwd, path), { plain = true })
        if absolute:sub(1, #root_prefix) ~= root_prefix then
          return nil
        end
        if seen[absolute] then
          return seen[absolute]
        end
        local relative = absolute:sub(#root_prefix + 1)
        seen[absolute] = relative
        paths[#paths + 1] = relative
        return relative
      end
      -- Put visits first so the empty query needs no sort.
      for rank, path in ipairs(require("mini.visits").list_paths(cwd)) do
        if vim.fn.filereadable(path) == 1 then
          local relative = add(path)
          if relative then
            -- Vim fuzzy scores commonly differ by 5 per path byte; cap the bonus at two bytes.
            visit_bonus[relative] = 10 / math.sqrt(rank)
          end
        end
      end
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        local name = vim.api.nvim_buf_get_name(buf)
        if vim.bo[buf].buflisted and vim.bo[buf].buftype == "" and name ~= "" then
          add(name)
        end
      end
      for _, path in ipairs(vim.v.oldfiles) do
        if path:sub(1, 2) == "~/" then
          path = vim.env.HOME .. path:sub(2)
        end
        local absolute =
          vim.fs.normalize(path:sub(1, 1) == "/" and path or vim.fs.joinpath(cwd, path), { plain = true })
        if absolute:sub(1, #root_prefix) == root_prefix and vim.fn.filereadable(absolute) == 1 then
          add(absolute)
        end
      end
      for _, path in ipairs(files) do
        if path:sub(1, 1) == "/" or path:match("^%.?%./") or path:match("/%.?%./") then
          add(path)
        else
          local absolute = root_prefix .. path
          if not seen[absolute] then
            seen[absolute] = path
            paths[#paths + 1] = path
          end
        end
      end
      return paths
    end

    ---Fetch project files once per picker and deliver the latest pending request.
    ---@param cb fun(items: string[]|nil, err: string|nil) Result callback.
    local function fetch_files(cb)
      if candidates then
        cb(candidates)
        return
      end
      project_callback = cb
      if project_loading then
        return
      end
      project_loading = true
      local ok, err = pcall(vim.system, { "rg", "--files", "--hidden", "--color", "never", "-g", "!.git" }, {
        cwd = cwd,
        text = true,
      }, function(result)
        vim.schedule(function()
          project_loading = false
          local message
          if result.signal ~= 0 or (result.code ~= 0 and result.code ~= 1) then
            message = result.stderr ~= "" and result.stderr
              or ("exit code " .. result.code .. ", signal " .. result.signal)
          else
            candidates = file_candidates(vim.split(result.stdout, "\n", { trimempty = true }))
          end
          project_callback(candidates, message)
        end)
      end)
      if not ok then
        project_loading = false
        cb(nil, tostring(err))
      end
    end

    ---Cancel the active grep and invalidate its pending batches and debounce.
    local function cancel_search()
      local previous = search
      search = nil
      if previous and previous.proc then
        previous.proc:close()
      end
    end

    ---Stream ripgrep results into the current select session in batches.
    ---@param input string Search query.
    ---@param cb fun(items: table[]|nil, err: string|nil)|nil Result callback; nil keeps resumed items and marks.
    local function stream_grep(input, cb)
      cancel_search()
      search_status = nil
      completed_input = input
      if cb then
        cb({})
      end
      local query, _, invalid = parse_input(input)
      if query == "" or invalid then
        return
      end

      local current = { pending = {}, remainder = "", scheduled = false }
      local seen
      if not cb then
        seen = {}
        for _, item in ipairs(session._items) do
          seen[string.format("%s:%d:%d:%s", item.file, item.line, item.col, item.text)] = true
        end
      end
      search = current
      local generation = session._fetch_generation

      ---Append a batch without resetting the selection and marks on each update.
      local function flush()
        current.scheduled = false
        if search ~= current or session._closed or session._fetch_generation ~= generation then
          return
        end
        local pending = current.pending
        current.pending = {}
        if #pending == 0 then
          return
        end
        -- The public fetch callback resets selection and marks on every call, so batches use session internals.
        vim.list_extend(session._items, pending)
        if session._current_index == 0 then
          session._current_index = 1
        end
        session:render()
      end

      ---Queue complete ripgrep output lines for the next display batch.
      ---@param data string Raw stdout chunk.
      local function queue(data)
        local text = current.remainder .. data
        local pos = 1
        while true do
          local last = text:find("\n", pos, true)
          if not last then
            break
          end
          local record = text:sub(pos, last - 1):gsub("\r$", "")
          local file, line, col, content = record:match("^(.-):(%d+):(%d+):(.*)$")
          if file and matches_glob(file) then
            if not seen or not seen[record] then
              current.pending[#current.pending + 1] =
                { file = file, line = tonumber(line), col = tonumber(col), text = content }
            end
          end
          pos = last + 1
        end
        current.remainder = text:sub(pos)
        if #current.pending > 0 and not current.scheduled then
          current.scheduled = true
          vim.defer_fn(flush, 50)
        end
      end

      vim.defer_fn(function()
        if search ~= current or session._closed or session._fetch_generation ~= generation then
          return
        end
        local cmd = {
          "rg",
          "--with-filename",
          "--line-number",
          "--column",
          "--no-heading",
          "--color=never",
          "--no-config",
          "--smart-case",
          "--hidden",
          "--line-buffered",
        }
        vim.list_extend(cmd, { "-g", "!**/.git/**", "--", query })
        local ok, proc = pcall(vim.system, cmd, {
          cwd = cwd,
          text = true,
          stdout = function(err, data)
            if err then
              current.read_error = err
            elseif data then
              queue(data)
            end
          end,
        }, function(result)
          current.proc = nil
          vim.schedule(function()
            if search ~= current or session._closed or session._fetch_generation ~= generation then
              return
            end
            if current.remainder ~= "" then
              queue("\n")
            end
            flush()
            search = nil
            if current.read_error or result.signal ~= 0 or (result.code ~= 0 and result.code ~= 1) then
              local message = current.read_error or result.stderr
              if
                not current.read_error
                and result.signal == 0
                and result.code == 2
                and vim.trim(message or "")
                  == "rg: No files were searched, which means ripgrep probably applied a filter you didn't expect.\n" .. "Running with --debug will show why files are being skipped."
              then
                search_status = "No searchable files in current directory"
                session:render()
              else
                if not message or message == "" then
                  message = "exit code " .. result.code .. ", signal " .. result.signal
                end
                vim.notify("Live grep failed: " .. message, vim.log.levels.ERROR)
              end
            end
          end)
        end)
        if ok then
          current.proc = proc
        else
          search = nil
          vim.notify("Could not start live grep: " .. tostring(proc), vim.log.levels.ERROR)
        end
      end, 100)
    end

    opts.fetch_fn = function(input, cb)
      if refined then
        cb(refined)
      elseif kind == "live-grep" then
        stream_grep(input, cb)
      else
        local generation = session._fetch_generation
        completed_input = nil
        fetch_files(function(items, err)
          if not session._closed and session._fetch_generation == generation then
            if err then
              vim.notify("File search failed: " .. err, vim.log.levels.ERROR)
            else
              completed_input = input
            end
          end
          cb(items, err)
        end)
      end
    end
    opts.filter_fn = function(ctx)
      local query = parse_input(ctx.input)
      local items = vim.tbl_filter(function(item)
        return matches_glob(kind == "files" and item or item.file)
      end, ctx.items)
      if kind == "files" then
        if query == "" then
          return items
        end
        local result = vim.fn.matchfuzzypos(items, query)
        local matches, scores = result[1], result[3]
        local visited = {}
        for i, path in ipairs(matches) do
          local bonus = visit_bonus[path]
          if bonus then
            visited[#visited + 1] = { index = i, score = scores[i] + bonus }
          end
        end
        if #visited == 0 then
          return matches
        end
        table.sort(visited, function(a, b)
          return a.score > b.score or (a.score == b.score and a.index < b.index)
        end)
        local ordered, next_match, next_visit = {}, 1, 1
        while next_match <= #matches or next_visit <= #visited do
          while next_match <= #matches and visit_bonus[matches[next_match]] do
            next_match = next_match + 1
          end
          local visit = visited[next_visit]
          if
            visit
            and (
              next_match > #matches
              or visit.score > scores[next_match]
              or (visit.score == scores[next_match] and visit.index < next_match)
            )
          then
            ordered[#ordered + 1] = matches[visit.index]
            next_visit = next_visit + 1
          elseif next_match <= #matches then
            ordered[#ordered + 1] = matches[next_match]
            next_match = next_match + 1
          end
        end
        return ordered
      end
      if not refined or query == "" then
        return items
      end
      local candidates = vim.tbl_map(function(item)
        return { item = item, text = string.format("%s:%d:%d: %s", item.file, item.line, item.col, item.text) }
      end, items)
      return vim.tbl_map(function(candidate)
        return candidate.item
      end, vim.fn.matchfuzzy(candidates, query, { key = "text" }))
    end
    opts.footer_fn = function(ctx)
      local refinement = refinement_count > 0 and " [" .. refinement_count .. "]" or ""
      local _, _, invalid = parse_input(ctx.input)
      local hint = invalid and "Invalid glob"
        or search_status
        or "C-j/k move | Tab mark | C-y copy | C-q/C-S-q qf selected/all | C-Space refine | -- *.lua !dir/"
      return { { #ctx.items .. " items | " .. hint .. refinement, "Comment" } }
    end
    opts.on_start = function(current, keyset)
      session = current
      if kind == "live-grep" and wrapped_session ~= session then
        wrapped_session = session
        local close = session.close
        ---Stop streaming as soon as the picker closes, before asynchronous cleanup.
        ---@param self minibuffer.core.SelectSession
        session.close = function(self, ...)
          if not self._closed then
            resume_search = search ~= nil
          end
          cancel_search()
          return close(self, ...)
        end
      end
      if kind == "live-grep" and initial_query then
        session._input = initial_query
        initial_query = nil
      end
      if start then
        start(session, keyset)
      end
      if kind == "files" and session._loading and #session._items > 0 then
        session:refresh_results()
      end
      if resume_search then
        resume_search = false
        if not refined and #session._items > 0 then
          stream_grep(session._input, nil)
        end
      end
      keyset("i", "<C-Space>", function()
        if kind == "files" and (session._loading or (not refined and completed_input ~= session._input)) then
          vim.notify("Wait for successful search results before refining", vim.log.levels.INFO)
          return
        end
        if kind == "live-grep" then
          cancel_search()
        end
        refined = vim.list_extend({}, session:get_ctx().items)
        refinement_count = refinement_count + 1
        cached_input, match_cache = nil, nil
        session._input = ""
        vim.api.nvim_buf_set_lines(session._entry.buf, 0, -1, false, { session.prompt })
        session:refresh_results()
      end)
    end
    local format = opts.format_fn
    if kind == "live-grep" then
      local highlights = setmetatable({}, { __mode = "k" })
      opts.format_fn = function(item, shortened)
        local segments = {
          { text = string.format("%s:%d:%d: ", shortened, item.line, item.col), hl = "MinibufferPath" },
        }
        if not highlights[item] then
          highlights[item] = M.grep_highlights(item.text, item.file)
        end
        vim.list_extend(segments, highlights[item])
        return segments
      end
    end
    local base_format = kind == "live-grep" and opts.format_fn or format
    opts.format_fn = function(item)
      local path = kind == "files" and item or item.file
      local shortened = M.shorten_path(path)
      local segments = base_format(kind == "files" and shortened or item, shortened)
      local raw_input = session._input
      local input = parse_input(raw_input)
      if input == "" or (kind == "live-grep" and not refined and completed_input ~= raw_input) then
        return segments
      end
      if cached_input ~= raw_input then
        cached_input, match_cache = raw_input, {}
      end
      if not match_cache[item] then
        local text = kind == "files" and item
          or string.format("%s:%d:%d: %s", item.file, item.line, item.col, item.text)
        local ranges = {}
        if kind == "live-grep" and not refined then
          -- Only literal ASCII queries are highlighted; ripgrep owns regex matching.
          if not input:find("[^a-zA-Z0-9_ ]") then
            local haystack = input:find("[A-Z]") and item.text or item.text:lower()
            local needle = input:find("[A-Z]") and input or input:lower()
            local offset = #text - #item.text - #path + #shortened
            local start = 1
            while true do
              local first, last = haystack:find(needle, start, true)
              if not first then
                break
              end
              ranges[#ranges + 1] = { offset + first - 1, offset + last }
              start = last + 1
            end
          end
        else
          local positions = vim.fn.matchfuzzypos({ text }, input)[2][1] or {}
          -- Map original path bytes to visible bytes; hidden directory characters have no mapping.
          local original_parts = vim.split(path, "/", { plain = true })
          local display_parts = vim.split(shortened, "/", { plain = true })
          local mapping, original_offset, display_offset = {}, 0, 0
          for i, part in ipairs(original_parts) do
            local visible = #display_parts[i]
            for byte = 0, visible - 1 do
              mapping[original_offset + byte] = display_offset + byte
            end
            original_offset = original_offset + #part
            display_offset = display_offset + visible
            if i < #original_parts then
              mapping[original_offset] = display_offset
              original_offset, display_offset = original_offset + 1, display_offset + 1
            end
          end
          for _, position in ipairs(positions) do
            local first, last = vim.fn.byteidx(text, position), vim.fn.byteidx(text, position + 1)
            local displayed = first >= #path and first - #path + #shortened or mapping[first]
            if displayed then
              ranges[#ranges + 1] = { displayed, displayed + last - first }
            end
          end
        end
        match_cache[item] = match_highlights(segments, ranges)
      end
      return match_cache[item]
    end
    M.attach(opts, function(item)
      local path = kind == "files" and item or item.file
      return M.buffer(vim.fs.joinpath(cwd, path)), kind == "live-grep" and item.line or nil
    end)
    if kind == "live-grep" then
      local change, last_input, last_item = opts.on_change
      opts.on_change = function(input, item)
        if input ~= last_input or item ~= last_item then
          last_input, last_item = input, item
          change(input, item)
        end
      end
    end
    return select(opts, force)
  end
  local ok, err = xpcall(function()
    require("minibuffer.builtin." .. kind)({ cwd = cwd })
  end, debug.traceback)
  minibuffer.select = select
  if not ok then
    error(err)
  end
end

return M
