# Dotfiles repository

Live configuration at `~/.config` for macOS and Linux/Homebrew, not an application.
Edits can affect running tools immediately.

## Before work

- Run `git status --short` and inspect the relevant diff.
  Preserve unrelated edits; no resets or broad reformatting.
- Read `README.md` for installation/dependency tasks; otherwise start at the relevant entry point below.
  Verify actual code, not stale docs or aliases.
- Search tracked files or the relevant tool directory only.
  Ignored data includes credentials and histories: do not inspect unrelated private data or copy secrets into outputs, notes, or commits.
  Use authorized private content only in its intended workspace.
- Make the smallest complete change, follow local patterns, validate affected behavior, and report limits.

## Navigation

Use path/text search for discovery.
For supported code, read `agent-guidance/serena.md` once and use Serena symbol navigation before whole-file reads.
Confirm targets and callers before mutations.
Use permitted search/read tools when semantic tools are unavailable or incomplete; report material limits, never expand scope because a tool allows it.

## Entry points

- Neovim: `nvim/init.lua`, `nvim/lua/{options,keymaps,autocmds,plugins}.lua`; plugins in `nvim/lua/plugins/`, languages in its `lang/`, helpers in `nvim/lua/utils/`.
- VSCode Neovim: `nvim/lua/vscode-config.lua`.
  VSCodium: `vscodium/profiles/main/data/`, sync selection in `vscodium/profiles/main/.sync.yml`.
- Editors: `helix/{config,languages}.toml`, `vim/vimrc`, `zed/{settings,keymap}.json`.
- Shells: `zsh/.zshrc`, `zsh/.zfunc/` use Zinit; `fish/config.fish`, `fish/fish_plugins`, `fish/{functions,conf.d}/` use Fisher.
- Terminals: `wezterm/wezterm.lua` loads `wezterm/config/*.lua`; `ghostty/config`, `kitty/kitty.conf`, `foot/foot.ini`, `neovide/config.toml`.
- Multiplexers: `rex/init.lua`, `tmux/tmux.conf`, `tmuxinator/`, `zellij/config.kdl`.
- CLI: `yazi/`, `lazygit/config.yml`, `gitui/`, `atuin/`, `starship.toml`.
- Pi: `pi/AGENTS.md`, `pi/agents/`, `pi/skills/`, `pi/prompts/`.
  Edit first-party manifests/configuration, not installed packages or downloaded plugins.
  Yazi dependencies: `yazi/plugins.txt`; Fish includes third-party functions/completions.
- Formatting: `.pre-commit-config.yaml`, `.oxfmtrc.json`, `.typos.toml`, `panache/config.toml`, tool-specific StyLua settings.
- Setup/helpers: `install.sh`, `nvim-remote.sh`, `skim_search.sh`, `lima-box.yaml`.

## Neovim conventions

- Requires Neovim >= 0.13.
  Bob manages installations; verify the executable/version before testing.
- Uses `vim.pack`, not Lazy.nvim. Do not use stale `nvim_update` aliases calling `Lazy! sync`.
  `vim.pack.update()` is an explicit update, not a test.
- `init.lua` defines `Config`, then loads options, keymaps, autocmds, plugins, and finally vscode-config under `vim.g.vscode`.
- Plugin modules own `vim.pack.add({ Config.gh("owner/repo") })`, setup, and keys.
  `plugins.lua` discovers `lua/plugins/**/*.lua`; preserve priority dependencies on mini, mason, and overseer.
- Follow nearby `Config.now/later/on_event/on_filetype` timing, which wraps `mini.misc.safely`.
  Keep disabled package declarations inside `Config.disabled` callbacks so they are not installed.
- Register `Config.on_packchanged` build hooks before adding packages.
  Declarations feed `:PackClean`; generated `nvim-pack-lock.json` stays ignored.
- Preserve `vim.g.vscode` guards for standalone features.
  Use `require("vscode")` in vscode-config for host commands/UI, not Neovim display options.
- Leader is Space; local leader is backslash.
  Use `vim.keymap.set` with `desc`; check global, plugin, buffer-local, and VSCode mappings.
  Mini Clue: `nvim/lua/utils/mini-clue.lua` and `nvim/lua/plugins/mini.lua`.
- Lua: two spaces, 120 columns, `nvim/stylua.toml`; WezTerm has separate settings.
  EmmyLua/plugin types: `nvim/.emmyrc.json`.
  Runtime formatting: `plugins/formatter.lua` uses Conform.
  `plugins/test.lua` configures Neotest for opened projects, not a repo test suite.

## Safe validation

No repo-wide application build or dedicated test suite.
Run from repo root; use existing narrow checks.
Do not add tests, assertions, self-checks, or defensive checks unless asked.
Explain important gaps and ask first; retain security, external-input, and data-loss validation.

- Inspect the diff and run `git diff --check`.
- Markdown: do not manually hard-wrap; run `panache --config panache/config.toml format <files>`, then `format --check` and `lint` on those files.
- Lua formatting: `stylua --check --config-path nvim/stylua.toml <file>`.
- Lua syntax only: `nvim --headless -u NONE '+lua assert(loadfile("path/to/file.lua"))' +qa`.
  This does not test callbacks or branches.
- Shell syntax: `bash -n <file>`, `zsh -n zsh/.zshrc`, `fish --no-execute <file>`; do not source startup files.
- Optional broader checks: inspect `.pre-commit-config.yaml`, then `pre-commit run --files <changed-files>`.
  Hooks may rewrite files or download tools; review the diff and preserve unrelated work.
- Full Neovim startup may install/build plugins and load integrations; it is not a harmless syntax check.
  Validate interactive behavior in its real host when available; mocks do not prove key delivery, VSCode UI, or plugin-window behavior.

## Boundaries

- `.gitignore` denies everything except explicit exceptions.
  Check `git check-ignore -v <new-path>`; add narrow exceptions, never force-add secrets/runtime state.
- Never validate by running `install.sh`: it moves configs, replaces symlinks, and installs tools.
  Do not run remote/VM helpers or source shells as tests.
- Ask before destructive/ambiguous operations, deleting configs, installing/updating packages, changing shared settings, or adding dependencies with material tradeoffs.
  Handle errors with context; no silent fallback unless required.
- Keep instructions about durable structure and verified commands, not session logs or fast-changing plugin settings.
