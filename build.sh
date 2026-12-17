#!/bin/bash
# Build the VTOS live ISO (Debian 12 "bookworm" + live-build).
# Usage: sudo ./build.sh [amd64|i386|all] [path/to/vtos.py]
# Run it on Debian 12/13 (or in a privileged debian:bookworm container). Ubuntu's live-build is a different fork: do not use it.
set -euo pipefail

ARCH="${1:-amd64}"
HERE="$(dirname "$(readlink -f "$0")")"
SRC="${2:-$(ls "$HERE"/vtos_*.py 2>/dev/null | sort -V | tail -n1)}"
OUT="$HERE/out"

if [ "$ARCH" != "all" ]; then
    exec > >(tee "$HERE/build-$ARCH.log") 2>&1
fi
trap 'echo "BUILD FAILED at line $LINENO: $BASH_COMMAND"' ERR

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0 $*"; exit 1; }
[ -f "$SRC" ] || { echo "VTOS file not found: $SRC (put vtos_X_Y.py next to build.sh or pass its path)"; exit 1; }
command -v lb >/dev/null || { apt-get update && apt-get install -y live-build; }

if [ "$ARCH" = "all" ]; then
    "$0" amd64 "$SRC"; "$0" i386 "$SRC"; exit 0
fi

case "$ARCH" in
    amd64) FLAVOUR="amd64"; BOOTLOADERS="syslinux,grub-efi" ;;
    i386)  FLAVOUR="686";   BOOTLOADERS="syslinux" ;;
    *) echo "Unknown architecture: $ARCH (use amd64, i386 or all)"; exit 1 ;;
esac

WORK="$HERE/work-$ARCH"
rm -rf "$WORK"; mkdir -p "$WORK" "$OUT"; cd "$WORK"

lb config \
    --mode debian --distribution bookworm \
    --architectures "$ARCH" --linux-flavours "$FLAVOUR" --linux-packages "linux-image" \
    --archive-areas "main contrib non-free-firmware" \
    --apt-recommends false --security true --updates true \
    --binary-images iso-hybrid --bootloaders "$BOOTLOADERS" \
    --debian-installer none --memtest none --win32-loader false --source false \
    --iso-application "VTOS" --iso-volume "VTOS" --iso-publisher "VTOS" \
    --image-name "vtos" \
    --bootappend-live "boot=live components quiet loglevel=3 nowatchdog systemd.show_status=false consoleblank=0 persistence username=vtos live-config.nocomponents=user-setup hostname=vtos locales=en_US.UTF-8 keyboard-layouts=us,ru keyboard-options=grp:alt_shift_toggle timezone=Etc/UTC"

# Overlay: packages, files, hooks
mkdir -p config/package-lists config/includes.chroot config/includes.chroot_before_packages config/hooks/normal
cp "$HERE/overlay/packages.list.chroot" config/package-lists/vtos.list.chroot
cp -a "$HERE/overlay/includes.chroot/."               config/includes.chroot/
cp -a "$HERE/overlay/includes.chroot_before_packages/." config/includes.chroot_before_packages/
mkdir -p config/hooks/normal config/includes.chroot/opt/vtos
# Video/audio (ffmpeg + ffplay): heavy, so on by default only for amd64. Override: VTOS_MEDIA=1 or VTOS_MEDIA=0
MEDIA="${VTOS_MEDIA:-}"
if [ -z "$MEDIA" ]; then if [ "$ARCH" = amd64 ]; then MEDIA=1; else MEDIA=0; fi; fi
if [ "$MEDIA" = 1 ]; then echo "ffmpeg" > config/package-lists/vtos-media.list.chroot; fi
# UEFI boot loader files for the installer (64-bit image only)
if [ "$ARCH" = amd64 ]; then echo "grub-efi-amd64-bin" > config/package-lists/vtos-efi.list.chroot; fi
cp "$HERE/overlay/hooks/"*.hook.chroot config/hooks/normal/
# The VTOS program itself (copied, the original file is not touched)
install -m 755 "$SRC" config/includes.chroot/opt/vtos/vtos.py

lb build

ISO="$(ls -1 ./*.iso 2>/dev/null | head -n1 || true)"
[ -n "$ISO" ] || { echo "Build finished but no ISO was produced, see $HERE/build-$ARCH.log"; ls -la; exit 1; }
VER="$(sed -n 's/^VERSION = "\(.*\)"/\1/p' "$SRC" | head -n1)"
mv "$ISO" "$OUT/vtos-${VER:-x}-$ARCH.iso"
( cd "$OUT" && sha256sum "vtos-${VER:-x}-$ARCH.iso" >> SHA256SUMS )
echo "Done: $OUT/vtos-${VER:-x}-$ARCH.iso"
