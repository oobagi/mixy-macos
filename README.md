<p align="center">
  <img src="Chrome/icon.png" width="128" height="128" alt="Mixy icon">
</p>

<h1 align="center">Mixy</h1>

<p align="center">
  Turn down a game, mute a tab, or adjust the whole mix from the macOS menu bar.
</p>

<p align="center">
  <a href="#install">Install</a> &middot;
  <a href="#controls">Controls</a> &middot;
  <a href="#chrome-tabs">Chrome tabs</a> &middot;
  <a href="#privacy">Privacy</a> &middot;
  <a href="https://github.com/oobagi/mixy-macos/issues">Issues</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.4%2B-147d77?logo=apple" alt="macOS 14.4 or later">
  <img src="https://img.shields.io/badge/SwiftUI-native-147d77?logo=swift&logoColor=white" alt="Native SwiftUI">
  <img src="https://img.shields.io/badge/Chrome-optional-147d77?logo=googlechrome&logoColor=white" alt="Optional Chrome extension">
</p>

---

## Install

Build locally on macOS 14.4 or later with Xcode Command Line Tools installed. No package manager or audio driver is required.

```sh
git clone https://github.com/oobagi/mixy-macos.git
cd mixy-macos
./build.sh
mkdir -p ~/Applications
ditto .build/Mixy.app ~/Applications/Mixy.app
open ~/Applications/Mixy.app
```

Click the waveform **M** in the menu bar. Play something and move its slider. Allow system audio access when macOS asks.

Quit Mixy before replacing an existing installation. The build uses ad hoc signing by default. Set `SIGN_IDENTITY` to a local signing identity to keep a consistent signature across builds.

## Controls

| Control | How it works |
| --- | --- |
| App slider | Adjust one app. Mixy remembers the level across launches. |
| Master dial | Drag up or right to raise the mix. Double-click to reset to 100%. |
| Speaker | Mute or restore one app or the entire mix. |
| Power | Quit Mixy and release audio routes. |

The master dial preserves relative levels. An app at 50% with the master at 60% plays at 30% of its original level. At 100% combined gain, Mixy leaves the app on its normal audio path.

## Chrome tabs

The optional extension adds individual tab sliders under Chrome. Use Chrome 116 or later and one profile at a time.

1. Run `./Tools/install-chrome.sh` after installing Mixy in `~/Applications`.
2. Open `chrome://extensions`, turn on **Developer mode**, and click **Load unpacked**.
3. Press **Command + Shift + G** and enter `~/Library/Application Support/Mixy/Chrome`. Select that folder.
4. Allow access to all sites for automatic discovery. Play audio or video in a tab and open Mixy.

Standard players appear automatically. The slider scales the player’s volume, so the website’s own controls may change too. For custom players, press **Control + Shift + Y** to capture the active tab. Press again to stop. Chrome shows an indicator during capture, which can continue across navigation.

After an update, rerun the install script and reload the extension. Protected media, Chrome internal pages, and apps using a separate output device may behave differently.

## Privacy

Mixy uses Core Audio process taps to adjust playback locally. Audio stays on your Mac. Mixy saves volume settings and keeps tab titles in memory only.

The extension requests broad website access so it can find audio and video elements when Chrome reports an audible tab. Only manual capture routes a tab through Web Audio. A local helper exchanges tab IDs, titles and levels with Mixy over a Unix socket.

## Development

SwiftUI draws the panel. Core Audio reports playback changes, and a C callback applies gain. Paused routes are released after three seconds.

Run `./test.sh` with Node.js and the macOS build tools installed. The tests cover audio processing, silent playback detection, master controls and Chrome media elements.
