local M = {}

---Show LSP locations with previews, or open a single result directly.
---References containing the original cursor position are excluded.
---@param what table LSP quickfix list, including its items, title and method context.
---@param win integer Window where a result should open.
---@param from integer[] Tag-stack position captured before the LSP request.
---@param tagname string Word captured before the LSP request.
local function lsp_list(what, win, from, tagname)
  if what.context.method == "textDocument/references" then
    local filename = vim.api.nvim_buf_get_name(from[1])
    what.items = vim.tbl_filter(function(entry)
      local same_file = entry.bufnr == from[1] or (entry.filename and entry.filename == filename)
      local starts_before = entry.lnum < from[2] or (entry.lnum == from[2] and entry.col <= from[3])
      local ends_after = entry.end_lnum
        and entry.end_col
        and (entry.end_lnum > from[2] or (entry.end_lnum == from[2] and entry.end_col > from[3]))
      return not (same_file and starts_before and ends_after)
    end, what.items)
  end

  if #what.items == 0 then
    vim.notify("No other references found", vim.log.levels.INFO)
    return
  end

  local items = {}
  for index, entry in ipairs(what.items) do
    local file = entry.filename or (entry.bufnr and entry.bufnr > 0 and vim.api.nvim_buf_get_name(entry.bufnr)) or ""
    local prefix = string.format("%s:%d:%d  ", vim.fn.fnamemodify(file, ":."), entry.lnum, entry.col)
    items[#items + 1] = { index = index, file = file, prefix = prefix, label = prefix .. entry.text, quickfix = entry }
  end

  ---Open a result from the quickfix list, optionally in a split.
  ---@param item {index: integer, label: string}
  ---@param split? 'split'|'vsplit'
  local function open(item, split)
    if not vim.api.nvim_win_is_valid(win) then
      vim.notify("LSP result window no longer exists", vim.log.levels.WARN)
      return
    end
    vim.fn.setqflist({}, " ", what)
    vim.api.nvim_win_call(win, function()
      if
        #what.items == 1
        and what.context.method ~= "textDocument/implementation"
        and what.context.method ~= "textDocument/references"
      then
        vim.fn.settagstack(win, { items = { { tagname = tagname, from = from } } }, "t")
      end
      if split then
        vim.cmd(split)
      end
      vim.cmd("cc " .. item.index)
    end)
  end

  if #items == 1 then
    open(items[1])
    return
  end

  local highlights = setmetatable({}, { __mode = "k" })
  local opts = {
    prompt = what.title .. ": ",
    multi = true,
    resumable = true,
    fetch_fn = function(_, cb)
      cb(items)
    end,
    format_fn = function(item)
      local segments = {}
      if item.file ~= "" then
        local icon, hl = require("mini.icons").get("file", item.file)
        segments[#segments + 1] = { text = icon .. " ", hl = hl }
      end
      local entry = what.items[item.index]
      local path = vim.fn.fnamemodify(item.file, ":.")
      segments[#segments + 1] = { text = require("utils.minibuffer-preview").shorten_path(path), hl = "Normal" }
      segments[#segments + 1] = { text = string.format(":%d:%d: ", entry.lnum, entry.col), hl = "Comment" }
      if not highlights[item] then
        highlights[item] = require("utils.minibuffer-preview").grep_highlights(what.items[item.index].text, item.file)
      end
      return vim.list_extend(segments, highlights[item])
    end,
    on_close = function()
      highlights = setmetatable({}, { __mode = "k" })
    end,
    filter_fn = function(ctx)
      return ctx.input == "" and ctx.items or vim.fn.matchfuzzy(ctx.items, ctx.input, { key = "label" })
    end,
    on_accept = function(selection)
      if not selection[1] then
        return
      end
      if #selection == 1 then
        open(selection[1].item)
        return
      end
      if not vim.api.nvim_win_is_valid(win) then
        vim.notify("LSP result window no longer exists", vim.log.levels.WARN)
        return
      end
      local selected = {}
      for _, entry in ipairs(selection) do
        selected[#selected + 1] = what.items[entry.item.index]
      end
      vim.fn.setqflist({}, " ", { title = what.title, context = what.context, items = selected })
      vim.api.nvim_win_call(win, function()
        vim.cmd("copen")
      end)
    end,
    on_start = function(session, keyset)
      for key, split in pairs({ ["<C-s>"] = "split", ["<C-v>"] = "vsplit" }) do
        keyset("i", key, function()
          local item = session:get_selected()
          if item then
            session:close(function()
              open(item, split)
            end)
          end
        end)
      end
    end,
  }
  local first_start = true
  require("minibuffer").select(require("utils.minibuffer-preview").attach(opts, function(item)
    local entry = what.items[item.index]
    local buf = entry.bufnr and entry.bufnr > 0 and entry.bufnr
      or (entry.filename and entry.filename ~= "" and require("utils.minibuffer-preview").buffer(entry.filename))
    return buf or nil, entry.lnum
  end, function(active)
    if first_start then
      first_start = false
    else
      win = active
    end
    return win
  end))
end

---Capture the source window and position for an LSP on_list callback.
---@return fun(what: table) on_list
local function on_list()
  local win = vim.api.nvim_get_current_win()
  local from = vim.fn.getpos(".")
  from[1] = vim.api.nvim_get_current_buf()
  local tagname = vim.fn.expand("<cword>")
  return function(what)
    lsp_list(what, win, from, tagname)
  end
end

---Show document or workspace symbols from all attached clients in the LSP picker.
---@param workspace boolean Whether to search the workspace.
local function symbols(workspace)
  local bufnr = vim.api.nvim_get_current_buf()
  local method = workspace and "workspace/symbol" or "textDocument/documentSymbol"
  local title = workspace and "Workspace symbols" or "Document symbols"
  local show = on_list()
  ---Request symbols using the original buffer and captured picker origin.
  ---@param query? string Workspace query, or nil for document symbols.
  local function request(query)
    local clients = vim.lsp.get_clients({ bufnr = bufnr, method = method })
    if #clients == 0 then
      vim.notify("No LSP client supports " .. method, vim.log.levels.WARN)
      return
    end
    local encodings = {}
    for _, client in ipairs(clients) do
      encodings[client.id] = client.offset_encoding
    end
    local params = workspace and { query = query } or { textDocument = vim.lsp.util.make_text_document_params(bufnr) }
    vim.lsp.buf_request_all(bufnr, method, params, function(results)
      local items = {}
      ---Convert symbols using the buffer containing each range.
      ---@param symbols table[] LSP symbols, possibly with children.
      ---@param encoding string Client offset encoding.
      local function add_symbols(symbols, encoding)
        for _, symbol in ipairs(symbols) do
          if symbol.location and not symbol.location.range then
            vim.notify("Workspace symbol has no range: " .. symbol.name, vim.log.levels.WARN)
          else
            local target = symbol.location and vim.uri_to_bufnr(symbol.location.uri) or bufnr
            vim.fn.bufload(target)
            local single = vim.tbl_extend("force", symbol, { children = false })
            vim.list_extend(items, vim.lsp.util.symbols_to_items({ single }, target, encoding))
          end
          if symbol.children then
            add_symbols(symbol.children, encoding)
          end
        end
      end
      for client_id, response in pairs(results) do
        if response.err then
          vim.notify(response.err.message, vim.log.levels.WARN)
        elseif response.result then
          add_symbols(response.result, encodings[client_id])
        end
      end
      if #items == 0 then
        vim.notify("No " .. title:lower() .. " found", vim.log.levels.INFO)
        return
      end
      show({
        title = title,
        items = items,
        context = { bufnr = bufnr, method = method },
      })
    end)
  end
  if workspace then
    vim.ui.input({ prompt = "Query: " }, function(query)
      if query ~= nil then
        request(query)
      end
    end)
  else
    request()
  end
end

---Show call sites for a selected call hierarchy item.
---@param incoming boolean Whether to find incoming rather than outgoing calls.
local function call_hierarchy(incoming)
  local bufnr = vim.api.nvim_get_current_buf()
  local method = incoming and "callHierarchy/incomingCalls" or "callHierarchy/outgoingCalls"
  local title = incoming and "Incoming calls" or "Outgoing calls"
  local prepare = "textDocument/prepareCallHierarchy"
  local clients = vim.lsp.get_clients({ bufnr = bufnr, method = prepare })
  if #clients == 0 then
    vim.notify("No LSP client supports " .. prepare, vim.log.levels.WARN)
    return
  end
  local show = on_list()
  local pos = vim.pos.cursor(0)
  local document = vim.lsp.util.make_text_document_params(bufnr)
  vim.lsp.buf_request_all(bufnr, prepare, function(client)
    return { textDocument = document, position = pos:to_lsp(client.offset_encoding) }
  end, function(results)
    local choices = {}
    for client_id, response in pairs(results) do
      if response.err then
        vim.notify(response.err.message, vim.log.levels.WARN)
      else
        for _, item in ipairs(response.result or {}) do
          choices[#choices + 1] = { client_id = client_id, item = item }
        end
      end
    end
    if #choices == 0 then
      vim.notify("No call hierarchy item resolved", vim.log.levels.INFO)
      return
    end
    ---Request call sites from the client that prepared the chosen item.
    ---@param choice table? Prepared item and client ID.
    local function request(choice)
      if not choice then
        return
      end
      local client = vim.lsp.get_client_by_id(choice.client_id)
      if not client then
        vim.notify("LSP client disappeared during call hierarchy request", vim.log.levels.WARN)
        return
      end
      local encoding = client.offset_encoding
      local sent = client:request(method, { item = choice.item }, function(err, result)
        if err then
          vim.notify(err.message, vim.log.levels.WARN)
          return
        end
        local items = {}
        for _, call in ipairs(result or {}) do
          local target = incoming and call.from or call.to
          local uri = incoming and call.from.uri or choice.item.uri
          local locations = {}
          for _, range in ipairs(call.fromRanges) do
            locations[#locations + 1] = { uri = uri, range = range }
          end
          local entries = vim.lsp.util.locations_to_items(locations, encoding)
          for _, entry in ipairs(entries) do
            entry.text = target.name .. "  " .. entry.text
            items[#items + 1] = entry
          end
        end
        if #items == 0 then
          vim.notify("No " .. title:lower() .. " found", vim.log.levels.INFO)
          return
        end
        show({ title = title, items = items, context = { bufnr = bufnr, method = method } })
      end, bufnr)
      if not sent then
        vim.notify("Could not send " .. method .. " request", vim.log.levels.WARN)
      end
    end
    if #choices == 1 then
      request(choices[1])
    else
      vim.ui.select(choices, {
        prompt = "Select a call hierarchy item:",
        kind = "callhierarchy",
        format_item = function(choice)
          local item = choice.item
          return item.name .. (item.detail and item.detail ~= "" and " " .. item.detail or "")
        end,
      }, request)
    end
  end)
end

-- Set LSP keymaps on a buffer.
function M.lsp_keymaps(bufnr)
  local map = function(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
  end

  map("n", "gd", function()
    vim.lsp.buf.definition({ on_list = on_list() })
  end, "Goto definition")
  map("n", "gD", function()
    vim.lsp.buf.declaration({ on_list = on_list() })
  end, "Goto Declaration")
  map("n", "gr", function()
    vim.lsp.buf.references(nil, { on_list = on_list() })
  end, "References")
  require("utils.dbt").keymap(bufnr)
  map("n", "gi", function()
    vim.lsp.buf.implementation({ on_list = on_list() })
  end, "Goto implementation")
  map("n", "gy", function()
    vim.lsp.buf.type_definition({ on_list = on_list() })
  end, "Goto type definition")

  map("n", "<leader>cr", vim.lsp.buf.rename, "Rename")
  map({ "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")

  map("n", "<leader>ss", function()
    symbols(false)
  end, "Symbols (document)")
  map("n", "<leader>sS", function()
    symbols(true)
  end, "Symbols (workspace)")

  map("n", "<leader>ci", function()
    call_hierarchy(true)
  end, "Incoming calls")
  map("n", "<leader>co", function()
    call_hierarchy(false)
  end, "Outgoing calls")

  map("n", "<leader>cc", vim.lsp.codelens.run, "CodeLens")
end

return M
