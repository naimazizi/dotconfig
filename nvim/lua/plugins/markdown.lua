if vim.g.vscode then
  return
end

---Run a command and report any failure.
---@param cmd string[]
---@return string
local function run(cmd)
  local result = vim.system(cmd, { text = true }):wait()
  if result.code ~= 0 then
    error(result.stderr ~= "" and result.stderr or (cmd[1] .. " failed"), 0)
  end
  return result.stdout
end

---Quote a string for an AppleScript string literal.
---@param value string
---@return string
local function applescript_string(value)
  return '"' .. value:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"'
end

---Open a Markdown file in a terminal split beside Neovim.
---@param file string
local function open_mddog(file)
  local env = vim.env
  local mac = vim.fn.has("mac") == 1
  local command = "mdd " .. vim.fn.shellescape(file)

  if env.TMUX then
    run({ "tmux", "split-window", "-h", "-d", "mdd", file })
  elseif env.HERDR_PANE_ID then
    local output = run({ "herdr", "pane", "split", "--current", "--direction", "right", "--no-focus" })
    run({ "herdr", "pane", "run", vim.json.decode(output).result.pane.pane_id, command })
  elseif env.REX_BLOCK then
    run({ "rex", "split", "-b", env.REX_BLOCK, "--split=right", "--focus=false", "--", "mdd", file })
  elseif env.KITTY_WINDOW_ID then
    run({ "kitten", "@", "launch", "--location=vsplit", "--keep-focus", "mdd", file })
  elseif env.WEZTERM_PANE then
    run({ "wezterm", "cli", "split-pane", "--right", "--", "mdd", file })
    run({ "wezterm", "cli", "activate-pane", "--pane-id", env.WEZTERM_PANE })
  elseif mac and env.TERM_PROGRAM == "ghostty" then
    run({
      "osascript",
      "-e",
      ([[tell application "Ghostty"
        set t to focused terminal of selected tab of front window
        set c to new surface configuration
        set command of c to %s
        split t direction right with configuration c
        focus t
      end tell]]):format(applescript_string(command)),
    })
  elseif mac and env.TERM_PROGRAM == "iTerm.app" then
    run({
      "osascript",
      "-e",
      ([[tell application "iTerm2"
        set s to current session of current window
        tell s to split vertically with default profile command %s
        tell s to select
      end tell]]):format(applescript_string(command)),
    })
  else
    error("run Neovim inside tmux, Herdr, Rex, kitty, WezTerm, Ghostty or iTerm2", 0)
  end
end

vim.api.nvim_create_user_command("Mddog", function()
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    vim.notify("Mddog: save the buffer to a file first", vim.log.levels.WARN)
    return
  end
  vim.cmd.update()
  local ok, err = pcall(open_mddog, file)
  if not ok then
    vim.notify("Mddog: " .. err, vim.log.levels.ERROR)
  end
end, {})

vim.keymap.set("n", "<leader>bm", "<cmd>Mddog<cr>", { desc = "Markdown Preview (mddog)" })

vim.pack.add({
  Config.gh("MeanderingProgrammer/render-markdown.nvim"),
  Config.gh("kevalin/mermaid.nvim"),
  Config.gh("nvim-treesitter/nvim-treesitter"),
  Config.gh("selimacerbas/kitehost.nvim"),
  Config.gh("selimacerbas/mdkite.nvim"),
})

Config.on_filetype(table.concat(vim.g.md_ft, ","), function()
  require("render-markdown").setup({
    render_modes = true,
    file_types = vim.g.md_ft,
    code = {
      style = "full",
      width = "full",
    },
  })

  require("mermaid").setup()

  require("mdkite").setup({
    -- all optional; sane defaults shown
    instance_mode = "takeover", -- "takeover" (one tab) or "multi" (tab per instance)
    port = 0, -- 0 = auto (8421 for takeover, OS-assigned for multi)
    open_browser = true,
    default_theme = "dark", -- "dark" or "light"; initial preview theme
    debounce_ms = 300,
    mermaid_renderer = "rust",
  })
end)
