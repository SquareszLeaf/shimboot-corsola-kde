#!/bin/bash
# Install the kit's system files. Used by the image build (from
# shimboot-customize.sh, in a chroot) and by shimboot-update on a running
# Chromebook, so both always get the same files. Never touches /home settings.
#   shimboot-install-files.sh <overlay dir> [--update]
set -euo pipefail
KIT=${1:?overlay directory missing}
UPDATE=${2:-}
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }
[ -f "$KIT/usr/local/bin/shimboot-hub" ] || { echo "ERROR: $KIT is not the kit"; exit 1; }

cd "$KIT"
find etc usr -type f ! -name .DS_Store -print0 | while IFS= read -r -d '' f; do
  mode=0644
  case "$f" in
    usr/local/bin/*|etc/NetworkManager/dispatcher.d/*) mode=0755 ;;
    etc/sudoers.d/*)
      mode=0440
      visudo -cqf "$f" || { echo "ERROR: $f is invalid"; exit 1; } ;;
    etc/NetworkManager/conf.d/90-shimboot-mac.conf)
      # Shimboot Hub changes this one; keep the user's choice
      if [ "$UPDATE" = --update ] && [ -e "/$f" ]; then continue; fi ;;
  esac
  install -D -m "$mode" -o root -g root "$f" "/$f"
done
cd /

# Compressed swap in memory: room for 1.75x the RAM. Idle data shrinks to about
# a third, and games filled the default size. Takes effect at the next start.
if [ -f /etc/default/zramswap ]; then
  sed -i -E '/^(ALGO|PERCENT)=/d' /etc/default/zramswap
  printf 'ALGO=lzo\nPERCENT=175\n' >> /etc/default/zramswap
fi

for unit in systemd-timesyncd sddm shimboot-autogrow shimboot-flathub shimboot-gpu-fix \
            shimboot-gpu-clock shimboot-audio-fix shimboot-sleep-fix shimboot-tablet-mode; do
  systemctl enable "$unit.service" 2>&1 | grep -v "^Synchronizing\|^Executing" || true
done
systemctl --global enable shimboot-update-check.timer 2>&1 || true

if [ "$UPDATE" = --update ]; then
  systemctl daemon-reload
  udevadm control --reload
  # new in 1.0.2: screen rotation and the on-screen keyboard
  if ! dpkg -s iio-sensor-proxy maliit-keyboard >/dev/null 2>&1; then
    apt-get update -qq || true
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
      iio-sensor-proxy maliit-keyboard || echo "Could not install the tablet mode packages (iio-sensor-proxy, maliit-keyboard)"
  fi
  systemctl restart shimboot-tablet-mode.service || true
  # the Steam start script lives in the home folder; bring it up to date
  if [ -f /home/user/.local/bin/steam-arm ]; then
    runuser -u user -- env HOME=/home/user /usr/local/bin/shimboot-steam --launcher || true
  fi
  sysctl -q -p /etc/sysctl.d/90-shimboot-performance.conf || true
  # pick up a new version of the speed service (it keeps the chosen speed)
  systemctl restart shimboot-gpu-clock.service || true
  if [ -f "$KIT/home/user/Desktop/README.txt" ] && [ -f /home/user/Desktop/README.txt ]; then
    install -m 0644 -o user -g user "$KIT/home/user/Desktop/README.txt" /home/user/Desktop/README.txt
  fi
fi
