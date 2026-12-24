#!/bin/bash
# Runs INSIDE the Shimboot rootfs chroot (as root) by kit/build.sh, AFTER
# patch_rootfs.sh added firmware/modules and BEFORE build.sh packs the image.
# Idempotent: safe to re-run.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

KIT=/opt/shimboot-custom
USER_NAME=user
HOME_DIR=/home/$USER_NAME

echo "==> [shimboot-custom] extra packages"
apt-get update
apt-get install -y --no-install-recommends \
  chromium \
  flatpak \
  plasma-discover-backend-flatpak \
  pipewire pipewire-pulse wireplumber \
  fonts-noto-color-emoji \
  xdg-utils \
  python3-gi gir1.2-gtk-3.0 python3-psutil mesa-utils \
  systemd-timesyncd iio-sensor-proxy maliit-keyboard \
  labwc gir1.2-gtklayershell-0.1 python3-gi-cairo
apt-get clean

echo "==> [shimboot-custom] system files and services"
bash "$KIT/opt/shimboot-install-files.sh" "$KIT"

echo "==> [shimboot-custom] generic network hostname"
OLD_HOST=$(cat /etc/hostname 2>/dev/null || true)
echo hp-printer-01 > /etc/hostname
if [ -n "$OLD_HOST" ]; then sed -i "s/\b$OLD_HOST\b/hp-printer-01/g" /etc/hosts; fi
grep -q hp-printer-01 /etc/hosts || echo "127.0.1.1 hp-printer-01" >> /etc/hosts

echo "==> [shimboot-custom] GPU on by default"
touch /etc/shimboot-gpu-fix.enabled
systemctl disable smartmontools.service 2>/dev/null || true
# 850 MHz: most of the speed of the 1000 MHz maximum at much less power
echo 850 > /etc/shimboot-gpu-mhz

echo "==> [shimboot-custom] other services"
systemctl enable NetworkManager.service 2>/dev/null || true
systemctl enable bluetooth.service 2>/dev/null || true

echo "==> [shimboot-custom] per-user desktop defaults"
install -d -o "$USER_NAME" -g "$USER_NAME" "$HOME_DIR" "$HOME_DIR/Desktop" "$HOME_DIR/.config"
cp -a "$KIT/home/$USER_NAME/." "$HOME_DIR/"
chown -R "$USER_NAME:$USER_NAME" "$HOME_DIR"
chmod 0755 "$HOME_DIR/Desktop/Shimboot Hub.desktop"
# Optional device groups (DRM/render nodes, audio, input) if they exist.
for g in video render audio bluetooth plugdev input; do
  if getent group "$g" >/dev/null 2>&1; then
    usermod -aG "$g" "$USER_NAME" || true
  fi
done
# Best effort: mark the desktop launcher trusted for Plasma if gio metadata works.
if command -v gio >/dev/null 2>&1; then
  sudo -u "$USER_NAME" gio set "$HOME_DIR/Desktop/Shimboot Hub.desktop" metadata::trusted true 2>/dev/null || true
fi

echo "==> [shimboot-custom] Flathub remote (system-wide)"
if [ -x /usr/bin/flatpak ]; then
  flatpak remote-add --system --if-not-exists flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo || echo "WARN: will retry at boot via shimboot-flathub.service"
fi

echo "==> [shimboot-custom] system files belong to root, not to the build Mac's account"
# Wrong ownership of /etc made systemd-timedated refuse time zone changes.
find / -xdev \( -path /home -o -path /proc -o -path /sys -o -path /dev -o -path /run \) -prune \
  -o -uid 501 -exec chown -h root:root {} +
if [ "$(stat -c %u:%g /etc)" != 0:0 ]; then echo "ERROR: /etc is not owned by root"; exit 1; fi

echo "==> [shimboot-custom] done"
