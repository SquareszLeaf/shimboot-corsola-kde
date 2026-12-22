#!/bin/bash
# Shimboot-custom build driver for the Lenovo 300e Yoga Chromebook Gen 4
# (board steelix, family corsola, MediaTek Kompanio 520/528, arm64).
#
# Builds: Debian 13 (trixie) + KDE Plasma (Wayland) + Chromium + Flatpak/Discover
#         + SDDM autologin (user/user) + passwordless sudo + first-boot auto-grow.
#
# Run as root on an arm64 Linux machine (normally the Lima VM):
#   limactl shell shimboot -- sudo bash "$PWD/build.sh"
#
# Env knobs:
#   SHIMBOOT_DIR=~/shimboot   where the pinned Shimboot checkout lives (auto-cloned)
#   REBUILD_BASE=1            force a fresh debootstrap rootfs (deletes old rootfs)
#   COMPRESS=0                skip the final xz compression
#   OUT_DIR=<kit>/out         where the final image goes
set -euo pipefail

KIT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
SHIMBOOT_REPO="https://github.com/ading2210/shimboot.git"
SHIMBOOT_PIN="1937bab812ef982db7e875dc8400267ebbc7052d"   # main @ 2025-09-06 (v1.3.0+)
BOARD="corsola"
DESKTOP="${DESKTOP:-kde}"
RELEASE="${RELEASE:-trixie}"
ROOTFS_NAME="debian"           # partition label shown in the Shimboot menu

INVOKER_HOME="$(getent passwd "${SUDO_USER:-$(id -un)}" | cut -d: -f6)"
SHIMBOOT_DIR="${SHIMBOOT_DIR:-$INVOKER_HOME/shimboot}"
ROOTFS="$SHIMBOOT_DIR/data/rootfs_$BOARD"
OUT_DIR="${OUT_DIR:-$KIT_DIR/out}"
VERSION="$(cat "$KIT_DIR/VERSION")"
OUT_IMG="$OUT_DIR/shimboot_${BOARD}_${DESKTOP}_${RELEASE}_v${VERSION}.img"

log() { printf '\n\033[1;32m==> [shimboot-custom] %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "run as root (sudo)"
[ "$(uname -m)" = "aarch64" ] || die "must run on arm64 Linux (host=target arch, no qemu-user needed)"

# ---------------------------------------------------------------------------
log "checking build dependencies"
# Debian 13 renamed pcregrep -> pcre2grep; the CLI option -o1 is compatible.
if ! command -v pcregrep >/dev/null 2>&1 && command -v pcre2grep >/dev/null 2>&1; then
  ln -sf "$(command -v pcre2grep)" /usr/local/bin/pcregrep
fi
missing=""
for c in wget python3 unzip zip git debootstrap cpio binwalk pcregrep cgpt \
         mkfs.ext4 mkfs.ext2 fdisk depmod findmnt lz4 pv cryptsetup \
         growpart resize2fs losetup chroot file fallocate; do
  command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
done
if [ -n "$missing" ]; then
  log "installing missing packages: $missing"
  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  apt-get install -y wget python3 unzip zip git debootstrap cpio binwalk cgpt \
    kmod pv lz4 cryptsetup util-linux e2fsprogs cloud-guest-utils rsync file xz-utils pcre2-utils
  command -v pcregrep >/dev/null 2>&1 || ln -sf "$(command -v pcre2grep)" /usr/local/bin/pcregrep
fi

# ---------------------------------------------------------------------------
log "preparing pinned Shimboot checkout in $SHIMBOOT_DIR"
if [ ! -d "$SHIMBOOT_DIR/.git" ]; then
  mkdir -p "$(dirname "$SHIMBOOT_DIR")"
  git clone "$SHIMBOOT_REPO" "$SHIMBOOT_DIR"
fi
git -C "$SHIMBOOT_DIR" checkout -q "$SHIMBOOT_PIN"
git -C "$SHIMBOOT_DIR" checkout -q -- .   # undo our bootloader patch from any previous run
mkdir -p "$OUT_DIR"

# ---------------------------------------------------------------------------
# 1. Base build: downloads corsola recovery image + RMA shim, debootstrap
#    Debian (trixie) with task-kde-desktop, patches in shim kernel modules +
#    firmware, and writes a stock image (kept as data/shimboot_corsola_base.img).
if [ "${REBUILD_BASE:-0}" = 1 ]; then
  log "REBUILD_BASE=1: removing old rootfs"
  rm -rf "$ROOTFS"
fi
if [ ! -f "$ROOTFS/etc/debian_version" ]; then
  log "base build (downloads + debootstrap + task-$DESKTOP-desktop). This takes a while."
  ( cd "$SHIMBOOT_DIR" && ./build_complete.sh "$BOARD" \
      desktop="$DESKTOP" release="$RELEASE" quiet )
  mv -f "$SHIMBOOT_DIR/data/shimboot_$BOARD.bin" "$SHIMBOOT_DIR/data/shimboot_${BOARD}_base.img"
else
  log "base rootfs already exists at $ROOTFS (use REBUILD_BASE=1 to recreate)"
fi

# ---------------------------------------------------------------------------
# 2. Overlay: kit files + chroot customization (packages, autologin, autogrow,
#    browser default, passwordless sudo, Flathub remote).
log "applying overlay and running customize script in chroot"
mkdir -p "$ROOTFS/opt/shimboot-custom"
cp -a "$KIT_DIR/overlay/." "$ROOTFS/opt/shimboot-custom/"
install -m 0755 "$KIT_DIR/overlay/opt/shimboot-customize.sh" "$ROOTFS/opt/shimboot-customize.sh"

mounts=(proc sys dev run)
cleanup_chroot() {
  for ((i=${#mounts[@]}-1; i>=0; i--)); do
    umount -l "$ROOTFS/${mounts[$i]}" 2>/dev/null || true
  done
}
trap cleanup_chroot EXIT
for m in "${mounts[@]}"; do
  mount --make-rslave --rbind "/$m" "$ROOTFS/$m"
done
cp -L /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
chroot "$ROOTFS" /usr/bin/env DEBIAN_FRONTEND=noninteractive /bin/bash /opt/shimboot-customize.sh
echo "$VERSION" > "$ROOTFS/etc/shimboot-custom-version"
cleanup_chroot
trap - EXIT

# Nothing from this build machine may end up in a shared image. The IDs are
# made fresh on each Chromebook's first boot: an empty machine-id means that.
log "removing logs, package lists and machine IDs"
for m in "${mounts[@]}"; do
  mountpoint -q "$ROOTFS/$m" && die "$ROOTFS/$m is still mounted"
done
find "$ROOTFS/var/log" -type f -delete
rm -rf "$ROOTFS"/var/lib/apt/lists/* "$ROOTFS"/var/cache/apt/*.bin "$ROOTFS"/tmp/* "$ROOTFS"/var/tmp/*
rm -f "$ROOTFS"/var/lib/systemd/random-seed "$ROOTFS"/etc/ssh/ssh_host_* "$ROOTFS"/root/.bash_history
: > "$ROOTFS/etc/machine-id"
ln -sf /etc/machine-id "$ROOTFS/var/lib/dbus/machine-id"

# ---------------------------------------------------------------------------
# 3. Bootloader: auto-boot the single Linux rootfs (zero-key "plug in and it
#    boots" for friends). Patched copy lives in patches/, applied to the
#    pinned checkout right before the initramfs is packed.
for p in "$KIT_DIR"/patches/bootstrap-autoboot.patch "$KIT_DIR"/patches/bootstrap-usb-64k.patch; do
  log "applying bootloader patch $(basename "$p")"
  ( cd "$SHIMBOOT_DIR" && patch -p1 --forward --batch < "$p" ) || { echo "ERROR: $p did not apply" >&2; exit 1; }
done

# ---------------------------------------------------------------------------
# 4. Final image from the customized rootfs.
# lz4 1.10 exits on the junk after the kernel before it has written everything,
# so its output file is randomly cut short. Written to stdout it is complete.
sed -i 's#lz4 -d $lz4_file $kernel_img -q || true#lz4 -d -c -q -T1 $lz4_file > $kernel_img || true#' "$SHIMBOOT_DIR/shim_utils.sh"
grep -q 'lz4 -d -c -q -T1' "$SHIMBOOT_DIR/shim_utils.sh" || die "lz4 fix did not apply"
# udev re-reads the partition table while the image is being formatted, and the
# /dev/loopNpM files vanish for a moment. Wait for them before each mkfs.
if ! grep -q wait_part "$SHIMBOOT_DIR/image_utils.sh"; then
  sed -i -E 's#^( *)(mkfs\.ext[24] "(\$\{image_loop\}p[134])")#\1wait_part "\3"; \2#' "$SHIMBOOT_DIR/image_utils.sh"
  cat >> "$SHIMBOOT_DIR/image_utils.sh" <<'WAIT'

wait_part() {
  udevadm settle --timeout=10 || true
  for _ in $(seq 50); do [ -b "$1" ] && return 0; sleep 0.2; done
  echo "partition $1 did not appear" >&2; return 1
}
WAIT
fi
[ "$(grep -c 'wait_part "' "$SHIMBOOT_DIR/image_utils.sh")" = 3 ] || die "partition wait fix did not apply"
log "building final disk image: $OUT_IMG"
rm -f "$OUT_IMG"
( cd "$SHIMBOOT_DIR" && ./build.sh "$OUT_IMG" "data/shim_$BOARD.bin" "$ROOTFS" \
    quiet arch=arm64 name="$ROOTFS_NAME" )
sync
ls -lh "$OUT_IMG"

if [ "${COMPRESS:-1}" = 1 ]; then
  log "compressing with xz (takes a while; -6 stays under GitHub's 2 GB file limit)"
  xz -T0 -6 -f -k "$OUT_IMG"
  ( cd "$OUT_DIR" && sha256sum "$(basename "$OUT_IMG")" "$(basename "$OUT_IMG").xz" > SHA256SUMS )
  ls -lh "$OUT_IMG.xz"
fi

log "done. artifacts in $OUT_DIR"
