#!/usr/bin/env bash
# The arrays below are read by name (nameref) in choose_packages, which ShellCheck cannot see.
# shellcheck disable=SC2034
# Optional native KDE applications.
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

require_root
require_debian
banner "Optional KDE applications"

APPS=(
  "ark|archive manager (zip, tar, 7z)"
  "filelight|disk usage visualiser"
  "isoimagewriter|bootable USB writer"
  "kate|advanced text editor"
  "dragonplayer|simple video player"
  "elisa|music player"
  "gwenview|image viewer"
  "okular|PDF and document viewer"
  "partitionmanager|disk partition utility"
  "plasma-systemmonitor|system monitor and task manager"
  "spectacle|screenshot tool"
)

choose_packages APPS
if ((${#CHOSEN[@]} == 0)); then
  info "Nothing selected."
  exit 0
fi

install_pkgs --no-install-recommends "${CHOSEN[@]}"
ok "Applications installed."
