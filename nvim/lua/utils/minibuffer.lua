if vim.g.vscode then
  return
end

require("vim._core.ui2").enable({ enable = true, msg = { targets = "msg" } })
vim.g.minibuffer = {
  cmd = { enabled = false, autotrigger = true, dynamic_height = false, max_height = 15 },
  dynamic_window_resize = false,
}
vim.pack.add({ Config.gh("simifalaye/minibuffer.nvim") })

local minibuffer = require("minibuffer")
local select = minibuffer.select

---Convert a location picker item into a quickfix entry.
---@param item any Picker item.
---@param prompt string Picker prompt.
---@param cwd string Directory for relative paths.
---@return table? entry Quickfix entry, or nil for unsupported items.
local function quickfix_item(item, prompt, cwd)
  if type(item) == "string" then
    if prompt ~= "Files: " and prompt ~= "Git Files: " then
      return nil
    end
    return { filename = item:sub(1, 1) == "/" and item or vim.fs.joinpath(cwd, item), lnum = 1, col = 1 }
  end
  if type(item) ~= "table" then
    return nil
  end
  if item.quickfix then
    local entry = item.quickfix
    if
      (entry.bufnr and entry.bufnr > 0 and vim.api.nvim_buf_is_valid(entry.bufnr))
      or (entry.filename and entry.filename ~= "")
    then
      return entry
    end
    return nil
  end
  if
    not vim.tbl_contains(
      { "Grep: ", "Buffers: ", "Oldfiles: ", "Marks: ", "Buffer Diagnostics: ", "Workspace Diagnostics: " },
      prompt
    )
  then
    return nil
  end
  local path = item.file or item.path
  if not (item.bufnr and item.bufnr > 0) and (not path or path == "") then
    return nil
  end
  local diagnostic = item.severity ~= nil and item.message ~= nil
  return {
    bufnr = item.bufnr and item.bufnr > 0 and item.bufnr or nil,
    filename = path and path ~= "" and (path:sub(1, 1) == "/" and path or vim.fs.joinpath(cwd, path)) or nil,
    lnum = diagnostic and item.lnum + 1 or item.line or item.lnum or 1,
    col = diagnostic and item.col + 1 or item.col or 1,
    text = item.text or item.message or "",
    type = diagnostic and ({ "E", "W", "I", "N" })[item.severity] or nil,
  }
end

---Append selected or filtered location results to the current quickfix list.
---@param session minibuffer.core.SelectSession Active picker session.
---@param all boolean Whether to add all filtered results instead of the selection.
---@param cwd string Directory for relative paths.
---@param loading? fun(): boolean Whether a streaming search is active.
local function add_quickfix(session, all, cwd, loading)
  local ctx = session:get_ctx()
  if ctx.loading or (all and loading and loading()) then
    vim.notify("Minibuffer results are still loading", vim.log.levels.WARN)
    return
  end
  local items = {}
  if all then
    items = ctx.items
  elseif #ctx.selected_indices > 0 then
    for _, index in ipairs(ctx.selected_indices) do
      items[#items + 1] = ctx.items[index]
    end
  elseif session:get_selected() then
    items = { session:get_selected() }
  end

  local entries = {}
  for _, item in ipairs(items) do
    local entry = quickfix_item(item, session.prompt, cwd)
    if entry then
      entries[#entries + 1] = entry
    end
  end
  if #entries == 0 then
    vim.notify("No location results to add to quickfix", vim.log.levels.WARN)
    return
  end
  if vim.fn.setqflist({}, "a", { items = entries }) ~= 0 then
    vim.notify("Could not add minibuffer results to quickfix", vim.log.levels.ERROR)
    return
  end
  local skipped = #items - #entries
  vim.notify(("Added %d quickfix entries%s"):format(#entries, skipped > 0 and (", skipped " .. skipped) or ""))
end

---Start a select session with quickfix and clipboard shortcuts and Tab multi-selection.
---@param opts minibuffer.core.SelectSessionOpts|nil
---@param force boolean|nil
---@return boolean started
minibuffer.select = function(opts, force)
  if opts then
    local cwd = opts.quickfix_cwd or vim.fn.getcwd()
    if opts.prompt == "Quickfix List: " or opts.prompt == "Location List: " then
      local list = opts.prompt == "Quickfix List: " and vim.fn.getqflist() or vim.fn.getloclist(0)
      local valid = vim.tbl_filter(function(entry)
        return entry.valid == 1
      end, list)
      opts.filter_fn = function(ctx)
        if ctx.input == "" then
          return ctx.items
        end
        local candidates = vim.tbl_map(function(item)
          return { item = item, text = table.concat({ item.file, tostring(item.lnum), item.text }, " ") }
        end, ctx.items)
        return vim.tbl_map(function(candidate)
          return candidate.item
        end, vim.fn.matchfuzzy(candidates, ctx.input, { key = "text" }))
      end
      local fetch = opts.fetch_fn
      opts.fetch_fn = function(input, cb)
        fetch(input, function(items, err)
          for index, item in ipairs(items or {}) do
            item.quickfix = valid[index]
          end
          cb(items, err)
        end)
      end
    end
    local on_start = opts.on_start
    opts.on_start = function(session, keyset)
      if on_start then
        on_start(session, keyset)
      end
      keyset("i", "<C-j>", function()
        session:move(1)
      end)
      keyset("i", "<C-k>", function()
        session:move(-1)
      end)
      keyset("i", "<C-q>", function()
        add_quickfix(session, false, cwd, opts.quickfix_loading)
      end)
      keyset("i", "<C-S-q>", function()
        add_quickfix(session, true, cwd, opts.quickfix_loading)
      end)
      keyset("i", "<C-y>", function()
        local item = session:get_selected()
        if item ~= nil then
          local chunks = session.format_fn(item)
          vim.fn.setreg(
            "+",
            table.concat(vim.tbl_map(function(chunk)
              return chunk.text or ""
            end, chunks))
          )
          vim.notify("Copied result to clipboard")
        end
      end)
      if opts.multi then
        keyset("i", "<Tab>", function()
          session:toggle_selection()
          session:move(1)
        end)
      end
    end
  end
  return select(opts, force)
end

vim.ui.select = require("minibuffer.builtin.ui_select")
vim.ui.input = require("minibuffer.builtin.ui_input")
