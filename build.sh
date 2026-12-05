#!/bin/bash
# Build the VTOS live ISO (Debian 12 "bookworm" + live-build).
# Usage: sudo ./build.sh [amd64|i386|all] [path/to/vtos.py]
# Run it on Debian 12/13 (or in a privileged debian:bookworm container). Ubuntu's live-build is a different fork: do not use it.
set -euo pipefail

ARCH="${1:-amd64}"
SRC="${2:-$(dirname "$(readlink -f "$0")")/vtos_2_1.py}"
HERE="$(dirname "$(readlink -f "$0")")"
OUT="$HERE/out"

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0 $*"; exit 1; }
[ -f "$SRC" ] || { echo "VTOS file not found: $SRC (put vtos_2_1.py next to build.sh or pass its path)"; exit 1; }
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
    --bootappend-live "boot=live components quiet loglevel=3 systemd.show_status=false consoleblank=0 persistence username=vtos hostname=vtos locales=en_US.UTF-8 keyboard-layouts=us,ru keyboard-options=grp:alt_shift_toggle timezone=Etc/UTC"

# Overlay: packages, files, hooks
cp "$HERE/overlay/packages.list.chroot" config/package-lists/vtos.list.chroot
cp -a "$HERE/overlay/includes.chroot/."               config/includes.chroot/
cp -a "$HERE/overlay/includes.chroot_before_packages/." config/includes.chroot_before_packages/
mkdir -p config/hooks/normal config/includes.chroot/opt/vtos
cp "$HERE/overlay/hooks/"*.hook.chroot config/hooks/normal/
# The VTOS program itself (copied, the original file is not touched)
install -m 755 "$SRC" config/includes.chroot/opt/vtos/vtos.py

lb build 2>&1 | tee "$HERE/build-$ARCH.log"

ISO="$(ls -1 ./*.iso 2>/dev/null | head -n1)"
[ -n "$ISO" ] || { echo "Build failed, see $HERE/build-$ARCH.log"; exit 1; }
VER="$(sed -n 's/^VERSION = "\(.*\)"/\1/p' "$SRC" | head -n1)"
mv "$ISO" "$OUT/vtos-${VER:-x}-$ARCH.iso"
( cd "$OUT" && sha256sum "vtos-${VER:-x}-$ARCH.iso" >> SHA256SUMS )
echo "Done: $OUT/vtos-${VER:-x}-$ARCH.iso"
