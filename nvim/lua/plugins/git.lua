if vim.g.vscode then
  return
end

vim.pack.add({
  Config.gh("emrearmagan/atlas.nvim"),
  Config.gh("lewis6991/gitsigns.nvim"),
  Config.gh("esmuellert/codediff.nvim"),
})

Config.on_event("VimEnter", function()
  require("gitsigns").setup({ word_diff = true, current_line_blame = true })

  local map = vim.keymap.set
  map("n", "<leader>gd", "<cmd>CodeDiff<cr>", { desc = "Review Git changes" })
  map("n", "<leader>gv", "<cmd>Gitsigns diffthis<cr>", { desc = "Diff Git buffer against index" })
  map("n", "<leader>gb", "<cmd>Gitsigns blame<cr>", { desc = "Show buffer blame" })
  map("n", "<leader>gs", "<cmd>Gitsigns stage_hunk<cr>", { desc = "Stage Git hunk" })
  map("n", "<leader>gS", "<cmd>Gitsigns reset_buffer_index<cr>", { desc = "Unstage Git buffer" })
  map("n", "<leader>gr", "<cmd>Gitsigns reset_hunk<cr>", { desc = "Reset Git hunk" })
  map("n", "<leader>gR", "<cmd>Gitsigns reset_buffer<cr>", { desc = "Reset Git buffer" })
  map("n", "<leader>gp", "<cmd>Gitsigns preview_hunk<cr>", { desc = "Preview Git hunk" })
  map("n", "[h", "<cmd>Gitsigns nav_hunk prev<cr>", { desc = "Previous Git hunk" })
  map("n", "]h", "<cmd>Gitsigns nav_hunk next<cr>", { desc = "Next Git hunk" })
  map({ "o", "x" }, "ih", "<cmd>Gitsigns select_hunk<cr>", { desc = "Select Git hunk" })
end)

Config.later(function()
  require("atlas").setup({
    ui = { picker = "default" },
    pulls = {
      diff = {
        open_cmd = "AtlasDiff",
        lsp = { enabled = true },
      },
    },

    providers = {
      ---@type AtlasGitHubConfig
      github = {
        -- hostname = "github.company.com", -- Defaults to GH_HOST, then github.com.
        cache_ttl = 300, -- Set to 0 to disable caching.
      },
    },
  })

  local map = vim.keymap.set
  map("n", "<leader>go", "<cmd>Atlas<cr>", { desc = "Atlas actions" })
  map("n", "<leader>gi", "<cmd>Atlas issues github<cr>", { desc = "List GitHub Issues" })
  map("n", "<leader>gP", "<cmd>Atlas pulls github<cr>", { desc = "List GitHub PRs" })
end)
