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
---Start a select session with Tab toggling and advancing multi-selection.
---@param opts minibuffer.core.SelectSessionOpts|nil
---@param force boolean|nil
---@return boolean started
minibuffer.select = function(opts, force)
  if opts and opts.multi then
    local on_start = opts.on_start
    opts.on_start = function(session, keyset)
      if on_start then
        on_start(session, keyset)
      end
      keyset("i", "<Tab>", function()
        session:toggle_selection()
        session:move(1)
      end)
    end
  end
  return select(opts, force)
end

vim.ui.select = require("minibuffer.builtin.ui_select")
vim.ui.input = require("minibuffer.builtin.ui_input")
