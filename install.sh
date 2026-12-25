#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

THEME=""
REPLACE_MONITORS=0

usage() {
  echo "Usage: $0 [--all|--select] [--theme <name>] [--replace-monitors]" >&2
  echo "  --theme: catppuccin or clouds (default: first found)" >&2
  echo "  --replace-monitors: install the bundled monitor settings with Hyprland" >&2
  exit 2
}

options=(
  "Fastfetch"
  "Zsh Shell"
  "Ghostty"
  "GTK"
  "Herdr"
  "Hyprland"
  "Neovim"
  "Omarchy"
  "Shell Extras"
  "Tmux"
  "UWSM"
  "Vicinae"
  "VSCode"
  "Yazi"
  "Zed"
  "XCompose"
)

while [[ $# -gt 0 ]]; do
  case "$1" in
    --all)
      selected=("${options[@]}")
      shift
      ;;
    --select)
      readarray -t selected < <(printf '%s\n' "${options[@]}" | gum choose --no-limit --height 20 --header "Select configs to install:")
      shift
      ;;
    --theme)
      [[ $# -lt 2 ]] && usage
      THEME="$2"
      shift 2
      ;;
    --replace-monitors)
      REPLACE_MONITORS=1
      shift
      ;;
    *)
      usage
      ;;
  esac
done

if [[ -z "${selected:-}" ]]; then
  readarray -t selected < <(printf '%s\n' "${options[@]}" | gum choose --no-limit --height 20 --header "Select configs to install:")
fi

if (( ${#selected[@]} == 0 )); then
  echo "Cancelled."
  exit 0
fi

# Normalize theme aliases to on-disk theme directory names.
case "$THEME" in
  catppuccin) THEME="catppuccin-mocha" ;;
esac

# Asks for something personal and prints the answer: nothing if you press Enter,
# or when there is no terminal to ask on.
ask() {
  local reply=""
  [[ ! -t 0 ]] || read -rp "$1" reply || reply=""
  printf '%s' "$reply"
}

# Install a file, keeping a different existing one as <name>.~N~. A symlink is
# renamed, so its target is left untouched.
copy_with_backup() {
  cmp -s "$1" "$2" && return 0
  cp --backup=numbered "$1" "$2"
}

# Same, for files that may hold personal values: the backup is private.
copy_with_private_backup() {
  if [[ -f $2 && ! -L $2 ]] && ! cmp -s "$1" "$2"; then
    chmod go= -- "$2" || true
  fi
  copy_with_backup "$1" "$2"
}

# Personal lines (SSH and mosh aliases, POP_FROM) belong in private.zsh, not in
# this repository. Copies the ones in the current ~/.zshrc there before that file
# is replaced, and asks for POP_FROM if neither file has it. Existing entries in
# private.zsh always win. Only plain one-line definitions are copied; others would
# mean something else on their own, so they are named and stay in the backup.
# Fails without changing anything if it cannot save them.
save_private_zsh() {
  local private="$HOME/.config/zsh/private.zsh"
  local line text name target pop_from added="" before="" quote="'\\''"
  local separator='[;&|{(![:space:]]'
  local value="([^][:space:]\"'\$\`;&|<>()#\\[]|'[^']*'|\"([^\"\$\`\\]|\\\\.|\\\$HOME/|\\\$\{HOME\})*\"|\\\\.|\\\$HOME/|\\\$\{HOME\})*"
  local plain="^[[:space:]]*(alias|export)[[:space:]]+[[:alnum:]_.-]+=$value([[:space:]]+#.*|[[:space:]]*)\$"
  local -A found=()

  if [[ -r "$HOME/.zshrc" ]]; then
    while IFS= read -r line || [[ -n $line ]]; do
      text=$before
      before+="$line"$'\n'
      if [[ $line =~ ^[[:space:]]*alias[[:space:]]+([[:alnum:]_.-]+)=(.*[^[:alnum:]_])?(ssh|mosh)([^[:alnum:]_]|$) ]]; then
        name="alias ${BASH_REMATCH[1]}"
      elif [[ $line =~ ^[^#]*${separator}alias[[:space:]]+([[:alnum:]_.-]+)=(.*[^[:alnum:]_])?(ssh|mosh)([^[:alnum:]_]|$) ]]; then
        name="alias ${BASH_REMATCH[1]}"
      elif [[ $line =~ ^([^#]*${separator})?POP_FROM= ]]; then
        name="POP_FROM"
        # Without "export", a separate line may export it.
        [[ ! $line =~ ^[[:space:]]*POP_FROM= ]] || line="export $line"
      else
        continue
      fi
      grep -qxF -e "$line" config/zsh/.zshrc && continue
      if ! [[ $line =~ $plain ]] || ! ends_at_top_level "$text" || in_shipped_zshrc "$name"; then
        has_private_entry "$name" ||
          echo "Note: could not move the $name entry; it stays in the ~/.zshrc backup" >&2
        continue
      fi
      # The last definition is the one in effect.
      found[$name]=$line
    done < "$HOME/.zshrc"
  fi

  if [[ -e $private && ! -r $private ]]; then
    echo "Warning: cannot read $private" >&2
    return 1
  fi

  for name in "${!found[@]}"; do
    line=${found[$name]}
    if has_private_entry "$name"; then
      grep -qxF -e "$line" "$private" ||
        echo "Note: kept the $name entry in $private; the one in ~/.zshrc differs and stays in its backup" >&2
    else
      added+="$line"$'\n'
    fi
  done

  if [[ -z ${found[POP_FROM]:-} ]] && ! has_private_entry POP_FROM; then
    pop_from=$(ask "Email address Pop sends from (Enter to skip): ")
    [[ -z $pop_from ]] || added+="export POP_FROM='${pop_from//\'/"$quote"}'"$'\n'
  fi

  [[ -n $added ]] || return 0

  # Follow a symlink only to a regular file outside this checkout, so nothing
  # personal ends up in a file that could be committed.
  if [[ -e $private || -L $private ]] && [[ ! -f $private ]]; then
    echo "Warning: $private is not a regular file" >&2
    return 1
  fi
  target=$(realpath -m -- "$private") || return 1
  if [[ $target == "$(realpath -- "$SCRIPT_DIR")"/* ]]; then
    echo "Warning: $private points into this repository" >&2
    return 1
  fi
  if [[ $target != "$(realpath -- "$HOME")/.config/zsh/private.zsh" ]] &&
    git -C "$(dirname -- "$target")" rev-parse --is-inside-work-tree >/dev/null 2>&1 &&
    ! git -C "$(dirname -- "$target")" check-ignore -q -- "$target"; then
    echo "Warning: $private points into a git repository" >&2
    return 1
  fi

  if [[ -s $target && -n $(tail -c 1 -- "$target") ]]; then
    added=$'\n'"$added"
  fi
  (umask 077 && : >> "$target") && chmod 600 -- "$target" && printf '%s' "$added" >> "$target"
}

# Whether the next line after this zsh code would run on its own: not in a block,
# function, string or here-document, nor joined to the previous line. A lone "fi"
# is an error only there.
ends_at_top_level() {
  zsh -nf /dev/stdin <<< "$1" 2>/dev/null &&
    ! zsh -nf /dev/stdin <<< "${1}fi" 2>/dev/null
}

# Whether the .zshrc shipped here uses the name of "alias <name>" itself. It would
# override the alias, or fail to define a function of that name.
in_shipped_zshrc() {
  [[ $1 == "alias "* ]] || return 1
  local name=${1#alias }
  grep -qE -e "^(alias ${name//./\\.}=|${name//./\\.}\(\))" config/zsh/.zshrc
}

# Whether private.zsh already defines "alias <name>" or a variable, also behind a
# condition on the same line.
has_private_entry() {
  local private="$HOME/.config/zsh/private.zsh" pattern
  [[ -f $private ]] || return 1
  if [[ $1 == "alias "* ]]; then
    pattern="^([^#]*[;&|{(])?[[:space:]]*alias[[:space:]]+(-[[:alpha:]]+[[:space:]]+)*${1#alias }="
    pattern=${pattern//./\\.}
  else
    pattern="^([^#]*[;&|{(])?[[:space:]]*((export|typeset|declare)[[:space:]]+(-[[:alpha:]]+[[:space:]]+)*)?$1="
  fi
  grep -qE -e "$pattern" "$private"
}

install_fastfetch() {
  mkdir -p ~/.config/fastfetch
  cp config/fastfetch/config.jsonc ~/.config/fastfetch/config.jsonc
}

install_zsh() {
  local zsh_custom="$HOME/.oh-my-zsh/custom"

  command -v zsh >/dev/null 2>&1 || {
    echo "Zsh is required but is not installed."
    return 1
  }

  if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
      "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
      "" --unattended
  fi

  mkdir -p "$zsh_custom/plugins" "$zsh_custom/themes" "$HOME/.config/zsh"
  for plugin in zsh-autosuggestions zsh-completions zsh-syntax-highlighting; do
    if [[ ! -d "$zsh_custom/plugins/$plugin/.git" ]]; then
      git clone --depth=1 "https://github.com/zsh-users/$plugin.git" "$zsh_custom/plugins/$plugin"
    fi
  done

  if save_private_zsh; then
    copy_with_private_backup config/zsh/.zshrc "$HOME/.zshrc"
  else
    echo "Warning: could not save personal lines to ~/.config/zsh/private.zsh, so ~/.zshrc was left as it is" >&2
  fi

  # Generate zsh theme from current Omarchy theme colors (if available)
  if [[ -x "$HOME/.config/omarchy/hooks/zsh-theme-from-theme" ]]; then
    "$HOME/.config/omarchy/hooks/zsh-theme-from-theme" 2>/dev/null || \
      cp config/zsh/catppuccin-mocha.zsh-theme "$zsh_custom/themes/omarchy.zsh-theme"
  else
    cp config/zsh/catppuccin-mocha.zsh-theme "$zsh_custom/themes/omarchy.zsh-theme"
  fi

  if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]]; then
    chsh -s "$(command -v zsh)"
  fi
}

install_ghostty() {
  mkdir -p ~/.config/ghostty
  cp config/ghostty/config ~/.config/ghostty/config
}

install_gtk() {
  local gtk_theme="$THEME"
  case "$gtk_theme" in
    catppuccin|catppuccin-mocha) gtk_theme="catppuccin-mocha" ;;
    clouds) gtk_theme="clouds" ;;
    "")
      gtk_theme=$(find config/gtk -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort | head -1)
      ;;
  esac
  if [[ -z $gtk_theme || ! -d "config/gtk/$gtk_theme" ]]; then
    echo "Warning: unknown GTK theme '$THEME', skipping" >&2
    return 0
  fi
  mkdir -p ~/.config/gtk-3.0 ~/.config/gtk-4.0
  cp "config/gtk/$gtk_theme/gtk-3.0/gtk.css" ~/.config/gtk-3.0/gtk.css
  cp "config/gtk/$gtk_theme/gtk-4.0/gtk.css" ~/.config/gtk-4.0/gtk.css
  echo "GTK theme applied: $gtk_theme (reopen GTK apps to take effect)"
}

install_herdr() {
  local herdr_theme="$THEME"
  case "$herdr_theme" in
    catppuccin|catppuccin-mocha) herdr_theme="catppuccin-mocha" ;;
    clouds) herdr_theme="clouds" ;;
    "")
      herdr_theme=$(find config/herdr -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort | head -1)
      ;;
  esac
  if [[ -z $herdr_theme || ! -f "config/herdr/$herdr_theme/config.toml" ]]; then
    echo "Warning: unknown Herdr theme '$THEME', skipping" >&2
    return 0
  fi
  mkdir -p ~/.config/herdr
  cp "config/herdr/$herdr_theme/config.toml" ~/.config/herdr/config.toml
  echo "Herdr theme applied: $herdr_theme"
}

install_hypr() {
  mkdir -p ~/.config/hypr
  cp config/hypr/autostart.lua ~/.config/hypr/autostart.lua
  cp config/hypr/bindings.lua ~/.config/hypr/bindings.lua
  cp config/hypr/hyprland.lua ~/.config/hypr/hyprland.lua
  cp config/hypr/hyprlock.conf ~/.config/hypr/hyprlock.conf
  cp config/hypr/input.lua ~/.config/hypr/input.lua
  cp config/hypr/looknfeel.lua ~/.config/hypr/looknfeel.lua
  cp config/hypr/.luarc.json ~/.config/hypr/.luarc.json
  if (( REPLACE_MONITORS )); then
    mkdir -p ~/.config/hypr/color
    copy_with_backup config/hypr/color/CMN141E.icc ~/.config/hypr/color/CMN141E.icc
    copy_with_backup config/hypr/monitors.lua ~/.config/hypr/monitors.lua
  elif [[ ! -e ~/.config/hypr/monitors.lua && ! -L ~/.config/hypr/monitors.lua ]]; then
    # hyprland.lua requires this module. An empty module keeps auto-detection.
    (set -o noclobber; printf '%s\n' '-- Add local monitor settings here.' > ~/.config/hypr/monitors.lua)
  fi
}

install_nvim() {
  mkdir -p ~/.config/nvim
  cp -a config/nvim/. ~/.config/nvim/
}

install_omarchy() {
  mkdir -p ~/.config/omarchy
  # Drop destination symlinks shadowing paths we ship (e.g. Omarchy links
  # stock themes into ~/.local/share/omarchy); rm on a link removes only
  # the link, and cp would otherwise refuse to overwrite it with a directory.
  while IFS= read -r -d '' src; do
    dest="$HOME/.config/omarchy/${src#config/omarchy/}"
    [[ -L "$dest" ]] && rm -f "$dest"
  done < <(find config/omarchy -mindepth 1 -print0)
  cp -ra config/omarchy/. ~/.config/omarchy/

  # Install theme-sync hooks for shell prompt colors
  mkdir -p ~/.config/omarchy/hooks/theme-set.d
  cp config/omarchy/hooks/starship-from-theme ~/.config/omarchy/hooks/starship-from-theme
  cp config/omarchy/hooks/zsh-theme-from-theme ~/.config/omarchy/hooks/zsh-theme-from-theme
  chmod +x ~/.config/omarchy/hooks/starship-from-theme ~/.config/omarchy/hooks/zsh-theme-from-theme
  cp config/omarchy/hooks/starship-from-theme ~/.config/omarchy/hooks/theme-set.d/starship-from-theme
  cp config/omarchy/hooks/zsh-theme-from-theme ~/.config/omarchy/hooks/theme-set.d/zsh-theme-from-theme
  chmod +x ~/.config/omarchy/hooks/theme-set.d/starship-from-theme ~/.config/omarchy/hooks/theme-set.d/zsh-theme-from-theme

  local arcdock_config="$HOME/.config/omarchy/arc-dock.json"
  if [[ -f "$arcdock_config" ]]; then
    local arcdock_config_tmp
    arcdock_config_tmp=$(mktemp)
    jq '.settings.recentCount = 0' "$arcdock_config" > "$arcdock_config_tmp"
    mv "$arcdock_config_tmp" "$arcdock_config"
  fi

  local mission_control_dir="$HOME/.config/omarchy/plugins/io.github.andyweiboan.missioncontrol"
  local mission_control_patch="$SCRIPT_DIR/patches/mission-control.patch"
  if [[ -d "$mission_control_dir/.git" ]]; then
    if git -C "$mission_control_dir" apply --check "$mission_control_patch"; then
      git -C "$mission_control_dir" apply "$mission_control_patch"
    elif ! git -C "$mission_control_dir" apply --reverse --check "$mission_control_patch"; then
      echo "Warning: Mission Control customization does not match the installed version"
    fi
  fi

  if command -v voxtype >/dev/null 2>&1; then
    voxtype config set osd.enabled false >/dev/null 2>&1 || true
  fi

  # Keep Omarchy from starting its idle lock/screensaver and hide suspend.
  mkdir -p "$HOME/.local/state/omarchy/indicators"
  touch "$HOME/.local/state/omarchy/indicators/stay-awake"
  omarchy-toggle suspend-off 2>/dev/null || true

  if command -v omarchy >/dev/null 2>&1; then
    local theme_name
    if [[ -n "$THEME" ]]; then
      theme_name="$THEME"
    else
      theme_name=$(find config/omarchy/themes -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | head -1)
    fi
    if [[ -n $theme_name ]]; then
      omarchy theme set "$theme_name" || echo "Warning: failed to apply theme '$theme_name'"

      local theme_hypr="config/omarchy/themes/$theme_name/hyprland.lua"
      local state_dir="$HOME/.local/state/omarchy/current"
      if [[ -f "$theme_hypr" && -d "$state_dir/theme" ]]; then
        cp "$theme_hypr" "$state_dir/theme/hyprland.lua"
      fi
    fi
  fi
}

install_tmux() {
  mkdir -p ~/.config/tmux ~/.config/tmux-palette
  cp config/tmux/tmux.conf ~/.config/tmux/tmux.conf
  cp -r config/tmux/tmux-palette ~/.config/tmux/
  cp -r config/tmux-palette/* ~/.config/tmux-palette/
  chmod +x ~/.config/tmux/tmux-palette/bin/tmux-palette.sh
  touch ~/.tmux.conf
  grep -qxF 'source-file ~/.config/tmux/tmux.conf' ~/.tmux.conf || printf 'source-file ~/.config/tmux/tmux.conf\n' >> ~/.tmux.conf
}

install_uwsm() {
  mkdir -p ~/.config/uwsm
  cp config/uwsm/default ~/.config/uwsm/default
}

install_vicinae() {
  mkdir -p ~/.config/vicinae ~/.local/share/vicinae/shortcuts ~/.local/share/vicinae/extensions
  cp config/vicinae/settings.json ~/.config/vicinae/settings.json
  # Shortcuts are edited in Vicinae, so existing ones are kept.
  if [[ ! -e ~/.local/share/vicinae/shortcuts/shortcuts.json && ! -L ~/.local/share/vicinae/shortcuts/shortcuts.json ]]; then
    cp local/share/vicinae/shortcuts/shortcuts.json ~/.local/share/vicinae/shortcuts/shortcuts.json
  fi
  cp -r local/share/vicinae/extensions/. ~/.local/share/vicinae/extensions/
}

install_vscode() {
  mkdir -p ~/.config/vscode
  cp config/vscode/script.js ~/.config/vscode/script.js
  cp config/vscode/style.css ~/.config/vscode/style.css
}

install_yazi() {
  local yazi_theme="$THEME"
  case "$yazi_theme" in
    catppuccin|catppuccin-mocha) yazi_theme="catppuccin-mocha" ;;
    clouds) yazi_theme="clouds" ;;
    "")
      yazi_theme=$(find config/yazi -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort | head -1)
      ;;
  esac
  if [[ -z $yazi_theme || ! -f "config/yazi/$yazi_theme/theme.toml" ]]; then
    echo "Warning: unknown Yazi theme '$THEME', skipping" >&2
    return 0
  fi
  mkdir -p ~/.config/yazi
  cp "config/yazi/$yazi_theme/theme.toml" ~/.config/yazi/theme.toml
  for extra in "config/yazi/$yazi_theme/"*.tmTheme; do
    [[ -e "$extra" ]] || break
    cp "$extra" ~/.config/yazi/
  done
  echo "Yazi theme applied: $yazi_theme"
}

install_zed() {
  mkdir -p ~/.config/zed ~/.local/share/zed
  cp config/zed/keymap.json ~/.config/zed/keymap.json
  cp config/zed/settings.json ~/.config/zed/settings.json
  cp -r config/zed/themes/ ~/.config/zed/themes/
  cp -r local/share/zed/extensions/ ~/.local/share/zed/
}

install_xcompose() {
  # Compose, Space, then n, e, p or w types your name, email, phone number or
  # website. Those are yours, so they are asked for here and not kept in this
  # repository. What ~/.XCompose already has stays when you press Enter.
  local pair key label saved value added="" built
  for pair in "n:name" "e:email address" "p:phone number" "w:website"; do
    key=${pair%%:*} label=${pair#*:}
    saved=$(grep -m1 -E "^[[:space:]]*<Multi_key>[[:space:]]+<space>[[:space:]]+<$key>[[:space:]]*:" ~/.XCompose 2>/dev/null || true)
    if [[ -n $saved ]]; then
      value=$(ask "Your $label (Enter to keep the saved one): ")
    else
      value=$(ask "Your $label (Enter to skip): ")
    fi
    if [[ -n $value ]]; then
      value=${value//\\/\\\\}
      value=${value//\"/\\\"}
      saved="<Multi_key> <space> <$key> : \"$value\""
    fi
    [[ -z $saved ]] || added+="$saved"$'\n'
  done

  built=$(mktemp)
  ADDED="$added" awk '{ print } /^# Identification/ { printf "%s", ENVIRON["ADDED"] }' config/XCompose > "$built"
  copy_with_private_backup "$built" ~/.XCompose
  rm -f "$built"
}

install_shell_extras() {
  mkdir -p ~/.local/bin ~/.config/systemd/user
  install -m 755 bin/theme-switch ~/.local/bin/theme-switch
  cp bin/herdr-tab-next ~/.local/bin/herdr-tab-next
  cp bin/herdr-tab-prev ~/.local/bin/herdr-tab-prev
  cp bin/omarchy-idle-inhibit-on-media ~/.local/bin/omarchy-idle-inhibit-on-media
  cp bin/confetti-fire ~/.local/bin/confetti-fire
  cp bin/confetti-nautilus-transfer ~/.local/bin/confetti-nautilus-transfer
  cp local/bin/omarchy-menu-emoji-insert ~/.local/bin/omarchy-menu-emoji-insert
  cp local/bin/omarchy-keybindings-toggle ~/.local/bin/omarchy-keybindings-toggle
  cp systemd/omarchy-idle-inhibit-on-media.service ~/.config/systemd/user/omarchy-idle-inhibit-on-media.service
  cp systemd/confetti-nautilus-transfer.service ~/.config/systemd/user/confetti-nautilus-transfer.service
  chmod +x ~/.local/bin/herdr-tab-next ~/.local/bin/herdr-tab-prev ~/.local/bin/omarchy-idle-inhibit-on-media ~/.local/bin/confetti-fire ~/.local/bin/confetti-nautilus-transfer ~/.local/bin/omarchy-menu-emoji-insert ~/.local/bin/omarchy-keybindings-toggle
  systemctl --user daemon-reload 2>/dev/null || true
  systemctl --user enable omarchy-idle-inhibit-on-media.service 2>/dev/null || true
  systemctl --user enable --now confetti-nautilus-transfer.service 2>/dev/null || true
}

for opt in "${selected[@]}"; do
  case $opt in
    Fastfetch) install_fastfetch ;;
    "Zsh Shell") install_zsh ;;
    Ghostty) install_ghostty ;;
    GTK) install_gtk ;;
    Herdr) install_herdr ;;
    Hyprland) install_hypr ;;
    Neovim) install_nvim ;;
    Omarchy) install_omarchy ;;
    Tmux) install_tmux ;;
    UWSM) install_uwsm ;;
    Vicinae) install_vicinae ;;
    VSCode) install_vscode ;;
    Yazi) install_yazi ;;
    Zed) install_zed ;;
    XCompose) install_xcompose ;;
    "Shell Extras") install_shell_extras ;;
  esac
done

echo "Done! ${#selected[@]} config(s) installed."
