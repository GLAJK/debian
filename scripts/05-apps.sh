#!/usr/bin/env bash
# The arrays below are read by name (nameref) in choose_packages, which ShellCheck cannot see.
# shellcheck disable=SC2034
# Terminal tools and base utilities.
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

require_root
require_debian
banner "Apps & CLI utilities"

if confirm "Install base utilities (git, curl, unzip, fontconfig)?" Y; then
  install_pkgs git curl unzip fontconfig
fi

APPS=(
  "kitty|GPU-accelerated terminal emulator"
  "eza|modern replacement for ls (used by the shell aliases)"
  "bat|cat with syntax highlighting"
  "fastfetch|system information tool"
  "zram-tools|compressed swap in RAM"
)

choose_packages APPS
if ((${#CHOSEN[@]})); then
  install_pkgs "${CHOSEN[@]}"
else
  info "No extra tools selected."
fi

ok "Done. Note: Debian installs bat as 'batcat' (the Dotfiles aliases handle this)."
