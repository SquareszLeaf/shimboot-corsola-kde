#!/bin/bash
# Build shimboot_gpu.ko inside the arm64 Linux VM (run with sudo).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
COMMIT=65b187c79ae4ed0240b6a62e98e523f6dcafb536
RELEASE=5.15.74-12848-g65b187c79ae4
W=/var/tmp/shimboot-gpu
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq build-essential flex bison bc libssl-dev libelf-dev curl >/dev/null

mkdir -p "$W/linux" "$W/mod"
cd "$W"
if [ ! -f linux/Makefile ]; then
  curl -fsSL -o src.tar.gz "https://chromium.googlesource.com/chromiumos/third_party/kernel/+archive/$COMMIT.tar.gz"
  rm -rf linux linux.new; mkdir linux.new
  tar -xzf src.tar.gz -C linux.new
  mv linux.new linux
  rm src.tar.gz
fi
cd linux
make -s ARCH=arm64 defconfig
scripts/config --disable LOCALVERSION_AUTO --set-str LOCALVERSION "" \
  --enable PREEMPT --enable MODULES --enable MODULE_UNLOAD --enable KPROBES --disable MODVERSIONS \
  --disable MODULE_SIG --disable DEBUG_INFO
make -s ARCH=arm64 olddefconfig
printf '%s' "$RELEASE" > .scmversion.full
make -s ARCH=arm64 -j"$(nproc)" modules_prepare KERNELRELEASE="$RELEASE"
echo "#define UTS_RELEASE \"$RELEASE\"" > include/generated/utsrelease.h
for NAME in ${MODULES:-shimboot_gpu shimboot_gpuclk shimboot_audio shimboot_sleep}; do
rm -rf "$W/mod"; mkdir -p "$W/mod"
cp "$HERE/$NAME.c" "$W/mod/"
# -ffixed-x18: the clang-built shim kernel may reserve x18
printf 'obj-m += %s.o\nccflags-y += -fno-stack-protector -ffixed-x18\n' "$NAME" > "$W/mod/Makefile"
make -s ARCH=arm64 M="$W/mod" KERNELRELEASE="$RELEASE" KBUILD_MODPOST_WARN=1 modules
# Our defconfig's struct module differs from the shim kernel's. Emit the header
# with the layout read from a module that loads on the device (uvcvideo.ko):
# size 0x3c0, name at 0x18, init at 0x150, exit at 0x370. The rest stays zero
# (the kernel fills in parameters itself from the __param section).
python3 - "$W/mod/$NAME.mod.c" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
has_exit = "cleanup_module" in s
new = """struct shim_module {
	char pad0[0x18];
	char name[56];
	char pad1[0x150 - 0x18 - 56];
	int (*init)(void);
	char pad2[0x370 - 0x158];
	void (*exit)(void);
	char pad3[0x3c0 - 0x378];
};
__visible struct shim_module shim_this_module asm("__this_module")
__used __section(".gnu.linkonce.this_module") __aligned(64) = {
	.name = KBUILD_MODNAME,
	.init = init_module,
""" + ("	.exit = cleanup_module,\n" if has_exit else "") + """};
"""
s, n = re.subn(r'__visible struct module __this_module.*?\n};\n', lambda m: new, s, flags=re.S)
assert n == 1
open(p, 'w').write(s)
PY
# recompile the header object with kbuild's own command, then relink
bash -c "$(sed -n '1s/^cmd_[^=]*:= //p' "$W/mod/.$NAME.mod.o.cmd" | sed 's/\$(pound)/#/g')"
ld -r -EL --build-id=sha1 -T scripts/module.lds -o "$HERE/$NAME.ko" "$W/mod/$NAME.o" "$W/mod/$NAME.mod.o"
modinfo "$HERE/$NAME.ko" | grep -E "filename|vermagic"
done
