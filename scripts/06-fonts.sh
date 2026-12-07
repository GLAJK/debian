#!/usr/bin/env bash
# JetBrainsMono Nerd Font for the current user (no root needed).
# The terminal config, eza icons and fastfetch layout all rely on a Nerd Font.
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

[[ $EUID -ne 0 ]] || die "Run this step as your normal user, not root (it installs into your home directory)."
banner "JetBrainsMono Nerd Font"

for cmd in curl unzip fc-cache fc-list; do
  command -v "$cmd" >/dev/null 2>&1 ||
    die "Missing '${cmd}'. Install curl, unzip and fontconfig first (05-apps.sh does this)."
done

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
FONT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/JetBrainsMonoNerdFont"

if [[ $(fc-list : family 2>/dev/null) == *"JetBrainsMono Nerd Font"* ]]; then
  ok "JetBrainsMono Nerd Font is already installed."
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

info "Downloading ${FONT_URL}"
curl -fL --retry 3 -o "${tmp}/font.zip" "$FONT_URL"
unzip -tq "${tmp}/font.zip" >/dev/null || die "Downloaded archive is corrupt."

mkdir -p "$FONT_DIR"
unzip -qo "${tmp}/font.zip" '*.ttf' -d "$FONT_DIR"
fc-cache -f "$FONT_DIR"

ok "Installed to ${FONT_DIR}. Restart your terminal to pick it up."
