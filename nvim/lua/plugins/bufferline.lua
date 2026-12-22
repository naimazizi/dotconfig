if vim.g.vscode then
  return
end

vim.g.barbar_auto_setup = false
vim.pack.add({ Config.gh("tiagovla/scope.nvim"), Config.gh("romgrk/barbar.nvim") })

Config.now(function()
  require("scope").setup({
    hooks = {
      pre_tab_leave = function()
        vim.api.nvim_exec_autocmds("User", { pattern = "ScopeTabLeavePre" })
      end,
      post_tab_enter = function()
        vim.api.nvim_exec_autocmds("User", { pattern = "ScopeTabEnterPost" })
      end,
    },
  })
  require("barbar").setup({
    icons = {
      preset = "slanted",
      pinned = { button = "", filename = true },
      alternate = { filetype = { enabled = true } },
      diagnostics = {
        [vim.diagnostic.severity.ERROR] = { enabled = true, icon = "󰅚 " },
        [vim.diagnostic.severity.WARN] = { enabled = true, icon = " " },
        [vim.diagnostic.severity.INFO] = { enabled = false, icon = " " },
        [vim.diagnostic.severity.HINT] = { enabled = true, icon = " " },
      },
      gitsigns = {
        added = { enabled = true, icon = "+" },
        changed = { enabled = true, icon = "~" },
        deleted = { enabled = true, icon = "-" },
      },
    },
    animation = false,
  })

  --- Shade visible buffers using the colorscheme without changing diagnostic or Git colors.
  local function highlight_visible_buffers()
    local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local inactive = vim.api.nvim_get_hl(0, { name = "BufferInactive", link = false }).bg or normal.bg
    local current = vim.api.nvim_get_hl(0, { name = "BufferCurrent", link = false }).bg or normal.bg
    if not inactive or not current then
      return
    end

    local weight = 0.5
    if current == inactive then
      current = normal.fg or inactive
      weight = 0.1
    end
    local background = 0
    for _, shift in ipairs({ 16, 8, 0 }) do
      local from = bit.band(bit.rshift(inactive, shift), 255)
      local to = bit.band(bit.rshift(current, shift), 255)
      background = background + bit.lshift(math.floor(from + (to - from) * weight + 0.5), shift)
    end

    for _, suffix in ipairs({
      "",
      "Sign",
      "Index",
      "Mod",
      "Target",
      "ERROR",
      "WARN",
      "INFO",
      "HINT",
      "ADDED",
      "CHANGED",
      "DELETED",
    }) do
      local name = "BufferVisible" .. suffix
      local highlight = vim.api.nvim_get_hl(0, { name = name, link = false })
      highlight.bg = background
      vim.api.nvim_set_hl(0, name, highlight)
    end
  end

  vim.api.nvim_create_autocmd("ColorScheme", { callback = vim.schedule_wrap(highlight_visible_buffers) })
  highlight_visible_buffers()

  local left_offset = 0
  --- Align Barbar with the editor beside the left Edgy sidebar.
  local function update_left_offset()
    local edgy = package.loaded["edgy"]
    local width = 0
    if edgy then
      for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        local sidebar = edgy.get_win(win)
        if sidebar and sidebar.view.edgebar.pos == "left" then
          width = math.max(width, vim.api.nvim_win_get_width(win) + 1)
        end
      end
    end
    if width ~= left_offset then
      left_offset = width
      require("barbar.api").set_offset(width)
    end
  end

  vim.api.nvim_create_autocmd({ "BufWinEnter", "WinClosed", "WinResized", "TabEnter" }, {
    callback = vim.schedule_wrap(update_left_offset),
  })

  local map = vim.keymap.set
  map("n", "<S-h>", "<cmd>BufferPrevious<cr>", { desc = "Buffer Previous" })
  map("n", "<S-l>", "<cmd>BufferNext<cr>", { desc = "Buffer Next" })
  map("n", "[b", "<cmd>BufferMovePrevious<cr>", { desc = "Buffer Move Previous" })
  map("n", "]b", "<cmd>BufferMoveNext<cr>", { desc = "Buffer Move Next" })
  map("n", "<leader>bp", "<cmd>BufferPin<cr>", { desc = "Buffer Pin" })
  map("n", "<leader>bP", "<cmd>BufferCloseAllButCurrentOrPinned<cr>", { desc = "Buffer Close Unpinned" })
  map("n", "<leader>bh", "<cmd>BufferCloseBuffersLeft<cr>", { desc = "Buffer Delete to Left" })
  map("n", "<leader>bl", "<cmd>BufferCloseBuffersRight<cr>", { desc = "Buffer Delete to Right" })
  map("n", "<leader>bD", "<cmd>BufferRestore<cr>", { desc = "Buffer Restore" })
  map("n", "<leader>bi", "<cmd>BufferCloseAllButCurrentOrPinned<cr>", { desc = "Buffer Close All" })
end)
