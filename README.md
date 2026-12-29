# Hyprglass

A wallpaper-driven Hyprland desktop for Arch Linux. Pick a wallpaper with **Super + X** and the desktop, terminal and panels follow its colors. Choose a specific accent with **Super + Shift + X**. Your choice is remembered separately for each wallpaper.

- Three floating Waybar capsules with a centered clock, window title and collapsible tray
- Quickshell app search, calculator, calendar, notifications, Wi-Fi, Bluetooth and power controls
- Left-edge notes panel with automatic local saving
- Right-edge volume and brightness sliders, plus lighter effects on battery
- Kitty with Fish, Starship, battery percentage, Fastfetch, Zoxide, Eza and Bat
- Region and full-screen screenshots saved to Pictures/Screenshots and copied to the clipboard

## Install

Start with an up-to-date Arch Linux installation, working Wayland graphics, a systemd user session, Python 3, sudo and an existing **paru** or **yay** installation if you need AUR packages. This configuration uses Hyprland's Lua interface. The development machine ran Hyprland 0.57.2, Waybar 0.16.0, Quickshell 0.3.2, Matugen 4.2 and skwd-wall-v2 beta 29.

Download and extract the repository or clone it. Open a terminal in the directory containing `install.sh`. Review [the installer](installer.py) and [package lists](packages/) before proceeding. Save your work first. Hyprland may reload when its files change.

```bash
bash install.sh --dry-run
bash install.sh
```

Run as your normal user. The installer lists missing packages and files to create or replace, then asks for confirmation. Pacman uses sudo. The AUR helper runs as your user and keeps its usual review prompts. No remote scripts are piped to a shell.

For the original laptop scale and optional GTK and Qt colors, use this **instead** of the default install.

```bash
bash install.sh --scale 1.25 --toolkits
```

| Option | Effect |
| --- | --- |
| `--dry-run` | Show the plan without installing packages or writing files |
| `--no-packages` | Install config files only, useful for manually managed dependencies |
| `--toolkits` | Add GTK 3 and 4 palette imports and configure QtEngine with Darkly and Papirus |
| `--scale 1.25` | Set the default output scale. The default is 1 |
| `--yes` | Skip the installer's confirmation. Package manager prompts remain |
| `--restore ID` | Undo the file changes from one backup |

The installer copies individual files into the standard `~/.config` tree. It refuses symlinks along managed paths. It does not replace entire directories, change the login shell, configure a display manager or switch your network manager. It preserves existing skwd settings and per-wallpaper overrides. Optional toolkit integration affects other apps in your user account and replaces the QtEngine config after backing it up.

## First session

1. Log out when ready and select Hyprland. If you use a custom startup command, ensure it loads `~/.config/hypr/hyprland.lua`. Keep another login session or TTY available for recovery.
2. Make sure NetworkManager, Bluetooth and PipeWire with WirePlumber are running for the features you use. Configure your own authentication agent if needed. Avoid running a second bar, notification daemon or wallpaper manager. Qlipper starts with the desktop and keeps clipboard history.
3. Add your own wallpapers to `~/Pictures/Wallpapers` and select one with **Super + X**. Check the wallpaper directory in skwd if the list is empty. Use the skwd-walld service supplied by skwd-deck. If you already run the conflicting skwd-daemon service, resolve that conflict before starting this desktop.
4. Run `~/.config/hypr/scripts/session-check`. A one-time check also writes `~/.local/state/hypr/desktop-login.log` about 20 seconds after startup, respecting XDG_STATE_HOME.

A bundled palette keeps the UI usable before the first selection. Wallpapers and third-party character artwork are excluded. To show a random image in Fastfetch, place your own PNG, JPEG or WebP files under `~/.config/kitty/fastfetch/images/`.

## Controls

| Input | Action |
| --- | --- |
| Tap Super | App launcher or calculator |
| Super + Enter / E / W | Kitty / Dolphin / default browser |
| Super + Q / F / Space | Close / fullscreen / float |
| Super + arrows / Super + Alt + arrows | Focus / move a window |
| Super + 1–0 / Alt + 1–0 | Select a workspace / move the window there |
| Super + left or right drag | Move or resize |
| Super + X | Wallpaper selector |
| Super + Shift + X | Pick an accent. Tab switches to the screen snapshot. Click or Enter applies. Escape cancels |
| Super + Ctrl + X | Restore automatic colors for this wallpaper |
| Super + Shift + S / Print | Region / full-screen capture |
| Three fingers horizontally / up / down | Change workspace / enter fullscreen / exit fullscreen |
| Clock / bell / right-click bell | Calendar / notification center / Do Not Disturb |
| Tray triangle / clipboard icon | Expand tray / toggle Qlipper |
| Hover near the middle of the left edge | Click + to create a note or a number to switch. Scroll the tab row for older notes. Press Escape or click outside to close |
| Hover near the middle of the right edge | Volume and brightness. Right-click volume to mute |

## Fullscreen games

Steam windows with a numeric `steam_app_` class and Gamescope windows open fullscreen. Common launcher and crash reporter titles are excluded. Press **Super + F** to leave fullscreen.

For a game with a different identifier, run `hyprctl clients` while it is open. Find the game window’s `initialClass` and add a pattern to the list in [games.lua](config/hypr/modules/games.lua). For example, use `"MyGame[.]exe",` for `MyGame.exe`. Edit the installed copy in `~/.config/hypr/modules/games.lua`, reload with `hyprctl reload config-only`, and reopen the game. These rules apply when windows are created.

## Customize and troubleshoot

Notes autosave as unencrypted text in `~/.local/state/hyprglass/notes.json` (or `$XDG_STATE_HOME/hyprglass/notes.json`). The first launch imports the previous `notes.txt` as note 1 and leaves the original intact. They stay outside the repository and installer backups. Notes stay hidden in fullscreen. Moving away immediately retracts the preview. Click inside to keep editing until you press Escape or click outside.

- **Hardware** — The installer looks for a connected Ethernet interface, a wireless interface and a system battery. Adjust `~/.config/waybar/config.jsonc` after swapping adapters. Brightness uses the backlight class and needs a supported device with user permissions. External monitor brightness may require separate tools.
- **Input** — Edit `~/.config/hypr/hyprland.lua` for the keyboard layout and monitor overrides. Edit `modules/keybindings.lua` for shortcuts. Alt + digits takes precedence over browser tab shortcuts.
- **Theme** — Existing skwd users should enable Matugen with wallpaper colors. Check `journalctl --user -u hypr-wallpaper-theme`. The watcher uses the skwd cache and retains the last valid palette on errors.
- **Panels** — Check `journalctl --user -u desktop-quickshell` and `hyprctl configerrors`. If Quickshell reports a Qt build mismatch, update the matching packages together or rebuild Quickshell against the installed Qt version.
- **Updates** — Rerun the installer with the same options after reviewing a dry run. Changes to managed files can be replaced. Keep custom edits in your own fork.

## Restore

Each operation that changes files creates a private backup under `${XDG_STATE_HOME:-$HOME/.local/state}/hyprglass/`. The installer prints its ID and undo command. From the extracted project directory, replace BACKUP_ID with that ID.

```bash
bash install.sh --restore BACKUP_ID --dry-run
bash install.sh --restore BACKUP_ID
```

Restore from a different session if the desktop is unstable. Each restore first backs up the current files, then restores replaced files and removes files created by that install. Review the preview for edits made since installation. Restore multiple installs newest first. Packages, runtime caches, empty folders and wallpaper choices are left in place.

## Development

The installer tests use temporary home directories. The theme tests require Matugen and Python GObject. Run them from the project root as a regular user.

```bash
python3 -B -m unittest discover -s tests -v
python3 -B config/hypr/theme/test_sync.py
```

Configuration lives in [config](config/), optional Qt settings in [toolkits](toolkits/) and dependency lists in [packages](packages/). Keep personal paths, screenshots of private windows, caches and local backups out of commits.
