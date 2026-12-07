#!/usr/bin/env bash
# The arrays below are read by name (nameref) in choose_packages, which ShellCheck cannot see.
# shellcheck disable=SC2034
# Minimal KDE Plasma desktop with optional debloating.
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

require_root
require_debian
banner "KDE Plasma (minimal)"

# Everything a usable desktop needs, listed explicitly so the result is the
# same whether or not recommended packages are installed.
PACKAGES=(
  plasma-desktop
  sddm
  konsole
  dolphin
  dolphin-plugins
  kscreen
  plasma-nm
  plasma-pa
  powerdevil
  xdg-desktop-portal-kde
  pipewire-audio
)

apt_opts=()
if confirm "Skip recommended packages for a leaner install? (you can add pieces back later)" N; then
  apt_opts+=(--no-install-recommends)
fi

install_pkgs "${apt_opts[@]}" "${PACKAGES[@]}"

REMOVABLE=(
  "plasma-discover plasma-discover-common|Discover software centre (leaves apt as your only package manager)"
  "khelpcenter|KDE help browser"
  "plasma-welcome|first-run welcome wizard"
  "kdeconnect|phone integration"
)

info "Optional clean-up"
choose_packages REMOVABLE Remove
if ((${#CHOSEN[@]})); then
  purge_installed "${CHOSEN[@]}"
fi

if confirm "Run 'apt autoremove --purge' to clear orphaned dependencies?" N; then
  apt-get autoremove --purge -y
fi

info "Enabling the SDDM login manager and graphical boot"
systemctl enable sddm.service
systemctl set-default graphical.target

ok "KDE installed. Next: run 03-network-manager.sh if you use Wi-Fi, then reboot."
