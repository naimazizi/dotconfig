# personal .config repo

## List of configs

- amethyst
- atuin
- fish
- ghostty
- gitui
- helix
- herdr
- kitty
- lazygit
- neovim
- opencode
- pi-coding-agent
- tmux
- tmuxinator
- vim
- vscode (theme)
- wezterm
- zed
- zellij
- zsh
- vscodium

## Requirements

- homebrew (for macos & linux)

## Installation

```bash
mkdir -p ~/.config

if [ ! -d ~/.config/.git ]; then
    git -C ~/.config init
    git -C ~/.config remote add origin git@github.com:naimazizi/dotconfig.git
fi

git -C ~/.config pull --ff-only origin main

brew install \
    atuin \
    bat \
    bob \
    delta \
    direnv \
    fd \
    fzf \
    gh \
    herdr \
    hurl \
    just \
    lazygit \
    lsd \
    mddog \
    node \
    pi-coding-agent \
    ripgrep \
    sk \
    tmuxinator \
    tree-sitter-cli \
    yazi \
    uv \
    rustup \
    z \
    zellij \
    zoxide

mkdir -p ~/Applications
brew install --cask ghostty font-monaspace-nf --appdir=~/Applications
brew install alchemmist/tap/lazy-tmux
brew install iwe-org/iwe/iwe
brew tap 1jehuang/mmdr && brew install mmdr
brew tap dondai44423/donsetch && brew install donsetch

# Rexdiff
brew tap rednafi/rexdiff https://github.com/rednafi/rexdiff
brew trust rednafi/rexdiff
brew install --cask rexdiff
rexdiff install

# Agent skill
npx skills add iwe-org/skills --skill graph -g
npx skills add tt-a1i/archify -g

# Agent Browser and agent skill
npm install -g agent-browser
agent-browser install
npx skills add vercel-labs/agent-browser -g --skill agent-browser --agent pi -y

# Serena for Pi
uv tool install -p 3.13 serena-agent

# Yazi plugins
xargs ya pkg add <~/.config/yazi/plugins.txt

# Herdr plugins
xargs -I{} herdr plugin install {} --yes <~/.config/herdr/plugins.txt
```

## Exclude Pi changelog state from commits

Run these commands once in each checkout.
They require `jq` and `oxfmt` on Git's `PATH`.
The filter keeps Pi's generated changelog state in the working file but removes it from staged `pi/settings.json` content.
Other settings remain tracked.

```bash
cd ~/.config
git config --local filter.pi-settings.clean "bash -o pipefail -c 'jq \"del(.lastChangelogVersion, .extensionChangelogVersions)\" | oxfmt --stdin-filepath=pi/settings.json'"
git config --local filter.pi-settings.required true
printf '/pi/settings.json filter=pi-settings\n' >>.git/info/attributes
```

The attributes file and filter configuration are local to the checkout.
If either command is unavailable or the JSON is invalid, staging fails.
The filter formats the staged JSON with `oxfmt`.

# VScodium (Sync setting)

```yaml
profile: main
repository:
    type: file
    path: ~/.config/vscodium
```

## MacOS Specifics

- Amethyst

```text {bash}
ln -s "~/.config/amethyst/Layouts/center_or_tall.js" "~/Library/Application Support/Amethyst/Layouts/center_or_tall.js
```

## OpenSpec

Install the CLI on macOS or Linux:

```bash
brew install openspec
openspec --version
```

Initialize OpenSpec in each project and select Pi when prompted:

```bash
cd /path/to/project
openspec init
```

Create and review a change in Pi-Bolt:

```text
/skill:openspec-propose Describe the change
```

Review the generated artifacts in Pi or your editor.
After review, run `/skill:openspec-apply-change <change-name>` to implement the tasks, then `/skill:openspec-archive-change <change-name>` when the work is complete.
