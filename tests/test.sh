#!/usr/bin/env bash
# Unit tests for the shared helpers in lib/common.sh and the entry points.
# Needs no root, network or package manager: system tools are replaced by stubs.
#
#   bash tests/test.sh
#
# Arrays are passed to choose_packages by name, which ShellCheck cannot follow.
# shellcheck disable=SC2034
set -uo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# shellcheck source=../lib/common.sh
source "${ROOT}/lib/common.sh"
# The library enables strict mode; the harness must survive failing tests.
set +eE
trap - ERR

PASS=0
FAIL=0

run_test() {
  local name=$1 status
  # Run as a plain statement (not inside `if`): bash ignores `set -e` in any
  # command evaluated as a condition, which would hide every failing assertion
  # except the last one.
  (
    set -Eeuo pipefail
    trap 'printf "    failed at line %s: %s\n" "$LINENO" "$BASH_COMMAND" >&2' ERR
    "$name"
  ) >"${WORK}/out" 2>&1
  status=$?
  if ((status == 0)); then
    printf 'ok    %s\n' "$name"
    PASS=$((PASS + 1))
  else
    printf 'FAIL  %s\n' "$name"
    sed 's/^/      /' "${WORK}/out"
    FAIL=$((FAIL + 1))
  fi
}

# --- assertions ---------------------------------------------------------------
assert_eq() {
  [[ $1 == "$2" ]] || { printf 'expected: %q\nactual:   %q\n' "$2" "$1"; return 1; }
}
assert_contains() {
  [[ $1 == *"$2"* ]] || { printf 'expected output to contain: %s\nactual output:\n%s\n' "$2" "$1"; return 1; }
}
assert_not_contains() {
  [[ $1 != *"$2"* ]] || { printf 'expected output NOT to contain: %s\nactual output:\n%s\n' "$2" "$1"; return 1; }
}
assert_file_has() {
  grep -qF -- "$2" "$1" || { printf 'expected %s to contain: %s\n--- file:\n' "$1" "$2"; cat "$1"; return 1; }
}
assert_file_lacks() {
  if grep -qF -- "$2" "$1"; then printf 'expected %s NOT to contain: %s\n--- file:\n' "$1" "$2"; cat "$1"; return 1; fi
}
# assert_dies CMD... - the command (run in a subshell) must exit non-zero.
assert_dies() {
  if ( "$@" ) >/dev/null 2>&1; then printf 'expected failure but succeeded: %s\n' "$*"; return 1; fi
}

# make_stub NAME BODY - creates an executable stub in $STUBS.
make_stub() {
  mkdir -p "$STUBS"
  printf '#!/bin/sh\n%s\n' "$2" > "${STUBS}/$1"
  chmod +x "${STUBS}/$1"
}
STUBS="${WORK}/stubs"

# --- generic tests (identical in every setup repository) ------------------------
test_confirm_uses_default_without_a_terminal() {
  ASSUME_DEFAULTS=1
  confirm "?" Y
  assert_dies confirm "?" N
  ASSUME_DEFAULTS=0
  confirm "?" Y </dev/null
  assert_dies confirm "?" N </dev/null
}

test_choose_packages_selects_nothing_by_default() {
  ASSUME_DEFAULTS=1
  local -a items=("kate|editor" "ark foo|archiver")
  choose_packages items
  assert_eq "${#CHOSEN[@]}" 0
}

test_choose_packages_splits_multi_package_entries() {
  confirm() { return 0; }
  local -a items=("kate|editor" "ark foo|archiver")
  choose_packages items
  assert_eq "${CHOSEN[*]}" "kate ark foo"
}

test_os_release_reads_values() {
  printf 'ID=debian\nVERSION_ID="13"\n' > "${WORK}/os"
  OS_RELEASE_FILE="${WORK}/os"
  assert_eq "$(os_release ID)" debian
  assert_eq "$(os_release VERSION_ID)" 13
  assert_eq "$(os_release MISSING_KEY)" ""
}

test_backup_file_keeps_the_original() {
  echo data > "${WORK}/f"
  backup_file "${WORK}/f" >/dev/null
  local -a copies=("${WORK}"/f.bak.*)
  assert_eq "${#copies[@]}" 1
  assert_eq "$(cat "${copies[0]}")" data
  assert_eq "$(cat "${WORK}/f")" data
}

test_version_matches_the_changelog() {
  local top
  top=$(grep -m1 -oE '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "${ROOT}/CHANGELOG.md" | tr -d '#[] ')
  assert_eq "$SETUP_VERSION" "$top"
}

test_install_script_reports_version_and_help() {
  assert_eq "$(bash "${ROOT}/install.sh" --version)" "$SETUP_VERSION"
  assert_contains "$(bash "${ROOT}/install.sh" --help)" "Usage:"
}

test_every_script_parses() {
  local f
  for f in "${ROOT}"/install.sh "${ROOT}"/lib/*.sh "${ROOT}"/scripts/*.sh "${ROOT}"/tests/*.sh; do
    bash -n "$f"
  done
}

test_entry_points_are_executable() {
  local f
  for f in "${ROOT}"/install.sh "${ROOT}"/scripts/*.sh; do
    [[ -x $f ]] || { echo "not executable: $f"; return 1; }
  done
}

# --- Debian-specific tests ---------------------------------------------------------
test_require_debian_accepts_debian_and_rejects_others() {
  printf 'ID=debian\n' > "${WORK}/os-debian"
  printf 'ID=fedora\n' > "${WORK}/os-fedora"
  OS_RELEASE_FILE="${WORK}/os-debian"
  require_debian
  OS_RELEASE_FILE="${WORK}/os-fedora"
  assert_dies require_debian
}

test_non_free_firmware_is_added_to_classic_sources() {
  local dir="${WORK}/apt1"
  mkdir -p "${dir}/sources.list.d"
  cat > "${dir}/sources.list" <<'LIST'
deb http://deb.debian.org/debian trixie main
deb-src http://deb.debian.org/debian trixie main
deb http://security.debian.org/debian-security trixie-security main contrib
deb http://deb.debian.org/debian trixie-updates main non-free-firmware
deb https://brave-browser-apt-release.s3.brave.com/ stable main
LIST
  APT_DIR=$dir enable_non_free_firmware >/dev/null 2>&1
  assert_file_has "$dir/sources.list" "deb http://deb.debian.org/debian trixie main non-free-firmware"
  assert_file_has "$dir/sources.list" "deb-src http://deb.debian.org/debian trixie main non-free-firmware"
  assert_file_has "$dir/sources.list" "trixie-security main contrib non-free-firmware"
  assert_file_has "$dir/sources.list" "deb https://brave-browser-apt-release.s3.brave.com/ stable main"
  assert_file_lacks "$dir/sources.list" "stable main non-free-firmware"
  assert_file_lacks "$dir/sources.list" "non-free-firmware non-free-firmware"
}

test_non_free_firmware_is_added_to_deb822_sources() {
  local dir="${WORK}/apt2"
  mkdir -p "${dir}/sources.list.d"
  cat > "${dir}/sources.list.d/debian.sources" <<'SRC'
Types: deb
URIs: http://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main

Types: deb
URIs: https://example.org/thirdparty
Suites: stable
Components: main

Types: deb
URIs: http://security.debian.org/debian-security
Suites: trixie-security
Components: main contrib
SRC
  APT_DIR=$dir enable_non_free_firmware >/dev/null 2>&1
  local out
  out=$(cat "${dir}/sources.list.d/debian.sources")
  assert_contains "$out" "Components: main non-free-firmware"
  assert_contains "$out" "Components: main contrib non-free-firmware"
  # the third-party stanza must keep its original components
  assert_contains "$out" $'URIs: https://example.org/thirdparty\nSuites: stable\nComponents: main\n'
}

test_non_free_firmware_edit_is_idempotent() {
  local dir="${WORK}/apt3"
  mkdir -p "${dir}/sources.list.d"
  echo "deb http://deb.debian.org/debian trixie main" > "${dir}/sources.list"
  APT_DIR=$dir enable_non_free_firmware >/dev/null 2>&1
  APT_DIR=$dir enable_non_free_firmware >/dev/null 2>&1
  assert_file_lacks "$dir/sources.list" "non-free-firmware non-free-firmware"
}

test_comment_primary_interface_only_touches_the_primary_stanza() {
  cat > "${WORK}/interfaces" <<'IF'
source /etc/network/interfaces.d/*

# The loopback network interface
auto lo
iface lo inet loopback

# The primary network interface
allow-hotplug wlp3s0
iface wlp3s0 inet dhcp
	wpa-ssid MyWifi
IF
  comment_primary_interface "${WORK}/interfaces"
  # (multi-line check: `grep -F` would treat the newline as two separate patterns)
  assert_contains "$(cat "${WORK}/interfaces")" $'\nauto lo\niface lo inet loopback\n'
  assert_contains "$(cat "${WORK}/interfaces")" $'# The primary network interface\n# allow-hotplug wlp3s0\n'
  assert_file_has "${WORK}/interfaces" "source /etc/network/interfaces.d/*"
  assert_file_has "${WORK}/interfaces" "# allow-hotplug wlp3s0"
  assert_file_has "${WORK}/interfaces" "# iface wlp3s0 inet dhcp"
  assert_file_has "${WORK}/interfaces" "# 	wpa-ssid MyWifi"
  # a second run must not stack comment markers
  comment_primary_interface "${WORK}/interfaces"
  assert_file_lacks "${WORK}/interfaces" "# # "
}

test_install_pkgs_skips_packages_missing_from_the_release() {
  make_stub apt-get 'echo "[apt-get] $*"'
  make_stub apt-cache 'case "$2" in kate) echo "  Candidate: 1.0";; *) echo "  Candidate: (none)";; esac'
  local out
  out=$(PATH="${STUBS}:${PATH}" install_pkgs kate no-such-package 2>&1)
  assert_contains "$out" "[apt-get] install -y kate"
  assert_contains "$out" "Package not available, skipping: no-such-package"
  assert_not_contains "$out" "install -y kate no-such-package"
}

test_purge_installed_only_purges_installed_packages() {
  make_stub apt-get 'echo "[apt-get] $*"'
  make_stub dpkg-query 'case "$3" in kate) echo "install ok installed";; *) exit 1;; esac'
  local out
  out=$(PATH="${STUBS}:${PATH}" purge_installed kate not-installed 2>&1)
  assert_contains "$out" "[apt-get] purge -y kate"
  assert_not_contains "$out" "not-installed"
}

# --- runner -----------------------------------------------------------------------------
for name in $(declare -F | awk '{print $3}' | grep '^test_' | sort); do
  run_test "$name"
done

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
