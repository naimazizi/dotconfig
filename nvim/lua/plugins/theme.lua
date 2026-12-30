if vim.g.vscode then
  return
end

vim.pack.add({ Config.gh("thesimonho/kanagawa-paper.nvim"), Config.gh("ilof2/posterpole.nvim") })

Config.now(function()
  require("kanagawa-paper").setup({
    -- enable undercurls for underlined text
    undercurl = true,
    -- transparent background
    transparent = false,
    -- highlight background for the left gutter
    gutter = false,
    -- background for diagnostic virtual text diag_background = false,
    -- dim inactive windows. Disabled when transparent
    dim_inactive = false,
    -- set colors for terminal buffers
    terminal_colors = false,
    -- cache highlights and colors for faster startup.
    -- see Cache section for more details.
    cache = true,

    styles = {
      -- style for comments
      comment = { italic = true },
      -- style for functions
      functions = { italic = true },
      -- style for keywords
      keyword = { italic = false, bold = true },
      -- style for statements
      statement = { italic = false, bold = true },
      -- style for types
      type = { italic = true },
    },
    -- override default palette and theme colors
    colors = {
      palette = {},
      theme = {
        ink = {
          syn = {
            member = require("kanagawa-paper.colors").palette.dragonYellow,
          },
        },
        canvas = {},
      },
    },

    overrides = function(c)
      return {
        LspInlayHint = { fg = c.theme.syn.comment, bg = "NONE", italic = true },
        ["@string.documentation"] = { fg = c.theme.syn.comment, italic = true },
        ["@comment"] = { fg = c.theme.syn.comment, italic = true },
      }
    end,

    all_plugins = package.loaded.lazy == nil,
  })

  local posterpole_colors = require("posterpole.colors").setup("posterpole").colors
  local blend = require("snacks.util").blend
  require("posterpole").setup({
    transparent = false,
    dim_inactive = false, -- highlight inactive splits
    custom_groups = {
      posterpole = {
        TabLineSel = { fg = posterpole_colors.fg, bg = posterpole_colors.black },

        -- Gitsigns word diff
        GitSignsAddLnInline = {
          bg = {
            hex = blend(posterpole_colors.diffAdded.hex, posterpole_colors.bg.hex, 0.5),
            cterm = posterpole_colors.diffAdded.cterm,
          },
        },
        GitSignsChangeLnInline = {
          bg = {
            hex = blend(posterpole_colors.diffChanged.hex, posterpole_colors.bg.hex, 0.5),
            cterm = posterpole_colors.diffChanged.cterm,
          },
        },
        GitSignsDeleteLnInline = {
          bg = {
            hex = blend(posterpole_colors.diffDel.hex, posterpole_colors.bg.hex, 0.5),
            cterm = posterpole_colors.diffDel.cterm,
          },
        },

        -- Snacks Explorer and indent guides
        SnacksIndent = { fg = posterpole_colors.black },
        SnacksIndentScope = { fg = posterpole_colors.comment },
        SnacksPickerDirectory = { link = "Directory" },
        SnacksPickerDir = { link = "Comment" },
        SnacksPickerMatch = { link = "Special" },
        SnacksPickerSelected = { fg = posterpole_colors.fg, bg = posterpole_colors.black, bold = true },
        SnacksPickerPrompt = { link = "Special" },

        -- Overseer task states
        OverseerPENDING = { link = "Comment" },
        OverseerRUNNING = { link = "Constant" },
        OverseerSUCCESS = { link = "String" },
        OverseerCANCELED = { link = "Comment" },
        OverseerFAILURE = { link = "Error" },
        OverseerTask = { link = "Directory" },
        OverseerTaskBorder = { link = "WinSeparator" },
        OverseerComponent = { link = "Constant" },
        OverseerField = { link = "String" },

        -- Completion kinds not defined by Posterpole
        BlinkCmpKindInterface = { link = "Type" },
        BlinkCmpKindModule = { link = "@module" },
        BlinkCmpKindUnit = { link = "String" },
        BlinkCmpKindValue = { link = "Constant" },
        BlinkCmpKindColor = { link = "Special" },
        BlinkCmpKindFile = { link = "Directory" },
        BlinkCmpKindReference = { link = "Special" },
        BlinkCmpKindFolder = { link = "Directory" },
        BlinkCmpKindEnumMember = { link = "Constant" },
        BlinkCmpKindStruct = { link = "Type" },
        BlinkCmpKindEvent = { link = "Special" },
        BlinkCmpKindOperator = { link = "Operator" },

        -- Neotest tree decorations
        NeotestIndent = { link = "Comment" },
        NeotestExpandMarker = { link = "Comment" },

        ["@string.documentation"] = { link = "Comment" },
        ["@pythonString"] = { link = "Comment" },
      },
    },
    lualine = {
      transparent = true,
    },
  })

  vim.cmd.colorscheme("posterpole")
end)
