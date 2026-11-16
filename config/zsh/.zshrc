export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME=""

plugins=(
  git
  zsh-completions
  zsh-autosuggestions
  zsh-syntax-highlighting
)

ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#6c7086"
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

source "$ZSH/oh-my-zsh.sh"

# Read current theme colors before each prompt, including after a theme switch.
autoload -Uz add-zsh-hook
_omarchy_prompt_theme() {
  local theme_prompt="$HOME/.local/state/omarchy/current/theme/zsh-prompt.zsh"
  [[ -r "$theme_prompt" ]] && source "$theme_prompt"
  return 0
}
add-zsh-hook precmd _omarchy_prompt_theme
_omarchy_prompt_theme

# Delete whole words with Ctrl+Backspace and Ctrl+Delete. The extra CSI-u
# bindings cover terminals that use the modern keyboard protocol.
bindkey '^Z' undo
bindkey '^H' backward-kill-word
bindkey '^[[127;5u' backward-kill-word
bindkey '^[[8;5u' backward-kill-word
bindkey '^[[3;5~' kill-word
bindkey '^[[57349;5u' kill-word
# Let Tab accept autosuggestions the same way as Right Arrow.
bindkey '^I' forward-char

# Keep machine-specific credentials out of the dotfiles repository.
[[ -r "$HOME/.config/zsh/private.zsh" ]] && source "$HOME/.config/zsh/private.zsh"

typeset -U path PATH
export GOPATH="$HOME/.local/share/go"
export BUN_INSTALL="$HOME/.bun"
path=(
  "$HOME/.spicetify"
  "$HOME/.local/bin"
  "$GOPATH/bin"
  "$BUN_INSTALL/bin"
  $path
)

export BAT_THEME="Catppuccin Mocha"
export POP_FROM="hello@eshayat.com"

if (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
  eval "$(zoxide init zsh --cmd cd)"
fi

[[ -r "$HOME/.config/zsh/private.zsh" ]] && source "$HOME/.config/zsh/private.zsh"
alias ss='ssh -i $HOME/.ssh/id_ed25519_homelab -o IdentitiesOnly=yes -p 23231 eshayat@100.67.77.122'
alias s='mosh --ssh="ssh -F /dev/null -i $HOME/.ssh/id_ed25519_homelab -o IdentitiesOnly=yes -o HostKeyAlias=homelab -o UserKnownHostsFile=$HOME/.ssh/known_hosts" eshayat@100.67.77.122'
alias w='ssh -i $HOME/.ssh/id_ed25519_windows -o IdentitiesOnly=yes -o HostKeyAlias=windows -t "Md Anisur Rahman@100.77.108.93" pwsh -NoLogo'
alias q='exit'
alias n='nvim'
alias h='herdr'
alias x='claude --dangerously-skip-permissions'
alias cx='codex --yolo'
alias oc='opencode'
alias ox='opencode --yolo'
alias ocl='openclaude'
alias cr='crush'
alias u='sudo env OMARCHY_ALLOW_DIRECT_PACMAN=1 pacman -Syu -y --noconfirm && yay -Syu --noconfirm -y && bun upgrade && flatpak update -y'
alias ff='fastfetch'
alias t='tmux'
alias c='clear'
alias zshconfig='nvim ~/.zshrc'
alias fishconfig='nvim ~/.config/fish/config.fish'
alias hyprconfig='nvim ~/.config/hypr/'
alias minecraft='java -jar "$HOME/Documents/minecraft.jar"'
alias mc='java -jar "$HOME/Documents/minecraft.jar"'
alias python='python3'
alias clock='tty-clock -c -b -s -t -C 7'
alias init='git init'
alias add='git add'
alias branch='git branch -M main'

# Celebrate explicit developer successes without changing command exit status.
typeset -g _confetti_eligible
autoload -Uz add-zsh-hook

_confetti_is_success_command() {
  local -a words
  words=(${(z)1})
  local command_name=${words[1]}
  local action=${words[2]}

  case $command_name in
    u) return 0 ;;
    git)
      case $action in clone|commit|push|pull|merge|rebase|tag) return 0 ;; esac
      ;;
    gh)
      case "${words[2]} ${words[3]}" in
        "pr create"|"pr merge"|"release create"|"issue close") return 0 ;;
      esac
      ;;
    pacman|yay|paru)
      [[ " $* " == *' -S '* || " $* " == *' --sync '* || " $* " == *' -U '* || " $* " == *' --upgrade '* ]] && return 0
      ;;
    bun)
      case $action in i|install|add|update) return 0 ;; esac
      [[ $action == run && ${words[3]} == build ]] && return 0
      ;;
  esac
  return 1
}

_confetti_preexec() {
  _confetti_eligible=0
  _confetti_is_success_command "$1" && _confetti_eligible=1
}

_confetti_precmd() {
  local exit_code=$?
  (( exit_code == 0 )) || return
  if (( _confetti_eligible )); then
    confetti-fire &!
  fi
}

add-zsh-hook preexec _confetti_preexec
add-zsh-hook precmd _confetti_precmd

hyprmod() {
  local target_dir="$HOME/.config/hyprmod"

  if [[ ! -d "$target_dir" ]]; then
    git clone https://github.com/BlueManCZ/hyprmod.git "$target_dir" || return
    builtin cd "$target_dir" || return
    uv sync || return
  fi

  builtin cd "$target_dir" || return
  uv run hyprmod
}

unalias ls 2>/dev/null
ls() {
  eza -l --git --icons --no-user --no-time --no-filesize "$@"
}

unalias l 2>/dev/null
l() {
  eza -l --git --icons --no-user --no-time --no-filesize "$@"
}

commit() {
  git commit -m "$*" && confetti-fire
}

push() {
  if (( $# )); then
    git add . &&
      git commit -m "$*" &&
      git push --force &&
      confetti-fire
  else
    git push -u origin main && confetti-fire
  fi
}

y() {
  local tmp cwd
  tmp="$(mktemp -t yazi-cwd.XXXXXX)" || return
  yazi "$@" --cwd-file="$tmp"
  cwd="$(command cat -- "$tmp")"
  if [[ -n "$cwd" && "$cwd" != "$PWD" ]]; then
    builtin cd -- "$cwd"
  fi
  command rm -f -- "$tmp"
}

export PATH=$PATH:/home/esh/.spicetify

# try - ephemeral workspace manager
export TRY_NO_DATE=1
eval "$(try init ~/Work)"
