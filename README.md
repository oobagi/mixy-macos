<p align="center">
  <img src="Chrome/icon.png" width="128" height="128" alt="Mixy icon">
</p>

<h1 align="center">Mixy</h1>

<p align="center">
  A macOS menu bar mixer with a volume slider for each app and Chrome tab.
</p>

<p align="center">
  <a href="https://github.com/oobagi/mixy-macos/releases/latest/download/Mixy.zip">Download</a> &middot;
  <a href="#chrome-tabs">Chrome tabs</a> &middot;
  <a href="https://github.com/oobagi/mixy-macos/issues">Issues</a> &middot;
  <a href="LICENSE">License</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.4%2B-blue" alt="macOS 14.4 or later">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT">
</p>

---

## Install

[Download Mixy for Mac](https://github.com/oobagi/mixy-macos/releases/latest/download/Mixy.zip) · macOS 14.4 or later · Apple silicon and Intel

Unzip the download, drag **Mixy.app** into **Applications**, and open it. If you're updating, quit Mixy first.

Play something, then click the **M** in the menu bar. Drag the slider next to the app you want to turn down. The first time you do this, macOS may ask for permission to capture system audio. Mixy uses that access to adjust the volume and never saves the audio.

## Using Mixy

- Click a speaker to mute. Click again to bring back the previous volume.
- Drag the **Master** dial to change the overall volume without moving the app sliders. Double-click it to reset to 100%.
- Click the power button to quit. Mixy remembers your app volumes for next time.

## Chrome tabs

If you have two videos playing in Chrome, the Chrome slider turns down both. The optional extension gives each tab its own slider.

1. [Download the Chrome extension](https://github.com/oobagi/mixy-macos/releases/latest/download/Mixy-Chrome.zip) and unzip it in Downloads. In Terminal, run `bash ~/Downloads/Mixy-Chrome/Tools/install-chrome.sh`.
2. Open `chrome://extensions` in Chrome 116 or later. Turn on **Developer mode** and click **Load unpacked**.
3. Press **⌘⇧G**, enter `~/Library/Application Support/Mixy/Chrome`, and select that folder.

Allow access to all sites so Mixy can find players in tabs that Chrome reports as audible. Those tabs appear under Chrome in the menu bar. Moving a tab slider can also move the volume control on the site.

**Missing a tab?** Some sites use a custom player. Press **Control + Shift + Y** in that tab to capture its audio directly. Capture stays on if you navigate to another page in the same tab. Press the shortcut again to stop.

Audio stays on your Mac. The extension sends tab titles, IDs and volume levels to Mixy locally. Mixy keeps titles in memory only.

Use the extension in one Chrome profile at a time. To update it, rerun the install script and click **Reload** on Mixy's card in `chrome://extensions`.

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

Run `./test.sh` with Node.js installed. By default, the build targets your Mac and uses ad hoc signing. Set `ARCHS="arm64 x86_64"` for a universal build and `SIGN_IDENTITY` for Developer ID signing.
