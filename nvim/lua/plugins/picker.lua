if vim.g.vscode then
  return
end

Config.on_packchanged("fff", { "install", "update" }, function()
  require("fff.download").download_or_build_binary()
end, "Build fff native library")

vim.pack.add({ Config.gh("dmtrKovalenko/fff") })

local map = vim.keymap.set
map("n", "<leader><leader>", function()
  require("utils.minibuffer-preview").fff("file_search", {})
end, { desc = "Find files" })
map("n", "<leader>/", function()
  require("utils.minibuffer-preview").fff("content_search", {})
end, { desc = "Live Grep" })
map("n", "<leader>sw", function()
  require("utils.minibuffer-preview").fff(
    "content_search",
    { mode = "plain", initial_query = vim.fn.expand("<cword>") }
  )
end, { desc = "Search current word" })
map("n", "<leader>sr", function()
  require("minibuffer").resume(true)
end, { desc = "Resume" })
map("n", "<leader>sm", function()
  require("minibuffer.builtin.marks")()
end, { desc = "Marks" })

---Browse keymaps from the current buffer; selecting a mapping does not execute it.
local function keymaps()
  local opts = require("snacks.picker.config.sources").keymaps
  local maps = require("snacks.picker.source.vim").keymaps(opts)
  local items = {}
  for _, entry in ipairs(maps) do
    local km = entry.item
    items[#items + 1] = { label = string.format("%s  %s  %s", km.mode, km.lhs, km.desc or km.rhs or "") }
  end
  require("minibuffer").select({
    prompt = "Keymaps (view only): ",
    fetch_fn = function(_, cb)
      cb(items)
    end,
    format_fn = function(item)
      return { { text = item.label, hl = "Normal" } }
    end,
    filter_fn = function(ctx)
      return ctx.input == "" and ctx.items or vim.fn.matchfuzzy(ctx.items, ctx.input, { key = "label" })
    end,
  })
end

map("n", "<leader>sk", keymaps, { desc = "Keymaps (view only)" })
map("n", "<leader>sd", function()
  require("minibuffer.builtin.diagnostics")({ scope = "buffer" })
end, { desc = "Diagnostics" })
map("n", "<leader>sD", function()
  require("minibuffer.builtin.diagnostics")({ scope = "workspace" })
end, { desc = "Diagnostics Workspace" })
map("n", "<leader>sq", function()
  require("minibuffer.builtin.list")({ type = "quickfix" })
end, { desc = "Quickfix" })
map("n", "<leader>sl", function()
  require("minibuffer.builtin.list")({ type = "loclist" })
end, { desc = "Loclist" })
map("n", "<leader>fo", function()
  require("minibuffer.builtin.oldfiles")({ cwd = vim.fn.getcwd() })
end, { desc = "Recent files (cwd)" })
map("n", "<leader>fO", function()
  require("minibuffer.builtin.oldfiles")()
end, { desc = "Recent files (global)" })
map("n", "<leader>fg", function()
  require("minibuffer.builtin.git-files")({ cwd = vim.fn.getcwd() })
end, { desc = "Git files" })
map("n", "<leader>fm", function()
  require("minibuffer.builtin.manpages")()
end, { desc = "Manpages" })
map("n", "<leader>fh", ":h ", { desc = "Help" })
map("n", "<leader>s/", function()
  require("minibuffer.builtin.history")({ type = "cmd" })
end, { desc = "Command History" })
map("n", "<leader>s?", function()
  require("minibuffer.builtin.history")({ type = "search" })
end, { desc = "Search history" })
map("n", "<leader>bb", function()
  require("minibuffer.builtin.buffers")()
end, { desc = "List buffers" })
