# Zanken

**Zanken** is a standalone Arch Linux desktop environment built around the [Niri](https://github.com/YaLTeR/niri) scrolling compositor and [Quickshell](https://quickshell.outfoxxed.me/).

## What it is

- **Compositor**: [Niri](https://github.com/YaLTeR/niri) — a scrolling tiling Wayland compositor
- **Bar**: [Quickshell](https://quickshell.outfoxxed.me/) — QML-based desktop shell with popups for audio, wifi, bluetooth, music, weather
- **Notifications**: Quickshell notification server with sender-provided actions and inline replies
- **Terminal**: [Foot](https://codeberg.org/dnkl/foot)
- **Launcher**: OmniMenu — built-in Quickshell search (`Mod+Space`)
- **Scripts**: `zanken-*` commands covering everything from theming to hardware detection
- **Themes**: 21 built-in color themes, dynamic wallpaper-based palette generation via zanken-wallpaper-colors

## What it is not

Zanken is not a distro. It is a dotfiles + script layer that runs on top of Arch Linux. It assumes you have already installed Arch.

## Quickstart

From a logged-out TTY on an existing
x86_64 Arch system, run as a regular user with sudo. This replaces desktop
configuration with backups; see the installation page before proceeding.

```bash
sudo pacman -Syu --needed git python jq
mkdir -p ~/.config/zanken
echo 'zanken-publisher namespaces="git" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKvJo3vmoJpfb4O5Rc2Al8HD1+SpaMJL0+R04Z2skB/w' > ~/.config/zanken/release-allowed-signers
bash <(curl -fsSL https://raw.githubusercontent.com/selfAnnihilator/zanken/main/boot.sh) --desktop
```

See [Installation](installation.md) for full details.

## Structure

```
zanken/
├── bin/          # zanken-* commands
├── config/       # Base app configs
├── default/      # Default app and managed desktop configs
├── themes/       # 21 built-in color themes
├── install/      # Install phase scripts
└── migrations/   # Version migration scripts
```
