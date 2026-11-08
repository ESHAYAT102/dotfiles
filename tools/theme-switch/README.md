# Theme switch

A Go CLI for the local Omarchy themes Catppuccin Mocha and Nature.
Catppuccin Mocha starts from Omarchy's stock Catppuccin palette.
Its normal and bright green terminal slots use Mauve (`#cba6f7`).
Its Zsh prompt uses a Mauve username, blue directory, and green arrow (`#a6e3a1`).
The saved terminal configurations and prompt persist across theme switches.
Neovim uses Omarchy's stock Catppuccin configuration.
Caelestia uses its wallpaper palette for `~/Pictures/Wallpapers/Forest.jpg`.
Its original configuration is backed up under `~/.local/state/theme-switch/before-forest-*`.
Nature uses forest colors and `~/Pictures/Wallpapers/nature.png`.
Its palette comes from Caelestia's wallpaper generator, using the dark tonalspot variant.
The generated reference is `~/.config/omarchy/themes/nature/caelestia-scheme.json`.
Omarchy applies app colors, runs existing theme hooks, and remembers each theme's wallpaper.
Yazi colors, icons, and syntax previews use templates in `~/.config/omarchy/themed/yazi*`.
The installed `yazi-from-theme` hook copies the generated files after each theme change.
Restart Yazi to read the new colors.

Zsh reads `zsh-prompt.zsh` from the current theme before each prompt.
Run `exec zsh` once in existing terminals to load this integration.
Later theme changes apply at the next prompt.

```sh
theme-switch          # Choose from a numbered menu.
theme-switch nature   # Apply Nature.
theme-switch mocha    # Apply Catppuccin Mocha.
```

Enter `q` to cancel. Unknown names return an error without changing the theme.
Omarchy can request authorization for browser policies. Some apps need a restart.

The Nature theme files are in `~/.config/omarchy/themes/nature`.
The existing Catppuccin Mocha theme remains in its original directory.

Build and install:

```sh
go test ./...
go build -o "$HOME/.local/bin/theme-switch" .
```
