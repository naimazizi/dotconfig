ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
[ ! -d $ZINIT_HOME ] && mkdir -p "$(dirname $ZINIT_HOME)"
[ ! -d $ZINIT_HOME/.git ] && git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
# shuck: source=../../.local/share/zinit/zinit.git/zinit.zsh
source "${ZINIT_HOME}/zinit.zsh"

# fpath config - load early for plugin functions
fpath+=${ZDOTDIR}/.zfunc
autoload -Uz fzg

# Additional Config
# Allow Neovim and language servers to open more files without lowering the hard limit.
ulimit -Sn 4096
export PYENV_VIRTUALENV_DISABLE_PROMPT=1
export VIRTUAL_ENV_DISABLE_PROMPT=1
export EDITOR="${EDITOR:-nvim}"
export VISUAL="${VISUAL:-$EDITOR}"
export BOB_CONFIG="$HOME/.config/bob/config.toml"
export CLAUDE_CONFIG_DIR="$HOME/.config/claude"
export PI_CODING_AGENT_DIR="$HOME/.config/pi"

# Aliases
alias gg='lazygit'
alias vv='$EDITOR'
alias nvim_update='nvim --headless "+Lazy! sync" +qa'
alias neovide_remote="neovide --neovim-bin ~/.config/nvim-remote.sh"
alias ls_arch_packages="pacman -Qi | grep -E '^(Name|Installed)' | cut -f2 -d':' | paste - - | column -t | sort -nrk 2 | grep MiB | less"
alias ss="zsh $HOME/.config/skim_search.sh"
alias zz="zoxide query -i"
alias oc="opencode"
alias pi="pi-bolt"
if [[ "$TERM" == "xterm-kitty" ]]; then
	alias ssh='kitten ssh'
	alias icat='kitten icat'
	alias diff='kitten diff'
fi

# Consolidated PATH construction for better performance
# Build PATH array with deduplication instead of repeated concatenations
# Homebrew setup (prefer macOS)
if [[ -f "/opt/homebrew/bin/brew" ]]; then
	export HOMEBREW_PREFIX='/opt/homebrew'
	export HOMEBREW_CELLAR="$HOMEBREW_PREFIX/Cellar"
	export HOMEBREW_REPOSITORY="$HOMEBREW_PREFIX/homebrew"
	eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -f "/home/linuxbrew/.linuxbrew/bin/brew" ]]; then
	export HOMEBREW_PREFIX="/home/linuxbrew/.linuxbrew"
	export HOMEBREW_CELLAR="$HOMEBREW_PREFIX/Cellar"
	export HOMEBREW_REPOSITORY="$HOMEBREW_PREFIX/Homebrew"
	eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi

typeset -U PATH_DIRS
PATH_DIRS=(
	"/usr/local/bin"
	"$HOME/.local/bin"
	"/opt/google-cloud-cli/bin"
	"$HOME/.local/share/nvim/mason/bin"
	"$HOME/.bun/bin"
	"$HOME/.rd/bin"
	"$HOME/.cargo/bin"
	"$HOME/.local/share/bob/nvim-bin"
	"$HOME/.local/share/bob"
	"$HOME/.opencode/bin/"
)

[[ -n "$HOMEBREW_PREFIX" ]] && PATH_DIRS+=("$HOMEBREW_PREFIX/opt/rustup/bin")

for dir in "${PATH_DIRS[@]}"; do
	[[ -d "$dir" ]] && PATH="$dir:$PATH"
done
export PATH # Single export instead of per-loop exports

# Keep standard commands usable on minimal remote hosts.
if command -v lsd &>/dev/null; then
	alias ls='lsd'
	alias ll='lsd -ltr'
fi
command -v fd &>/dev/null && alias find='fd'

# pick up static #compdef files from brew-installed completion formulae
# (e.g. tmuxinator-completion) for tools with no completion-generator subcommand
[[ -n "$HOMEBREW_PREFIX" && -d "$HOMEBREW_PREFIX/share/zsh/site-functions" ]] && fpath+=$HOMEBREW_PREFIX/share/zsh/site-functions

# micromamba
if command -v micromamba &>/dev/null; then
	export MAMBA_ROOT_PREFIX="$HOME/micromamba"
	export MAMBA_EXE="$(command -v micromamba)"
	export CONDARC="$HOME/.config/.condarc"
	eval "$(micromamba shell hook --shell zsh)"
fi

# Smart insert prefix options (fzf menu)
export ZSH_SMART_INSERT_PREFIXES="nvim:bat:code"
export ZSH_SMART_INSERT_IGNOREDIRS=".git/*:node_modules/:dist/:.venv/"

# === Synchronous: prompt only ===
# starship (must be sync)
zinit ice as"command" from"gh-r" \
	atclone"./starship init zsh > init.zsh; ./starship completions zsh > _starship" \
	atpull"%atclone" src"init.zsh"
zinit light starship/starship

# Mark prompts and command output for Rex's prompt navigation.
if [[ -n $REX_BLOCK ]]; then
	PROMPT="%{$(printf '\e]133;A\a')%}${PROMPT}%{$(printf '\e]133;B\a')%}"
	function rex_command_started() {
		printf '\e]133;C\a'
	}
	function rex_command_finished() {
		printf '\e]133;D\a'
	}
	autoload -Uz add-zsh-hook
	add-zsh-hook preexec rex_command_started
	add-zsh-hook precmd rex_command_finished
fi

# === Deferred: everything else, loaded after prompt appears ===
# autosuggestions + completions
zinit wait lucid light-mode for \
	atload"_zsh_autosuggest_start" \
	zsh-users/zsh-autosuggestions \
	blockf atpull'zinit creinstall -q .' \
	zsh-users/zsh-completions

# compinit (defines compdef; must load before completion blocks registration below)
zinit ice wait lucid atload'autoload -Uz compinit; compinit -C'
zinit light zdharma-continuum/null

# syntax highlighting (patina)
zinit ice wait lucid as"program" from"gh-r" pick"zsh-patina-*/zsh-patina" atload"eval \"\$(zsh-patina activate)\""
zinit light michel-kraemer/zsh-patina

# zoxide
if command -v zoxide &>/dev/null; then
	zinit ice lucid wait="0"
	zinit snippet https://github.com/ajeetdsouza/zoxide/blob/main/zoxide.plugin.zsh
fi

# direnv
zinit ice wait lucid from"gh-r" as"program" mv"direnv* -> direnv" \
	atclone'./direnv hook zsh > zhook.zsh' atpull'%atclone' \
	pick"direnv" src="zhook.zsh"
zinit light direnv/direnv

# SSH
zinit ice wait lucid
zinit light sunlei/zsh-ssh

# Atuin (defer: shell-hooked, safe to load after prompt)
zinit ice wait lucid atload"if command -v atuin &>/dev/null; then eval \"\$(atuin init zsh)\"; fi"
zinit light zdharma-continuum/null

# iwe completions: generated fresh each shell so it always tracks the installed version
zinit ice wait lucid atload'command -v iwe &>/dev/null && source <(iwe completions zsh)'
zinit light zdharma-continuum/null

# bob completions: generated fresh each shell so it always tracks the installed version
zinit ice wait lucid atload'command -v bob &>/dev/null && source <(bob complete zsh)'
zinit light zdharma-continuum/null
