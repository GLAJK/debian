# Changelog

All notable changes to this project are documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

First stable release. Tested on Debian 13 (Trixie) with an AMD CPU and GPU.

### Added

- `install.sh` runs every step in order and asks before each one; `--defaults` accepts every default and `--version` prints the version.
- AMD support: microcode, GPU firmware, Mesa, Vulkan and VA-API, with opt-in 32-bit (i386), OpenCL and Xorg driver packages.
- Detection of a missing `non-free-firmware` component, with an opt-in fix for both the classic and the deb822 apt source formats. Third-party repositories are left untouched.
- Minimal KDE Plasma install with optional removal of Discover, KHelpCenter, Plasma Welcome and KDE Connect.
- NetworkManager hand-over from `ifupdown`, so the Plasma network applet can manage Wi-Fi.
- Optional KDE applications and CLI tools, and the JetBrainsMono Nerd Font installed for the current user.
- Timestamped backups (`*.bak.<date>`) of every system file the scripts edit.
- Shared helper library (`lib/common.sh`) with logging, prompts and apt wrappers that skip packages missing from the release.
- ShellCheck and unit tests in CI, Dependabot for GitHub Actions, a security policy and issue and pull request templates.
