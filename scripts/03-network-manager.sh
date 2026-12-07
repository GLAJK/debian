#!/usr/bin/env bash
# Hand network management from ifupdown to NetworkManager so the Plasma
# network applet works (Debian netinst configures /etc/network/interfaces).
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

require_root
require_debian
banner "NetworkManager hand-over"

INTERFACES=${INTERFACES:-/etc/network/interfaces}
NM_CONF=${NM_CONF:-/etc/NetworkManager/NetworkManager.conf}

if ! pkg_installed network-manager; then
  warn "network-manager is not installed."
  if confirm "Install it now?" Y; then
    install_pkgs network-manager
  else
    die "NetworkManager is required for this step."
  fi
fi

# 1. Stop ifupdown from managing the primary interface.
if [[ -f $INTERFACES ]]; then
  active=$(grep -E '^[[:space:]]*(auto|allow-hotplug|iface)[[:space:]]+' "$INTERFACES" |
    grep -Ev '[[:space:]]lo([[:space:]]|$)' || true)
  if [[ -z $active ]]; then
    ok "${INTERFACES} has no active interface entries."
  elif grep -qiE '^[[:space:]]*#.*primary network interface' "$INTERFACES"; then
    echo "These entries will be commented out:"
    echo "$active" | sed 's/^/    /'
    if confirm "Comment out the primary interface section in ${INTERFACES}?" Y; then
      backup_file "$INTERFACES"
      comment_primary_interface "$INTERFACES"
      ok "Updated ${INTERFACES}"
    fi
  else
    warn "Could not find the 'primary network interface' marker in ${INTERFACES}."
    warn "Comment out the active interface entries by hand, then re-run this script."
  fi
fi

# 2. Tell NetworkManager it may manage interfaces listed by ifupdown.
if [[ ! -f $NM_CONF ]]; then
  mkdir -p "$(dirname "$NM_CONF")"
  printf '[main]\nplugins=ifupdown,keyfile\n\n[ifupdown]\nmanaged=true\n' > "$NM_CONF"
  ok "Created ${NM_CONF}"
elif grep -q '^managed=true' "$NM_CONF"; then
  ok "NetworkManager is already set to managed=true."
elif grep -q '^managed=' "$NM_CONF"; then
  backup_file "$NM_CONF"
  sed -i 's/^managed=.*/managed=true/' "$NM_CONF"
  ok "Set managed=true in ${NM_CONF}"
else
  backup_file "$NM_CONF"
  printf '\n[ifupdown]\nmanaged=true\n' >> "$NM_CONF"
  ok "Added managed=true to ${NM_CONF}"
fi

systemctl enable NetworkManager.service

warn "Not restarting networking now (it would drop your connection). Reboot to apply."
