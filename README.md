# Zanken

A Niri-based Linux workspace.

## Screenshots

| | |
|---|---|
| ![Desktop](docs/assets/screenshots/screenshot-2026-05-31_12-08-14.png) | ![Wallpaper picker](docs/assets/screenshots/screenshot-2026-05-31_12-08-21.png) |
| Desktop with Quickshell bar | Wallpaper picker |
| ![Wallpaper picker](docs/assets/screenshots/screenshot-2026-05-31_12-08-29.png) | ![Music popup](docs/assets/screenshots/screenshot-2026-05-31_12-08-42.png) |
| Wallpaper selection | Now Playing popup |
| ![Music player](docs/assets/screenshots/screenshot-2026-05-31_12-09-01.png) | ![Lock screen](docs/assets/screenshots/screenshot-2026-05-31_12-13-53.png) |
| rmpc music player | Lock screen (qylock) |
| ![Dashboard](docs/assets/screenshots/dashboard.png) | |
| Quickshell dashboard | |

Built around the [Niri](https://github.com/YaLTeR/niri) scrolling compositor and [Quickshell](https://quickshell.outfoxxed.me/), with 300+ scripts for desktop and hardware tasks.

## Install

> The installer uses the latest signed stable release. The desktop install was tested
> end to end on a fresh minimal Arch Linux virtual machine on 2026-11-04, before 4.0.0.
> It has not been tested as a fresh install on bare metal, with NVIDIA graphics, or
> with disk encryption.

**Requirements:** x86_64 Arch Linux or an Arch-based distribution (CachyOS works), a
regular user with `sudo`, and an internet connection. Run the installer from a TTY
(log out of any graphical session first), as your regular user, never as root.

### Desktop install on an existing Arch system (recommended)

This replaces your Niri/Quickshell desktop configuration with Zanken's. It does not
touch disks or partitions or replace your bootloader, and it backs up the configs it
replaces. The boot animation adds `quiet splash` to your kernel command line and
rebuilds the initramfs.

```bash
sudo pacman -Syu --needed git python jq

# Trust the Zanken publisher key, which signs every stable release
mkdir -p ~/.config/zanken
echo 'zanken-publisher namespaces="git" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKvJo3vmoJpfb4O5Rc2Al8HD1+SpaMJL0+R04Z2skB/w' > ~/.config/zanken/release-allowed-signers

bash <(curl -fsSL https://raw.githubusercontent.com/selfAnnihilator/zanken/main/boot.sh) --desktop
```

Type `REPLACE` when asked, then confirm the installer prompt. When it finishes, reboot.
You get the Pixel Sakura login screen; choose **Zanken (Niri)** from the session menu.
The first install downloads a large package set and a 300 MB wallpaper library, so
allow time and disk space (40 GB is comfortable).

### Full install on a fresh Arch system

For a clean x86_64 Arch install with a Btrfs root and Limine. This path provisions
the whole system, including bootloader and snapshot configuration, so use it only on
a machine you are happy to reconfigure.

First add the publisher key as shown above, then run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/selfAnnihilator/zanken/main/boot.sh)
```

### Add the login screen to an existing Zanken install

```bash
~/zanken/bin/zanken-setup-login
```

Installs SDDM with the Pixel Sakura theme and enables it for the next boot. The boot
animation is installed too, but it is not working yet on every setup.

### Add the lock screen themes or browser setup to an existing Zanken install

```bash
zanken-setup-lock-themes   # the qylock themes: 550 MB download, 1.1 GB on disk
zanken-setup-qutebrowser   # theme, bar and start page; backs up files it replaces
```

New desktop installs include both.

### Updating

```bash
zanken update --fetch
```

This updates desktop files (bar, scripts, themes, configuration). A release that adds
packages or changes system setup (anything under `install/` or `migrations/`) is refused
by `zanken update`. The desktop installer also refuses an already managed install;
use a documented component setup command where available, or wait for an upgrade
path covering those system changes.

See [Installation](docs/installation.md) and [Replace an existing Niri desktop](docs/desktop-takeover.md)
for details, rollback and recovery.

## What's included

- **[Niri](https://github.com/YaLTeR/niri)** — scrolling tiling Wayland compositor
- **[Quickshell](https://quickshell.outfoxxed.me/)** — QML bar with audio, wifi, bluetooth, music, weather popups
- **308 scripts** — `zanken-*` commands for everything from themes to hardware detection
- **21 built-in themes** — tokyo-night, catppuccin, kanagawa, gruvbox, nord, and more
- **Dynamic wallpaper colors** — palette extracted from wallpaper via zanken-wallpaper-colors

## Documentation

**[selfAnnihilator.github.io/zanken](https://selfAnnihilator.github.io/zanken)**

Build or preview the documentation locally with `mkdocs build --strict --clean`
or `mkdocs serve`. See [Documentation Development](docs/development.md) for
the required Arch packages and command-reference workflow.

- [Installation](https://selfAnnihilator.github.io/zanken/installation)
- [Keybinds](https://selfAnnihilator.github.io/zanken/keybinds)
- [Themes](https://selfAnnihilator.github.io/zanken/themes)
- [Commands](https://selfAnnihilator.github.io/zanken/commands)
- [Configuration](https://selfAnnihilator.github.io/zanken/configuration)

## Quick reference

```bash
zanken-theme-set tokyo-night    # switch theme
zanken-theme-bg-set wall.jpg    # set wallpaper + extract palette
zanken-audio-input-mute         # toggle microphone
zanken-capture-screenshot       # take screenshot
zanken-default-terminal kitty   # change default terminal
```

## Structure

```
zanken/
├── bin/          # 308 zanken-* scripts (on $PATH)
├── config/       # Base configs
├── default/      # Default app and managed desktop configs
├── themes/       # 21 built-in color themes
├── install/      # Install phase scripts
└── migrations/   # Version migration scripts
```

## Credits

Quickshell bar and popups derived from [bjarneo/quickshell](https://github.com/bjarneo/quickshell).

Lock screen and SDDM theme derived from [Darkkal44/qylock](https://github.com/Darkkal44/qylock).

## License

[MIT](LICENSE)
