# Shimboot KDE for corsola Chromebooks

A ready-to-use Linux desktop (Debian 13, KDE Plasma 6) that boots from an SD card or USB stick on corsola Chromebooks, built on [Shimboot](https://github.com/ading2210/shimboot). The firmware and the internal storage are left alone. Developed and tested on one device, the **Lenovo 300e Yoga Chromebook Gen 4** (MediaTek Kompanio 520, arm64); other corsola models are untested.

**Works, beyond stock Shimboot:** GPU acceleration, headphone jack, sleep, tablet mode, Android apps (Waydroid), Steam (ARM client; small 2D games), Minecraft installer, Google Chrome, Game Mode, updates without reflashing, and Shimboot Hub, an app that controls all of it.

**Does not work:** built-in speakers (left off on purpose, untested), most big games.

**Download:** the ready-made image (`.img.xz`) is on the [releases page](https://github.com/SquareszLeaf/shimboot-corsola-kde/releases); it needs a 16 GB or bigger card or USB stick, and flashing erases it. You can also build it with the steps below. The image logs in by itself as `user` (password `user`) with passwordless sudo, so do not use it for anything sensitive.

**Support:** create an issue for support or DM me personally.

## Contents

| Path | What |
|---|---|
| `build.sh` | Driver (runs as root in the Linux VM). Pinned Shimboot checkout → base build → overlay/chroot customization → final image → xz. |
| `overlay/opt/shimboot-customize.sh` | Runs inside the target rootfs chroot: extra packages, services, sudoers, browser defaults, Flathub remote. |
| `overlay/etc/sddm.conf.d/10-shimboot-autologin.conf` | SDDM autologin → `user`, session `plasma.desktop` (Plasma 6 Wayland). |
| `overlay/etc/sudoers.d/90-user-nopasswd` | Passwordless sudo for `user`. |
| `overlay/etc/systemd/system/shimboot-autogrow.service` + `overlay/usr/local/bin/shimboot_autogrow` | First-boot (idempotent) `growpart` + `resize2fs` so the rootfs fills the stick. |
| `overlay/etc/NetworkManager/conf.d/90-shimboot-mac.conf` | Wi-Fi MAC randomization defaults (`stable` random per network + scan randomization). |
| `overlay/usr/local/bin/shimboot-hub`, `overlay/usr/share/applications/shimboot-hub.desktop`, `overlay/home/user/Desktop/Shimboot Hub.desktop` | **Shimboot Hub** GTK app: system/hardware overview, GPU status + Panfrost rebind helper, SD card/USB speed + benchmark, battery/charging, one-click apt app installer, Discover/Flathub, MAC settings, diagnostics report. |
| `overlay/usr/local/bin/shimboot-diag` | CLI diagnostics report (GPU/EGL/Mesa, SD/USB timing, battery, Wi-Fi, logs) used by Shimboot Hub. |
| `overlay/usr/local/bin/shimboot-gpu-fix` + `overlay/etc/systemd/system/shimboot-gpu-fix.service` | Enables the GPU at boot (on by default via `/etc/shimboot-gpu-fix.enabled`): unbind `mali`, load `shimboot_gpu.ko`, bind `panfrost`. A guard file skips it after a boot that froze mid-way. |
| `gpu-module/` | Source and VM build script for `shimboot_gpu.ko`. The shim kernel's built-in panfrost has every compatible suffixed `-CHROMIUM`; the module relabels the MT8186 GPU node in memory. Built for kernel `5.15.74-12848-g65b187c79ae4` only; its `struct module` header is hand-laid to match that kernel. After changing it, copy the `.ko` to `overlay/usr/local/lib/shimboot/`. |
| `overlay/etc/systemd/system/shimboot-flathub.service` | Ensures the system-wide Flathub remote exists. |
| `overlay/etc/xdg/mimeapps.list`, `overlay/home/user/.config/mimeapps.list` | Chromium is the default browser; `text/plain` opens in Kate (`org.kde.kate.desktop`). |
| `overlay/etc/chromium.d/00-shimboot` | Chromium flags: `--no-first-run --password-store=basic --ozone-platform-hint=auto`. |
| `overlay/home/user/.config/kwalletrc` | KWallet disabled (no wallet-creation prompt). |
| `overlay/home/user/.config/kscreenlockerrc` | No auto screen lock (autologin desktop). |
| `overlay/home/user/Desktop/README.txt` | Friend-facing notes on the desktop. |
| `patches/bootstrap-autoboot.patch` | Bootloader auto-boots the single Linux rootfs after a countdown (no typing needed). |
| `patches/bootstrap-usb-64k.patch`, `overlay/etc/udev/rules.d/60-shimboot-usb-maxreq.rules` | Cap USB disk requests at 64KB. With a `14cd:1212` USB 2.0 card reader, larger reads returned data from 64KB earlier (6/6 bad reads at 120KB, 6/6 good at 64KB and 32KB). |
| `overlay/etc/environment.d/90-shimboot-kwin.conf` | Makes KWin use OpenGL ES. On desktop GL 3.1 the screen went black with `GL_INVALID_*` errors from KWin. |
| `overlay/usr/local/bin/shimboot-minecraft` | Shimboot Hub's **Install Minecraft** button: Prism Launcher flatpak, GL 3.3 override, Temurin 8/17/21/25 (Prism has no automatic Java for linux-arm64), 2 GB memory cap. |
| `overlay/usr/local/bin/shimboot-gpu-clock` + `gpu-module/shimboot_gpuclk.c` | Sets the GPU speed from the chip's own table (default 850 MHz, `/etc/shimboot-gpu-mhz`, menu in the Hub). Steps down to 586 MHz at 85C; resets to 299 MHz if a new speed crashes within 3 minutes. |
| `overlay/usr/local/bin/shimboot-steam` | Hub's **Install Steam** button: Valve's native ARM64 client. Needs `lsof` or no window appears; exit code 42 means restart. Also installs the 1.4 GB PC system files FEX needs and the `~/.steam/sdk*` links games use to reach Steam. |
| `overlay/home/user/.config/kwinrulesrc` | Forces a KDE title bar on Steam's windows; Valve's ARM client has no working drag or resize of its own. |
| `overlay/usr/local/bin/shimboot-timezone` | Sets the time zone from the public IP (ipapi.co, then ipinfo.io) when a network connects. Leaves a hand-picked zone alone; `/etc/shimboot-timezone.disabled` turns it off. |
| `gpu-module/shimboot_sleep.c`, `overlay/etc/udev/rules.d/62-shimboot-sleep.rules`, `overlay/etc/systemd/system/shimboot-sleep-fix.service` | Sleep. Keeps the USB card attached across suspend and disables the EC timeout that woke the machine after about 15 s. USB devices cannot wake it. |
| `overlay/opt/shimboot-install-files.sh` | Installs all system files; shared by the image build and updates. |
| `overlay/usr/local/bin/shimboot-update`, `overlay/etc/systemd/user/`, `make-update.sh` | Updates from this repo's GitHub releases, checked daily with a notification; `make-update.sh` packs one. |
| `overlay/usr/local/bin/shimboot-android` | Installs and runs Waydroid with what this kernel needs: legacy iptables, the right GPU node, `kernel.pid_max` 65535 (32-bit Android locks up above that). |
| `overlay/usr/local/bin/shimboot-tablet-mode`, `overlay/etc/xdg/kwinrc` | Tablet mode from the hinge angle (the EC never reports it in recovery boot); keeps the on-screen keyboard ready. |
| `overlay/usr/local/bin/shimboot-game-mode` | Game Mode: GPU at 1000 MHz, background services paused, Steam minimized; ends at a restart. |
| `gpu-module/shimboot_audio.c`, `overlay/usr/local/bin/shimboot-audio-fix`, `overlay/usr/share/alsa/ucm2/` | Headphone jack. The shim kernel's DSP driver is too old for the DSP files, so the sound card runs without it. Speakers are left off: ChromeOS's bass filter that protects them is missing. |
| `overlay/usr/local/bin/shimboot-desktop-icon` | Hub installs call this to put the new app's icon on the desktop. |
| `overlay/etc/sysctl.d/90-shimboot-performance.conf`, `etc/udev/rules.d/61-shimboot-io.rules`, `etc/xdg/baloofilerc`, `home/user/.config/autostart/` | Tuning for a slow card and 4 GB RAM: prefer zram swap, small early writes, BFQ, no file indexing, no calendar/backup/update-notifier autostart. |
| `setup-vm.sh` | One-time macOS setup: Lima + Debian 13 arm64 VM (6 CPU, 8 GB RAM, 45 GB disk). |
| `FRIEND-NOTES.md` | Short notes to hand to friends. |

## Pinned versions

- Shimboot: `ading2210/shimboot` commit `1937bab812ef982db7e875dc8400267ebbc7052d` (main, 2025-09-06; release v1.3.0 + fixes).
- Target: `corsola`, Debian `trixie`, `task-kde-desktop`, arm64.
- Host: Debian 13 arm64 VM via Lima on Apple Silicon (same arch → no qemu-user).

## Rebuild from scratch (macOS)

```bash
git clone https://github.com/SquareszLeaf/shimboot-corsola-kde
cd shimboot-corsola-kde
./setup-vm.sh                      # one-time: Lima + VM (Debian 13 arm64, 45 GB disk)
limactl shell shimboot -- sudo bash "$PWD/build.sh"
```

First run downloads the corsola recovery image (~2.9 GB zip) + RMA shim (~197 chunks, ~5 GB) from `chromiumdash.appspot.com` / `cdn.cros.download`, debootstraps trixie, installs `task-kde-desktop`, then customizes. Total ~20–25 GB inside the VM, 30–60 min on Apple Silicon; rebuilds with the cached rootfs take ~5 min.

Outputs land in `out/`:

- `shimboot_corsola_kde_trixie_vX.Y.Z.img` — raw disk image
- `shimboot_corsola_kde_trixie_vX.Y.Z.img.xz` — compressed for handing out
- `SHA256SUMS`

Useful env vars: `REBUILD_BASE=1` (force fresh debootstrap), `COMPRESS=0` (skip xz), `SHIMBOOT_DIR=...` (Shimboot checkout location; default `/home/<vm-user>/shimboot`), `OUT_DIR=...`.

### Notes / gotchas baked into `build.sh`

- Debian 13 only ships `pcre2grep`; symlinked as `pcregrep` (same `-o1` CLI).
- `build_complete.sh` does not forward `custom_packages`; we let it build the stock base (downloads + rootfs + firmware patch) and then run our own chroot customization + `build.sh` on that rootfs.
- Shimboot's apt repo (`https://shimboot.ading.dev/debian`, `trusted=yes`, pinned priority 1001) supplies the patched systemd needed under the shim kernel. It currently has no `Release`/arch-all index files; apt prints harmless `Err:` lines for `main/all` and still succeeds. Do not remove that repo.
- The bootloader patch is applied to the pinned Shimboot checkout right before packing the initramfs; `build.sh` resets the checkout (`git checkout -- .`) on each run.

## Flash to USB (macOS)

Plug the USB stick in (**≥ 16 GB**: the image is ~8.4 GB, compressed 2.1 GB — an 8 GB stick is too small), then:

```bash
diskutil list                      # find the stick, e.g. /dev/disk4 — CHECK IT IS THE STICK, NOT THE MAC DISK
diskutil unmountDisk /dev/diskN
xz -dc shimboot_corsola_kde_trixie_vX.Y.Z.img.xz | sudo dd of=/dev/rdiskN bs=4m status=progress
diskutil eject /dev/diskN
```

With balenaEtcher, unpack the `.xz` first and flash the `.img`: flashing the `.xz` directly failed at validation for us, although the file is fine.

`/dev/rdiskN` (raw) is much faster than `/dev/diskN`. **Everything on that disk is erased.**

## Boot on the Chromebook

1. Plug the stick in, power off.
2. Hold **Esc + Refresh + Power** → recovery mode. The firmware runs the Google-signed RMA shim from the stick; Shimboot takes over.
3. Shimboot shows the OS menu and **auto-boots the Linux rootfs after 5 seconds** (our patched `bootstrap.sh`; press any key for the normal menu, e.g. `rescue 3`).
4. SDDM autologins `user` into Plasma 6 Wayland. First boot auto-expands the partition.

ChromeOS updates: one Lenovo 300e Yoga Gen 4 (not enrolled) still starts Shimboot with ChromeOS 158.0.8127.135 installed. Later versions are untested, so an update could still cause problems.

Don't pick the `ChromeOS_ROOT-*` entries in the Shimboot menu. To use ChromeOS, shut down, take the stick out and power on normally.

## Release notes

### v1.1.0 (nightly)
- Choose main or nightly versions in the Hub. Nightlies are GitHub pre-releases (`X.Y.Z-nightly.N`).
- Experimental Vulkan in Android (PanVK, which Mesa does not consider finished on this GPU).
- Android shows its on-screen keyboard only while the screen is folded.
- DirectX games in Steam use the GPU (through OpenGL) instead of the processor. Some still fail: ROUNDS crashes in a match because the driver has no compute shaders for it.
- A notification while a Windows game loads.
- Game Mode turns Android off; compressed swap grew from 1x to 1.75x the RAM.
- "Fix problems" in the Hub (`shimboot-fix`): checks sound, internet, graphics, memory, the card, packages and Steam, repairs what is safe, and explains the last game crash.
- Console Mode (`shimboot-console`): a full-screen gaming menu on labwc instead of KDE, for controllers and keyboards. Moonlight streaming, Steam, emulators and a small system monitor. Used once per start; a restart brings the desktop back.
- Shorter startup: the sound and GPU fixes no longer flush the whole card before the login screen.

### v1.0.3
- Android apps (Waydroid) from the Hub: GPU accelerated, with sound, internet and the F-Droid store. Optional, about 1 GB to download.

### v1.0.2
- Tablet mode: fold the screen and it rotates, the on-screen keyboard opens for touch, and the built-in keyboard and touchpad turn off.

### v1.0.1

- Headphone jack works; Google Chrome in the Hub; sleep works.
- Updates from the Hub, with a daily check and notification; Game Mode.

### v1.0.0

- Version lives in `VERSION`; it names the image and shows in the Hub.
- Steam games tested on the 300e Yoga Gen 4: Geometry Dash plays; People Playground runs well on the GPU (needs the OpenGL 3.3 override in `steam-arm`); Terraria does not work (black screen, never saved a world).
- Mac disk space: the Lima VM keeps deleted images open, so each rebuild hides about 11 GB until the VM stops. Run `limactl stop shimboot` after building (and `limactl start shimboot` before).

## License

GPL-3.0, like Shimboot. The kernel modules in `gpu-module/` are GPL-2.0.
