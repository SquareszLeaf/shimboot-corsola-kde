HOW TO USE THIS SHIMBOOT LINUX SYSTEM (Lenovo 300e Yoga Chromebook Gen 4 / corsola)

STARTING IT
1. Put the SD card (or USB stick) into the Chromebook.
2. Turn the Chromebook off. Then hold ESC + the Refresh key (the circular
   arrow key in the top row) and press the Power button. Release all three
   when the screen turns on. This is "recovery mode".
3. Shimboot starts and boots Linux by itself after a 5 second countdown
   (press any key to see the menu).
4. Wait 30-90 seconds. The desktop (KDE Plasma) opens by itself. The first
   boot can feel slow: it expands the system to fill the whole card and builds
   desktop caches. Later boots are faster.
   You may see a black screen for a while before the desktop appears - normal.

LOGGING IN
- It logs in automatically as user "user". Password (if ever asked): user
- That account can use sudo without a password.
- Wi-Fi: click the network icon in the bottom-right corner.

UPDATES AND GAME MODE
- When a new version is out you get a notification. Install it in Shimboot Hub
  -> System -> Updates. Games, apps and files stay. Restart afterwards.
- Game Mode (in Shimboot Hub and the app menu) gives games more speed and memory.
- Tablet mode: fold the screen all the way back. The picture turns with you and
  tapping a text box opens a keyboard. Ready about 2 minutes after startup.
- Android apps: Shimboot Hub -> Install Apps -> Install Android. Get apps from
  F-Droid. Turn Android off in the Hub when you are done; it uses 800 MB of memory.

HELP
- Create an issue for support or DM me personally:
  https://github.com/SquareszLeaf/shimboot-corsola-kde/issues

SHIMBOOT HUB
- On the Desktop there is an app called "Shimboot Hub" (also in the app menu).
- System tab: shows the real hardware/GPU status, SD card size and speed mode,
  battery/charging info and current Wi-Fi MAC address. It also has a button to
  benchmark the card speed and a button to try enabling the Panfrost GPU driver.
- Install Apps tab: install common apps (VLC, LibreOffice, GIMP, Krita, OBS,
  etc.) with one click, open Discover/Flathub, or install a Flatpak app by ID.
- Settings tab: choose how the Wi-Fi MAC address is randomized (stable random
  per network by default, random every connection, or hardware MAC).
- Diagnostics tab: saves a full troubleshooting report to the Desktop.
- Text files like this README.txt now open in Kate (double-click it).

MINECRAFT
- Shimboot Hub -> Install Apps -> "Install Minecraft". Needs Wi-Fi.
- It runs, but slowly. Use low graphics settings and render distance 6.

WHAT IS INSTALLED
- Chromium (the open-source Chrome) is the default browser. Google Chrome can be
  installed from Shimboot Hub.
- Discover (KDE app store) with the Flathub remote.
- Dolphin file manager, Konsole terminal, Kate editor, Spectacle, Okular,
  GIMP, Firefox ESR and other KDE apps.
- First boot grows the root partition to fill the whole SD card, so all free
  space is used for apps, games and downloads.

WHAT WORKS / WHAT DOES NOT
- Works: screen, keyboard, touchscreen + stylus, trackpad, Wi-Fi, Bluetooth,
  webcam, USB sticks, SD card, headphone jack.
- Built-in speakers: off (use headphones, USB or Bluetooth audio).
- Sleep: works. Never pull out the card/USB stick while it is asleep.
- This runs from the SD card / USB stick only. Do not remove it while running.
  The Chromebook's internal eMMC (ChromeOS) is left untouched.
- Only works on this Chromebook family (corsola / MediaTek Kompanio 520/528:
  Lenovo 300e Yoga Gen 4, HP Fortis 11 G9, etc). It will not boot on other
  computers.
- GPU / 3D acceleration: works (Mali-G52, Panfrost driver), switched on
  automatically at every boot. Shimboot Hub shows the status.
- Charging is slow (~15 W): a known Shimboot issue (#215 / #118). Workaround:
  shut down completely, plug the charger in while the Chromebook is OFF, then
  boot Linux with the charger still connected. Charging speed should be normal.
- Sound: the headphone jack works. Built-in speakers are off (untested);
  use headphones, USB or Bluetooth audio.
- Steam: experimental. Shimboot Hub -> Install Apps -> "Install Steam". Several GB.
  Small 2D games can work (launching takes minutes); most big games will not.
- Some SD cards are slow (especially old Class 4/10 cards). Shimboot Hub can
  benchmark the card; a slow card makes everything feel sluggish.

SHUTTING DOWN
- Use the power menu in the bottom-right corner -> Shut Down, then remove the
  card/USB stick if you want.
- To go back to normal ChromeOS: shut down, remove the card/stick, turn on.
  (ChromeOS may ask you to sign in again / may wipe itself. That is normal
  after booting from a shim.)

IF SOMETHING GOES WRONG
- At the Shimboot menu, type "1" + Enter to boot Linux, "s" + Enter for the
  Shimboot shell, or "rescue 1" for a rescue shell on Linux.
- If Wi-Fi behaves oddly after changing MAC settings, click the network icon
  and reconnect to your Wi-Fi.
- To reset the whole card back to a fresh state, ask for the image file and
  write it to the card again.

Based on Shimboot by ading2210 (https://github.com/ading2210/shimboot).
