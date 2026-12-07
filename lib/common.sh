#!/usr/bin/env bash
# shellcheck shell=bash
# lib/common.sh - shared helpers for the setup scripts.
# Source this file; do not execute it directly.

[[ -n ${_LIB_COMMON_LOADED:-} ]] && return 0
_LIB_COMMON_LOADED=1

SETUP_VERSION="1.0.0"
export SETUP_VERSION

set -Eeuo pipefail

# --- Output ----------------------------------------------------------------
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
  C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_RED=$'\e[31m'
  C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'; C_BLUE=$'\e[34m'
else
  C_RESET=''; C_BOLD=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''
fi

info()  { printf '%s==>%s %s\n' "${C_BLUE}${C_BOLD}" "$C_RESET" "$*"; }
ok()    { printf '%s[ok]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf '%s[!!]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
error() { printf '%s[xx]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
die()   { error "$*"; exit 1; }

banner() {
  local title=$1 line
  line=$(printf '%*s' $(( ${#title} + 4 )) '' | tr ' ' '=')
  printf '\n%s\n  %s\n%s\n' "$line" "$title" "$line"
}

trap 'error "Command failed (line ${LINENO}): ${BASH_COMMAND}"' ERR

# --- Environment checks -----------------------------------------------------
require_root() {
  [[ $EUID -eq 0 ]] || die "This step needs root. Run: sudo $0"
}

# os_release KEY -> prints the value from /etc/os-release (empty if unset).
os_release() {
  # shellcheck disable=SC1090,SC1091
  ( . "${OS_RELEASE_FILE:-/etc/os-release}" 2>/dev/null && printf '%s' "${!1:-}" )
}

# --- Interaction ------------------------------------------------------------
# confirm "Question?" [Y|N]  -> exit status 0 for yes.
# With ASSUME_DEFAULTS=1 (or when stdin is not a terminal) the default is used.
confirm() {
  local prompt=$1 default=${2:-N} reply hint
  if [[ $default == [Yy] ]]; then hint='[Y/n]'; else hint='[y/N]'; fi
  if [[ ${ASSUME_DEFAULTS:-0} == 1 || ! -t 0 ]]; then
    reply=$default
  else
    read -r -p "$prompt $hint " reply || reply=$default
    reply=${reply:-$default}
  fi
  [[ $reply =~ ^([yY]|[yY][eE][sS])$ ]]
}

# choose_packages ARRAY_NAME [VERB]
# ARRAY entries look like "pkg1 pkg2|short description". Asks about each one
# and fills the global array CHOSEN with the package names that were accepted.
choose_packages() {
  local -n _items=$1
  local verb=${2:-Install} item pkgs desc
  local -a words
  CHOSEN=()
  for item in "${_items[@]}"; do
    pkgs=${item%%|*}
    desc=${item#*|}
    if confirm "${verb} ${pkgs} - ${desc}?" N; then
      read -ra words <<<"$pkgs"
      CHOSEN+=("${words[@]}")
    fi
  done
}

# --- Files ------------------------------------------------------------------
backup_file() {
  local file=$1 dest
  [[ -e $file ]] || return 0
  dest="${file}.bak.$(date +%Y%m%d-%H%M%S)"
  cp -a -- "$file" "$dest"
  info "Backed up ${file} -> ${dest}"
}

# --- Debian / apt -------------------------------------------------------------
require_debian() {
  local id like
  id=$(os_release ID)
  like=$(os_release ID_LIKE)
  if [[ $id != debian ]]; then
    if [[ " $like " == *" debian "* ]]; then
      warn "Detected '${id}' (Debian-based). These scripts target Debian itself."
    else
      die "These scripts target Debian (detected: ${id:-unknown})."
    fi
  fi
}

apt_refresh() {
  info "Updating package lists"
  apt-get update
  _APT_FRESH=1
}

apt_ensure_fresh() {
  [[ -n ${_APT_FRESH:-} ]] || apt_refresh
}

pkg_installed() {
  [[ $(dpkg-query -W -f='${Status}' "$1" 2>/dev/null) == *"ok installed"* ]]
}

pkg_available() {
  local candidate
  candidate=$(apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {print $2}')
  [[ -n $candidate && $candidate != "(none)" ]]
}

# install_pkgs [--apt-option ...] pkg...
# Installs every requested package that exists in the configured repositories
# and warns about the rest instead of aborting the whole transaction.
install_pkgs() {
  local -a opts=() want=()
  local pkg
  while [[ ${1:-} == --* ]]; do opts+=("$1"); shift; done
  apt_ensure_fresh
  for pkg in "$@"; do
    if pkg_available "$pkg"; then
      want+=("$pkg")
    else
      warn "Package not available, skipping: ${pkg}"
    fi
  done
  if ((${#want[@]} == 0)); then
    warn "Nothing to install."
    return 0
  fi
  info "Installing: ${want[*]}"
  apt-get install -y "${opts[@]}" "${want[@]}"
}

# purge_installed pkg... - purges only the packages that are actually installed.
purge_installed() {
  local -a present=()
  local pkg
  for pkg in "$@"; do
    if pkg_installed "$pkg"; then present+=("$pkg"); fi
  done
  if ((${#present[@]} == 0)); then
    info "None of the selected packages are installed."
    return 0
  fi
  info "Purging: ${present[*]}"
  apt-get purge -y "${present[@]}"
}

# Adds the 'non-free-firmware' component to Debian's own apt sources.
# Handles both the classic one-line format and the newer deb822 (.sources)
# format. Third-party repositories are left untouched.
enable_non_free_firmware() {
  local file changed=0 tmp
  local APT_DIR=${APT_DIR:-/etc/apt}
  local -a files=()
  [[ -f ${APT_DIR}/sources.list ]] && files+=("${APT_DIR}/sources.list")
  for file in "${APT_DIR}"/sources.list.d/*.list; do [[ -f $file ]] && files+=("$file"); done
  for file in "${files[@]}"; do
    if grep -Eq '^(deb|deb-src)[[:space:]].*debian\.org' "$file"; then
      backup_file "$file"
      sed -i -E '/^(deb|deb-src)[[:space:]].*debian\.org/ { /non-free-firmware/! { /[[:space:]]main([[:space:]]|$)/ s/$/ non-free-firmware/ } }' "$file"
      changed=1
    fi
  done
  for file in "${APT_DIR}"/sources.list.d/*.sources; do
    [[ -f $file ]] || continue
    if grep -Eq '^URIs:.*debian\.org' "$file"; then
      backup_file "$file"
      tmp=$(mktemp)
      awk '
        BEGIN { RS=""; FS="\n"; ORS="\n\n" }
        {
          isdebian = 0
          for (i = 1; i <= NF; i++) if ($i ~ /^URIs:.*debian\.org/) isdebian = 1
          out = ""
          for (i = 1; i <= NF; i++) {
            line = $i
            if (isdebian && line ~ /^Components:.*[[:space:]]main([[:space:]]|$)/ && line !~ /non-free-firmware/)
              line = line " non-free-firmware"
            out = out (i > 1 ? "\n" : "") line
          }
          print out
        }' "$file" > "$tmp"
      cat "$tmp" > "$file"
      rm -f "$tmp"
      changed=1
    fi
  done
  ((changed)) || warn "Found no Debian apt sources to modify automatically."
  return 0
}

# comment_primary_interface FILE
# Comments out every active line after the "primary network interface" marker
# that the Debian installer writes into /etc/network/interfaces.
comment_primary_interface() {
  local file=$1 tmp
  tmp=$(mktemp)
  awk '
    /^[[:space:]]*#.*[Pp]rimary network interface/ { seen = 1; print; next }
    seen && $0 !~ /^[[:space:]]*(#|$)/             { print "# " $0; next }
    { print }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}
