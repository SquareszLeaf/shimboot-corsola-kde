#!/bin/bash
# One-time setup on the Mac (Apple Silicon) of the Lima VM used to build the
# Shimboot image. Shimboot needs root + loop devices + chroot, so macOS can't
# build it directly; the VM is Debian 13 arm64 (same arch as the Chromebook,
# so no qemu-user emulation is needed).
set -euo pipefail

KIT_DIR="$(cd "$(dirname "$0")" && pwd)"
VM="${VM:-shimboot}"

command -v limactl >/dev/null || brew install lima

if ! limactl list --quiet 2>/dev/null | grep -qx "$VM"; then
  limactl start --name="$VM" --cpus=6 --memory=8 --disk=45 --tty=false template://debian
fi

# Make the kit directory writable inside the VM so build artifacts land on the Mac.
YAML="$HOME/.lima/$VM/lima.yaml"
if ! grep -q "$KIT_DIR" "$YAML"; then
  limactl stop "$VM"
  python3 - "$YAML" "$KIT_DIR" <<'EOF'
import sys
yaml, kit = sys.argv[1], sys.argv[2]
s = open(yaml).read()
needle = 'mounts:\n- location: "~"\n'
assert needle in s, "unexpected lima.yaml layout"
s = s.replace(needle, needle + f'- location: "{kit}"\n  writable: true\n', 1)
open(yaml, "w").write(s)
EOF
  limactl start "$VM"
fi

echo "VM '$VM' ready. Build with:"
echo "  limactl shell $VM -- sudo bash $KIT_DIR/build.sh"
