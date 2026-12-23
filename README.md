<p align="center">
  <img src="assets/icon.png" width="128" height="128" alt="Mixy icon">
</p>

<h1 align="center">Mixy</h1>

<p align="center">
  A minimal, extremely lightweight volume mixer for the macOS menu bar.
</p>

<p align="center">
  <a href="https://github.com/oobagi/mixy-macos/releases/latest/download/Mixy.zip">Download</a> &middot;
  <a href="#settings">Settings</a> &middot;
  <a href="https://github.com/oobagi/mixy-macos/issues">Issues</a> &middot;
  <a href="LICENSE">License</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.4%2B-blue" alt="macOS 14.4 or later">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/panel-dark.png">
    <img src="assets/panel-light.png" width="364" alt="Mixy’s panel, with a master dial and a volume bar for each app">
  </picture>
</p>

Turn down your music without turning down your call. Mixy gives each app its own slider and remembers where you left it.

It uses Core Audio directly, so there’s no extra driver or helper app to install. It only processes audio when you turn something down or mute it.

## Install

[Download Mixy for Mac](https://github.com/oobagi/mixy-macos/releases/latest/download/Mixy.zip) · macOS 14.4 or later · Apple silicon and Intel

Unzip the download, drag **Mixy.app** into **Applications**, and open it.

The first time you turn an app down, macOS may ask for permission to capture system audio. Mixy uses that access to adjust the volume and never saves the audio.

## Using Mixy

- Drag anywhere on an app’s bar to set its volume. Click its speaker to mute it, and again to bring the volume back.
- Drag the **Master** dial to change everything at once without moving the bars. Double-click it to reset to 100%.
- Option-click the menu bar icon to mute or unmute everything.

## Settings

Click the gear, or right-click the menu bar icon, and choose **Settings**.

- Hide apps you never want in the mixer.
- Choose the starting volume for new apps, and whether Mixy remembers volumes after quitting.
- Sort apps by name or volume, and color each bar to match its app or keep them all one color.
- Show the master volume in the menu bar.
- Pick a light or dark panel and any color.
- Set a keyboard shortcut that opens the panel from anywhere.
- Turn on **Launch at Login**.

macOS hides menu bar icons that don’t fit beside the notch. If Mixy’s icon goes missing, the shortcut still works, and so does opening the app again.

## Updates

Mixy checks GitHub at launch and once a day, which you can turn off. A dot on the menu bar icon means a new version is out. Click **Update** in the panel to download it, verify its signature, and restart.

## Build from source

Install the Xcode Command Line Tools, then run:

```sh
git clone https://github.com/oobagi/mixy-macos.git
cd mixy-macos
./build.sh --install
```

This builds Mixy for your Mac, copies it to `~/Applications`, and opens it. `./test.sh` runs the tests.

## More menu bar apps

[Headroom](https://github.com/oobagi/headroom-macos), which shows what’s slowing your Mac down and [Cappuccino](https://github.com/oobagi/cappuccino-macos), which keeps your Mac awake.
