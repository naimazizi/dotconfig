local map = vim.keymap.set

require("utils.references").setup()

local function copy_location(path_modifier)
  local path = vim.fn.expand("%" .. path_modifier)
  if path == "" then
    vim.notify("Cannot copy location: buffer has no file name", vim.log.levels.WARN)
    return
  end
  local first, last = vim.fn.line("."), vim.fn.line(".")
  if vim.fn.mode() ~= "n" then
    first, last = math.min(first, vim.fn.line("v")), math.max(last, vim.fn.line("v"))
  end
  local location = path .. ":" .. first .. (last ~= first and "-" .. last or "")
  vim.fn.setreg("+", location, "v")
end

map({ "n", "x" }, "<leader>ay", function()
  copy_location(":.")
end, { desc = "Copy relative path and line range" })

map({ "n", "x" }, "<leader>aY", function()
  copy_location(":p")
end, { desc = "Copy absolute path and line range" })

-- Delete without clobbering the unnamed/yank register (send to black hole register instead)
map({ "n", "x" }, "d", '"_d', { desc = "Delete (no register)" })
map("n", "D", '"_D', { desc = "Delete to EOL (no register)" })

-- Terminal escape
map("t", "<C-Esc>", "<C-\\><C-n>", { silent = true, desc = "Exit terminal mode" })

-- Move to other windows from terminal mode (leaves terminal-normal mode first)
map("t", "<C-w>", "<C-\\><C-n><C-w>", { silent = true, desc = "Window commands" })
map("t", "<C-h>", "<C-\\><C-n><C-w>h", { silent = true, desc = "Move to left window" })
map("t", "<C-j>", "<C-\\><C-n><C-w>j", { silent = true, desc = "Move to below window" })
map("t", "<C-k>", "<C-\\><C-n><C-w>k", { silent = true, desc = "Move to above window" })
map("t", "<C-l>", "<C-\\><C-n><C-w>l", { silent = true, desc = "Move to right window" })

-- Incremental selection
map({ "n", "x", "o" }, "<A-o>", function()
  if vim.treesitter.get_parser(nil, nil, { error = false }) then
    require("vim.treesitter._select").select_parent(vim.v.count1)
  else
    vim.lsp.buf.selection_range(vim.v.count1)
  end
end, { desc = "Select parent treesitter node or outer incremental lsp selections" })

map({ "n", "x", "o" }, "<A-i>", function()
  if vim.treesitter.get_parser(nil, nil, { error = false }) then
    require("vim.treesitter._select").select_child(vim.v.count1)
  else
    vim.lsp.buf.selection_range(-vim.v.count1)
  end
end, { desc = "Select child treesitter node or inner incremental lsp selections" })

-- Multicursor
map("n", "Q", "<Nop>", { desc = "Reserved for macro playback" })
map("n", "<A-d>", "Q", { noremap = true, desc = "Multicursor add cursor" })

map("n", "<A-r>", "<cmd>ClearCursors<cr>", { noremap = true, desc = "End multicursor session" })

--- Place a cursor and then perform a motion
--- @param opts? {visual_mode?: boolean}
local select_all = function(opts)
  local lopts = opts or {}
  if lopts.visual_mode then
    local selection = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."))
    vim.fn.setreg("/", "\\V" .. table.concat(selection, "\\n"))
    vim.api.nvim_feedkeys("v`<mx", "n", false)
  else
    vim.api.nvim_feedkeys("wbmx", "n", false) -- move to the beginning of the word and place a cursor
    vim.fn.setreg("/", "\\V\\<" .. vim.fn.expand("<cword>") .. "\\>") -- set search pattern to the current word
  end
  vim.schedule(function()
    -- local pos = vim.api.nvim_win_get_cursor(0)
    vim.api.nvim_feedkeys("Valzqn`x", "n", false)
    -- FIXME: Somehow setting the cursor doesn't work - I use the x-mark as a workaround instead
    -- vim.api.nvim_win_set_cursor(0, pos) -- place cursor back in its original position before placing cursors on the whole document
  end)
end

map("n", "<M-n>", function()
  select_all()
end, { noremap = true, desc = "Multicursor add all word occurrences" })

map("x", "<M-n>", function()
  select_all({ visual_mode = true })
end, { noremap = true, desc = "Multicursor add all selection occurrences" })

map("n", "<A-f>", "q=", { noremap = true, desc = "Multicursor follow" })
map("n", "<A-e>", "[CQ", { noremap = true, desc = "Multicursor delete current cursor" })

-- Neovim general keymaps
if not vim.g.vscode then
  -- Clear copilot suggestion with Esc if visible, otherwise preserve default Esc behavior
  map("n", "<esc>", function()
    vim.cmd("nohlsearch")
  end, { desc = "Clear" })

  -- Sessions / quit (LazyVim-ish)
  map("n", "<leader>qq", "<cmd>qa<cr>", { silent = true, desc = "Quit all" })

  -- New buffer
  map("n", "<leader>bn", "<cmd>enew<cr>", { silent = true, desc = "New buffer" })

  -- Switch buffers (barbar.nvim keymap, ported to native :b commands)
  map("n", "<S-h>", "<cmd>bprevious<cr>", { silent = true, desc = "Buffer Previous" })
  map("n", "<S-l>", "<cmd>bnext<cr>", { silent = true, desc = "Buffer Next" })
  map("n", "[b", "<cmd>bprevious<cr>", { silent = true, desc = "Buffer Previous" })
  map("n", "]b", "<cmd>bnext<cr>", { silent = true, desc = "Buffer Next" })

  -- LSP/diagnostics mappings
  map("n", "<leader>cd", vim.diagnostic.open_float, { silent = true, desc = "Line diagnostics" })
  map("n", "<leader>cl", "<cmd>checkhealth vim.lsp<cr>", { silent = true, desc = "Lsp Info" })
  map("n", "[d", function()
    vim.diagnostic.jump({ count = -1 })
  end, { desc = "Previous diagnostic" })
  map("n", "]d", function()
    vim.diagnostic.jump({ count = 1 })
  end, { desc = "Next diagnostic" })

  -- Quickfix / location list (LazyVim-ish)
  map("x", "<leader>aq", function()
    local first, last = math.min(vim.fn.line("v"), vim.fn.line(".")), math.max(vim.fn.line("v"), vim.fn.line("."))
    local bufnr = vim.api.nvim_get_current_buf()
    local items = {}
    for lnum = first, last do
      items[#items + 1] = { bufnr = bufnr, lnum = lnum, text = vim.fn.getline(lnum) }
    end
    vim.fn.setqflist(items, "a")
  end, { desc = "Append selected lines to quickfix" })
  map("n", "[q", "<cmd>cprev<cr>", { silent = true, desc = "Previous quickfix item" })
  map("n", "]q", "<cmd>cnext<cr>", { silent = true, desc = "Next quickfix item" })
  map("n", "[l", "<cmd>lprev<cr>", { silent = true, desc = "Prev location" })
  map("n", "]l", "<cmd>lnext<cr>", { silent = true, desc = "Next location" })

  -- Window navigation
  map("n", "[w", "<C-w>W", { silent = true, desc = "Previous window" })
  map("n", "]w", "<C-w>w", { silent = true, desc = "Next window" })

  -- Split window
  map("n", "<leader>-", "<cmd>split<cr>", { noremap = true, desc = "Split window below" })
  map("n", "<leader>|", "<cmd>vsplit<cr>", { noremap = true, desc = "Split window right" })

  -- Delete LSP keymaps
  for _, key in ipairs({ "gra", "gri", "grn", "grr", "grt", "gO", "grx" }) do
    pcall(vim.keymap.del, "n", key)
  end

  -- Search and replace in line
  map("n", "<leader>fs", ":%s/", { noremap = true, silent = true, desc = "Search and replace" })

  -- Search only in visual selection using the %V atom
  map("v", "<leader>fs", ":s/\\%V", { noremap = true, silent = true, desc = "Search and replace in selection" })

  -- Quickfix & Loclist
  map("n", "<leader>bq", "<cmd>copen<cr>", { noremap = true, silent = true, desc = "Quickfix" })
  map("n", "<leader>bl", "<cmd>lopen<cr>", { noremap = true, silent = true, desc = "Loclist" })
end

-- Neovide specific keymap
if vim.g.neovide then
  map("n", "<D-s>", ":w<CR>") -- Save
  map("v", "<D-c>", '"+y') -- Copy
  map("n", "<D-v>", '"+P') -- Paste normal mode
  map("v", "<D-v>", '"+P') -- Paste visual mode
  map("c", "<D-v>", "<C-R>+") -- Paste command mode
  map("i", "<D-v>", '<ESC>l"+Pli') -- Paste insert mode
end
