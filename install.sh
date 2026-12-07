#!/usr/bin/env bash
# Runs the setup steps in order, asking before each one.
#
#   sudo ./install.sh              interactive
#   sudo ./install.sh --defaults   run every step, accepting each prompt's default
set -Eeuo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<USAGE
Usage: sudo ./install.sh [--defaults] [--version] [--help]

  --defaults   Do not ask questions; use the default answer for every prompt.
  --version    Print the version and exit.
  --help       Show this help.
USAGE
}

for arg in "$@"; do
  case $arg in
    --defaults) export ASSUME_DEFAULTS=1 ;;
    --version)  echo "${SETUP_VERSION}"; exit 0 ;;
    -h|--help)  usage; exit 0 ;;
    *)          usage >&2; die "Unknown option: ${arg}" ;;
  esac
done

require_root
require_debian

banner "Debian KDE setup v${SETUP_VERSION}"

STEPS=(
  "01-amd-drivers.sh|AMD drivers and firmware"
  "02-kde-minimal.sh|Minimal KDE Plasma desktop"
  "03-network-manager.sh|Hand networking to NetworkManager"
  "04-kde-optional-apps.sh|Optional KDE applications"
  "05-apps.sh|CLI tools and base utilities"
)

for step in "${STEPS[@]}"; do
  script=${step%%|*}
  label=${step#*|}
  if confirm "Run step: ${label}?" Y; then
    "${SCRIPT_DIR}/scripts/${script}"
  else
    info "Skipped: ${label}"
  fi
done

# The font goes into your home directory, so it runs as the invoking user.
if [[ -n ${SUDO_USER:-} && $SUDO_USER != root ]]; then
  if confirm "Run step: JetBrainsMono Nerd Font (as ${SUDO_USER})?" Y; then
    sudo -u "$SUDO_USER" -H "${SCRIPT_DIR}/scripts/06-fonts.sh"
  fi
else
  warn "Run scripts/06-fonts.sh as your normal user to install the Nerd Font."
fi

banner "All done - reboot to start KDE Plasma"
