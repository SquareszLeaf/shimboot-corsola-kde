# Friend notes — Shimboot SD card (KDE Plasma, Debian 13, arm64)

(Copied to the desktop as `README.txt`; open it in Kate.)

## Boot it
1. Put the SD card (or USB stick) into the Chromebook.
2. Hold **Esc + Refresh (↻) + Power**. Release when the screen lights up (recovery mode).
3. Shimboot boots Linux automatically after 5 seconds (press any key for the menu).
4. Wait 30–90 s; screen may be black for a while, then KDE Plasma opens straight to the desktop. First boot is slowest (resizes rootfs + builds caches).

## Login
- Autologin as **`user`**. Password (if ever asked): **`user`**. `sudo` needs no password.
- Wi-Fi: network icon in the system tray.

## Shimboot Hub (new desktop app)
- **System**: hardware, GPU/Panfrost status + “Try enable Panfrost now”, SD card info + speed benchmark, battery/charging, Wi-Fi MAC.
- **Install Apps**: one-click apt installs (VLC, LibreOffice, GIMP, Krita, OBS, …), open Discover, install any Flathub app by ID.
- **Settings**: Wi-Fi MAC randomization (stable per network by default / new random every connect / hardware MAC).
- **Diagnostics**: full report + “Save to Desktop” (`shimboot-diagnostics.txt`).
- `README.txt` and other text files open in Kate now.

## What works / doesn't
| Thing | Status |
|---|---|
| Screen, keyboard, touch, stylus, trackpad | works |
| Wi-Fi, Bluetooth, webcam, USB, SD card | works |
| 3D acceleration | works (Mali-G52 via Panfrost), enabled automatically at boot; Shimboot Hub shows status |
| **Sound** | headphone jack works (from v1.0.1), also USB and Bluetooth audio; built-in speakers are off |
| **Suspend / sleep** | yes (from v1.0.1) — never pull out the card while it sleeps |
| **Charging speed** | slow (~15 W) while booted is a known Shimboot issue. Workaround: power off, plug charger in while OFF, then boot Linux with charger connected. |
| Storage | rootfs auto-grows to fill the whole SD card (~119 GB). Internal eMMC/ChromeOS untouched. |
| Other computers | won't boot — image is specific to corsola-family Chromebooks (Kompanio 520/528) |
| Minecraft | install from Shimboot Hub; runs, but slowly; full game needs an account that owns it |
| Steam | install from Shimboot Hub (several GB, slow); small 2D games can work, launches take minutes; most big games won't |

## Reset / repair
- Shut down from the power menu, then remove the card.
- Normal ChromeOS: remove card and power on (ChromeOS may want you to sign in again / powerwash — normal after Shimboot).
- Broken system: at the Shimboot menu choose rescue (`rescue 1`) for a root shell, or re-flash the `.img.xz` to the card.

## Help
- Create an issue for support or DM me personally.
