<p align="center">
  <img src="assets/icon.png" width="128" height="128" alt="Mixy icon">
</p>

<h1 align="center">Mixy</h1>

<p align="center">
  A minimal, extremely lightweight volume mixer for the macOS menu bar.
</p>

<p align="center">
  <a href="https://github.com/oobagi/mixy-macos/releases/latest/download/Mixy.zip">Download</a> &middot;
  <a href="#using-mixy">Controls</a> &middot;
  <a href="https://github.com/oobagi/mixy-macos/issues">Issues</a> &middot;
  <a href="LICENSE">License</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.4%2B-blue" alt="macOS 14.4 or later">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT">
</p>

---

Turn down your music without turning down your call. Mixy gives each app its own slider and remembers where you left it.

**[Mixy 1.3.1](https://github.com/oobagi/mixy-macos/releases/tag/v1.3.1) is a 1.2 MB download.** Mixy uses Core Audio directly, so there’s no extra driver or helper app to install. It only processes audio when you turn something down or mute it.

## Install

[Download Mixy for Mac](https://github.com/oobagi/mixy-macos/releases/latest/download/Mixy.zip) · macOS 14.4 or later · Apple silicon and Intel

Unzip the download, drag **Mixy.app** into **Applications**, and open it. If you're updating, quit Mixy first.

Play something, then click the **M** in the menu bar. Drag the slider next to the app you want to turn down. The first time you do this, macOS may ask for permission to capture system audio. Mixy uses that access to adjust the volume and never saves the audio.

## Using Mixy

- Click a speaker to mute. Click again to bring back the previous volume.
- Drag the **Master** dial to change the overall volume without moving the app sliders. Double-click it to reset to 100%.
- Click the gear or right-click the menu bar icon to see the version, check for updates, turn on **Launch at Login**, or quit. Mixy remembers your app volumes.

## Updates

Mixy checks GitHub at launch and every 24 hours. A dot on the menu bar icon means a new version is available. Click **Update available** to download it, verify the signature, and restart Mixy. If the app can’t update in place, the menu links to the download.

## Build from source

Install the Xcode Command Line Tools, then run the following commands.

```sh
git clone https://github.com/oobagi/mixy-macos.git
cd mixy-macos
./build.sh
mkdir -p ~/Applications
ditto .build/Mixy.app ~/Applications/Mixy.app
open ~/Applications/Mixy.app
```

Run `./test.sh`. By default, the build targets your Mac and uses ad hoc signing. Set `ARCHS="arm64 x86_64"` for a universal build and `SIGN_IDENTITY` for Developer ID signing.
