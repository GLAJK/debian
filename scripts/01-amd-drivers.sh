#!/usr/bin/env bash
# AMD CPU microcode, GPU firmware and Mesa (OpenGL, Vulkan, VA-API).
set -Eeuo pipefail
SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

require_root
require_debian
banner "AMD graphics & firmware"

PACKAGES=(
  amd64-microcode
  firmware-amd-graphics
  mesa-va-drivers
  mesa-vulkan-drivers
  mesa-utils
  vulkan-tools
  vainfo
  libgl1-mesa-dri
  libglx-mesa0
  libegl-mesa0
)

apt_refresh

# The firmware and microcode packages live in 'non-free-firmware'.
if ! pkg_available firmware-amd-graphics || ! pkg_available amd64-microcode; then
  warn "AMD firmware packages are not available - 'non-free-firmware' is probably not enabled."
  if confirm "Enable the 'non-free-firmware' component in Debian's apt sources?" Y; then
    enable_non_free_firmware
    apt_refresh
  fi
  pkg_available firmware-amd-graphics ||
    die "firmware-amd-graphics is still unavailable. Enable 'non-free-firmware' manually and re-run."
fi

if confirm "Enable 32-bit (i386) graphics support? (needed for Steam and some Wine setups)" N; then
  info "Enabling i386 architecture"
  dpkg --add-architecture i386
  apt_refresh
  PACKAGES+=(mesa-vulkan-drivers:i386 libgl1-mesa-dri:i386)
fi

if confirm "Install OpenCL support (mesa-opencl-icd)?" N; then
  PACKAGES+=(mesa-opencl-icd)
fi

if confirm "Install the Xorg amdgpu driver? (only needed for X11 sessions, not Wayland)" N; then
  PACKAGES+=(xserver-xorg-video-amdgpu)
fi

install_pkgs "${PACKAGES[@]}"

ok "AMD setup complete. After a reboot, verify with: vulkaninfo --summary and vainfo"
