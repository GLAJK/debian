<div align="center">

# Debian KDE Setup

**Turn a Debian netinstall into a lean KDE Plasma desktop, tuned for AMD hardware.**

Interactive, re-runnable scripts. Every system file is backed up before it is touched.

[![CI](https://github.com/GLAJK/debian/actions/workflows/ci.yml/badge.svg)](https://github.com/GLAJK/debian/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/GLAJK/debian)](https://github.com/GLAJK/debian/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Debian 13](https://img.shields.io/badge/Debian-13_tested-A81D33?logo=debian&logoColor=white)](#requirements)

[Quick start](#quick-start) · [Steps](#steps) · [What it changes](#what-it-changes) · [Troubleshooting](#troubleshooting) · [Changelog](CHANGELOG.md)

</div>

## Features

- **Minimal by design.** Installs the Plasma essentials you actually need, with an option to skip recommended packages entirely.
- **AMD ready.** Microcode, GPU firmware, Mesa, Vulkan and VA-API, with optional 32-bit (Steam) and OpenCL support.
- **Handles `non-free-firmware`.** Detects when the firmware repository component is missing and offers to enable it, leaving third-party repositories untouched.
- **Wi-Fi works out of the box.** Hands networking from `ifupdown` to NetworkManager, so the Plasma network applet is not stuck on "unmanaged".
- **Safe to re-run.** Idempotent steps, timestamped backups, and a clear message when something is unavailable instead of a half-finished install.

## How it works

```mermaid
flowchart LR
    I(["sudo ./install.sh"]) --> A["01 AMD drivers"]
    A --> B["02 KDE Plasma"]
    B --> C["03 NetworkManager"]
    C --> D["04 KDE apps"]
    D --> E["05 CLI tools"]
    E --> F["06 Nerd Font"]
    F --> R(["Reboot"])
```

`install.sh` asks before each step, so you can skip any of them. Every script also runs on its own.

## Requirements

| | |
| --- | --- |
| **Distribution** | Debian 13 (Trixie) from the **netinst** image, with only *standard system utilities* selected (no desktop environment) |
| **Hardware** | An AMD CPU and/or GPU |
| **Network** | A working internet connection |
| **Tested on** | Debian 13 with an AMD CPU and GPU. Debian 12 should work but is untested, and some optional packages such as `eza` and `fastfetch` may not be available there. |

## Quick start

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/GLAJK/debian.git
cd debian
sudo ./install.sh
sudo reboot
```

To accept every default without questions, run `sudo ./install.sh --defaults`. Run `./install.sh --help` for all options.

## Steps

| Script | What it does |
| --- | --- |
| [`01-amd-drivers.sh`](scripts/01-amd-drivers.sh) | Installs AMD microcode, GPU firmware, Mesa, Vulkan and VA-API. Offers to enable `non-free-firmware`, i386 multiarch, OpenCL and the Xorg driver. |
| [`02-kde-minimal.sh`](scripts/02-kde-minimal.sh) | Installs Plasma, SDDM, Konsole and Dolphin plus the pieces a usable desktop needs (network, audio, power, screens). Offers to remove Discover, KHelpCenter, Plasma Welcome and KDE Connect. |
| [`03-network-manager.sh`](scripts/03-network-manager.sh) | Comments out the primary interface in `/etc/network/interfaces` and sets `managed=true` for NetworkManager. Takes effect after a reboot. |
| [`04-kde-optional-apps.sh`](scripts/04-kde-optional-apps.sh) | Optional KDE apps: Ark, Filelight, ISO Image Writer, Kate, Dragon Player, Elisa, Gwenview, Okular, Partition Manager, System Monitor, Spectacle. |
| [`05-apps.sh`](scripts/05-apps.sh) | Base utilities (git, curl, unzip, fontconfig) and optional tools: kitty, eza, bat, fastfetch, zram-tools. |
| [`06-fonts.sh`](scripts/06-fonts.sh) | Installs JetBrainsMono Nerd Font for your user. Run it **without** sudo (the installer does this for you). |

## After installing

```bash
vulkaninfo --summary   # Vulkan sees your GPU
vainfo                 # VA-API hardware video decoding
systemctl get-default  # graphical.target
```

Matching shell, terminal and system configuration lives in the [dotfiles](https://github.com/GLAJK/dotfiles) repository.

## What it changes

<details>
<summary><b>System changes, step by step</b></summary>

<br>

| Step | Changes |
| --- | --- |
| 01 | Installs packages. If you opt in, adds `non-free-firmware` to the Debian entries in `/etc/apt/sources.list` or `/etc/apt/sources.list.d/*.sources`, and runs `dpkg --add-architecture i386`. |
| 02 | Installs packages, purges any you choose to remove, then runs `systemctl enable sddm.service` and `systemctl set-default graphical.target`. |
| 03 | Edits `/etc/network/interfaces` and `/etc/NetworkManager/NetworkManager.conf`, then runs `systemctl enable NetworkManager.service`. |
| 04, 05 | Install packages only. |
| 06 | Downloads the latest JetBrainsMono Nerd Font release from GitHub into `~/.local/share/fonts/JetBrainsMonoNerdFont` and runs `fc-cache`. The archive is checked for corruption but not against a checksum. |

Backups are written next to the original file as `<file>.bak.<date>-<time>`.

</details>

<details>
<summary><b>Reverting</b></summary>

<br>

```bash
# restore a file the scripts edited
sudo cp /etc/network/interfaces.bak.<date>-<time> /etc/network/interfaces

# boot to a text console again
sudo systemctl set-default multi-user.target

# remove packages you no longer want
sudo apt purge <package> && sudo apt autoremove --purge

# remove the Nerd Font
rm -r ~/.local/share/fonts/JetBrainsMonoNerdFont && fc-cache -f
```

</details>

## Troubleshooting

| Symptom | Likely cause and fix |
| --- | --- |
| `Package not available, skipping: ...` | The package is not in your release's repositories. This is harmless; install it from another source if you need it. |
| `firmware-amd-graphics is still unavailable` | `non-free-firmware` is not enabled and could not be enabled automatically (for example, on a custom mirror). Add it to your Debian sources, run `sudo apt update`, then re-run step 01. |
| Wi-Fi is missing or shown as "unmanaged" in Plasma | `ifupdown` still manages the interface. Run `sudo ./scripts/03-network-manager.sh` and reboot. |
| Icons appear as empty boxes in the terminal | The Nerd Font is missing, or the terminal was not restarted. Run `./scripts/06-fonts.sh` without sudo and restart the terminal. |
| `Permission denied` when running `./install.sh` | The executable bit was lost, for example by downloading a ZIP. Run `chmod +x install.sh scripts/*.sh`. |

Still stuck? [Open an issue](https://github.com/GLAJK/debian/issues/new/choose) with the terminal output.

## Notes

- Package installs use `apt-get`. Packages missing from your release are skipped with a warning rather than aborting the whole run.
- Prompts use the default answer when no terminal is attached or `--defaults` is passed, so unattended runs never remove software.
- The scripts target Debian itself. Derivatives run with a warning but are not supported.

## Development

```bash
shellcheck -S warning -x install.sh lib/*.sh scripts/*.sh tests/*.sh   # lint
bash tests/test.sh                                                     # unit tests, no root needed
```

Shared helpers (logging, prompts, apt wrappers) live in [`lib/common.sh`](lib/common.sh). CI runs both commands on every push. See [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, and [SECURITY.md](SECURITY.md) to report a vulnerability.

## License

[MIT](LICENSE)
