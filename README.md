# dotfiles

Personal configs for my Omarchy (Arch + Hyprland) setup. Everything installs
via `install.sh` — no manual copying needed.

## Usage

```bash
./install.sh                              # pick configs interactively
./install.sh --all                        # install everything
./install.sh --all --theme clouds         # install everything, Clouds theme
./install.sh --all --theme catppuccin     # install everything, Catppuccin Mocha
./install.sh --select --theme clouds      # pick configs, Clouds theme
```

Flags:

- `--all` — install every config below without prompting (default when no
  flag is given is the interactive picker, same as `--select`).
- `--select` — choose configs from a list (needs `gum`).
- `--replace-monitors` — when installing Hyprland, explicitly replace local
  monitor settings with this setup's display layout and color profile.
  The files it replaces are kept as `monitors.lua.~1~`, `~2~` and so on.
  Otherwise, existing settings are kept and a new setup auto-detects displays.
- `--theme <name>` — `clouds` or `catppuccin` (`catppuccin-mocha` also works).
  Picks the Omarchy theme plus the matching Ghostty, GTK, Yazi, and Zsh
  prompt themes. Omit it to keep whatever theme is active.

## What gets installed

| Name         | Destination(s)                                            |
| ------------ | --------------------------------------------------------- |
| Fastfetch    | `~/.config/fastfetch/`                                    |
| Zsh Shell    | `~/.zshrc`, `~/.oh-my-zsh/custom/`                        |
| Ghostty      | `~/.config/ghostty/`                                      |
| GTK          | `~/.config/gtk-3.0/gtk.css`, `~/.config/gtk-4.0/gtk.css`  |
| Herdr        | `~/.config/herdr/`                                        |
| Hyprland     | `~/.config/hypr/`                                         |
| Neovim       | `~/.config/nvim/`                                         |
| Omarchy      | `~/.config/omarchy/` (plugins, themes, hooks)             |
| Shell Extras | `~/.local/bin/`, `~/.config/systemd/user/`               |
| Tmux         | `~/.config/tmux/`, `~/.tmux.conf`                         |
| UWSM         | `~/.config/uwsm/`                                         |
| Vicinae      | `~/.config/vicinae/`, `~/.local/share/vicinae/`           |
| VSCode       | `~/.config/vscode/`                                       |
| Yazi         | `~/.config/yazi/`                                         |
| Zed          | `~/.config/zed/`, `~/.local/share/zed/`                   |
| XCompose     | `~/.XCompose`                                             |

Theme files live under `config/<app>/<theme>/` (e.g. `config/gtk/clouds/`,
`config/yazi/catppuccin-mocha/`); the installer copies the one matching
`--theme`.

## Personal details

Nothing personal is kept in this repository. The installer asks for it when run
in a terminal. Press Enter to skip a question or keep the saved value:

| Config    | Asks for                         | Saved in                                      |
| --------- | -------------------------------- | --------------------------------------------- |
| XCompose  | name, email, phone and website   | `~/.XCompose` (Compose, Space, then `n`, `e`, `p` or `w`) |
| Zsh Shell | the address Pop sends email from | `POP_FROM` in `~/.config/zsh/private.zsh`     |

`~/.zshrc` loads `~/.config/zsh/private.zsh`, the place for SSH aliases and
credentials; see `config/zsh/private.zsh.example`. When upgrading, the installer
copies SSH and mosh aliases and `POP_FROM` from the old `~/.zshrc` into it, and
never changes entries that are already there. It copies only plain one-line
definitions and names any others, such as those inside an `if`, so you can add
them from the backup yourself. To change a saved `POP_FROM`, edit that file.

A replaced `~/.zshrc` or `~/.XCompose` is kept as `.zshrc.~1~`, `.XCompose.~1~`
and so on. Existing Vicinae shortcuts are never replaced.
