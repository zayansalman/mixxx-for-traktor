# Mixxx for Traktor

![Mixxx for Traktor: a Mixxx fork with Traktor Kontrol S4 MK3 screens on Mac](docs/images/banner.png)

[![Latest release](https://img.shields.io/github/v/release/zayansalman/mixxx-for-traktor?include_prereleases&label=download)](https://github.com/zayansalman/mixxx-for-traktor/releases)
[![License: GPL v2+](https://img.shields.io/badge/license-GPL--2.0--or--later-blue)](LICENSE)
![macOS on Apple Silicon](https://img.shields.io/badge/macOS-Apple%20Silicon-black)
[![Built on Mixxx](https://img.shields.io/badge/built%20on-Mixxx-orange)](https://mixxx.org)

**A fork of [Mixxx](https://mixxx.org) that makes the screens on the Traktor Kontrol S4 MK3 work on a Mac.**

Mixxx is a great free DJ app, and on a Mac it already runs the S4 MK3's buttons, jog wheels and sound. What it can't do there is use the controller's two screens: the released Mixxx (2.5.6) doesn't support them, and the 2.7 development version crashes as soon as they start. This fork adds them, plus a few things on top. It is not affiliated with the Mixxx project, Native Instruments or AlphaTheta/Pioneer DJ.

**[⬇ Download the latest release](https://github.com/zayansalman/mixxx-for-traktor/releases)** · [Website](https://zayansalman.github.io/mixxx-for-traktor/) · [Build from source](#build-from-source)

## Why use this fork

| | Mixxx | This fork |
| --- | --- | --- |
| S4 MK3 buttons, jog wheels and sound | Yes | Yes |
| S4 MK3 screens on a Mac | No (2.5.6), crashes (2.7 dev) | **Yes** |
| Zoomed, scrolling waveform on the screens | Only while you touch a jog wheel | **Always on**, CDJ-style colours, beat lines and a phase meter |
| Screens follow the deck A/C and B/D buttons | No | **Yes** (beta) |
| Track list on the screens while you browse | No | **Yes** (beta) |
| Crashes when you quit from the Dock or the controller drops out | Can happen | **Fixed** |

Beta means it passes Mixxx's automated tests but hasn't been tried on a real S4 MK3 yet.

**You don't need this fork if** you don't care about the controller screens, or you're on Linux, where upstream Mixxx supports them. Use [Mixxx](https://mixxx.org/download/) there: it gets updates first. Everything else in Mixxx is unchanged here, including rekordbox USB support and Traktor, Serato and iTunes library import.

## rekordbox USB sticks (from Mixxx)

1. In rekordbox, export your playlists to a USB stick or SD card as usual.
2. Plug it into your Mac and start Mixxx for Traktor.
3. In the library sidebar, click **Rekordbox**, then **Check for attached Rekordbox USB / SD devices**.
4. Pick your drive and a playlist, and load tracks as usual. Beatgrids, hot cues and memory cues come with them. Only the first saved loop is used.

macOS may ask to let the app read the drive. Click **Allow**.

## Install

1. Download `Mixxx-for-Traktor-<version>-macOS-arm64.zip` from the [Releases page](https://github.com/zayansalman/mixxx-for-traktor/releases) (the source archive and checksums are there too). Or [build it from source](#build-from-source).
2. Double-click the zip, then drag **Mixxx for Traktor.app** into your **Applications** folder.
3. Open it. The app isn't notarized by Apple, so macOS blocks it the first time:
   - **macOS 13 and 14:** in Applications, right-click (or Control-click) the app, choose **Open**, then click **Open** again.
   - **macOS 15 and newer:** try to open it and click **Done**. Then go to **System Settings > Privacy & Security**, scroll down, click **Open Anyway** and confirm.
   - **Any version:** or run this in Terminal:

     ```sh
     xattr -dr com.apple.quarantine "/Applications/Mixxx for Traktor.app"
     ```

You only need to do this once for each new version.

Mixxx for Traktor keeps its settings and library in `~/Library/Application Support/Mixxx for Traktor`. On its first start it copies your regular Mixxx settings (library, cue points, controller setup) once. After that the two apps are separate. macOS may ask once whether the app can access data from another app, for that copy: click **Allow**.

## First-time setup in Mixxx

1. Plug in the S4 MK3 (see [Tips](#tips)), then start Mixxx for Traktor.
2. Open **Preferences** (in the **Mixxx** menu) and go to **Controllers**.
3. The S4 MK3 shows up twice, both times as **Traktor Kontrol S4 MK3**. One entry is for the buttons and lights, the other for the screens. Enable both:
   - Pick the mapping **Traktor Kontrol S4 MK3** for one of them, and **Traktor Kontrol S4 MK3 (Screens)** for the other.
   - Tick **Enabled** for each, then click **Apply**.
4. Under **Sound Hardware**, set **Main** (and **Headphones**) to the S4 MK3's outputs.
5. The screen options are in the settings of the **(Screens)** mapping. They apply to the **Classic** screen theme, which is the default:
   - **Always show the scrolling waveform (Classic theme)**: on by default.
   - **Scrolling waveform style (Classic theme)**: **RGB multicolour (CDJ style)** (the default) or **3-band (blue, amber, white)**.
   - **Show a phase meter against the other deck (Classic theme)**: on by default.

## Tips

- Plug the S4 MK3 straight into your Mac, with its power supply connected. Avoid USB hubs.
- If the controller drops out (a loose cable, for example), Mixxx doesn't reconnect it on its own. Quit Mixxx and start it again. Mixxx itself doesn't support reconnecting controllers yet.
- The **A** and **C** buttons on the left switch that side between deck A and deck C (**B** and **D** do the same on the right). The screen follows, and shows an orange **C** or **D** while that side controls deck C or D. If a side controls the wrong deck, press **A** (or **B**).
- Turn a side's browse knob to see the track list on that side's screen, with BPM and key. It hides after 5 seconds or when you load a track. Press **VIEW** to keep it open (it also maximizes the library in Mixxx).
- macOS may also ask about files on removable volumes. Click **Allow**, or Mixxx can't read music from your USB sticks.

## FAQ

**Is this a replacement for Traktor Pro?** For playing sets, yes: it is a full DJ app (Mixxx) with decks, mixer, effects, sync, loops and recording. It is a different program, so your Traktor settings and MIDI mappings don't carry over, but Mixxx can open your Traktor library.

**Can I use the Traktor Kontrol S4 MK3 without Traktor Pro?** Yes. This project drives the controls, lights, audio and both screens.

**Does it work with rekordbox files?** It reads rekordbox USB and SD card exports (the kind CDJs use). See [rekordbox USB sticks](#rekordbox-usb-sticks-from-mixxx).

**Which controllers get the screen features?** The S4 MK3 only. Mixxx also ships mappings for other Traktor controllers (S2, S3, S4 MK2, X1, Z1, F1), which this build includes but hasn't been tested with.

**Does it work on Intel Macs, Windows or Linux?** The download is for Apple Silicon Macs. Mixxx itself runs on Windows and Linux, and its S4 MK3 screens already work on Linux.

**Is it free?** Yes. It's GPL-licensed, like Mixxx.

## Build from source

You need an Apple Silicon Mac with the Xcode Command Line Tools (`xcode-select --install`) and about 7 GB of free disk space. Then:

```sh
git clone https://github.com/zayansalman/mixxx-for-traktor.git
cd mixxx-for-traktor
scripts/build-macos.sh
```

The app ends up in `dist/Mixxx for Traktor.app`. [docs/BUILDING.md](docs/BUILDING.md) has the details, including every step done by hand.

## What's changed compared to Mixxx

All changes are patches on top of Mixxx `main` at commit [`64c1cbec91`](https://github.com/mixxxdj/mixxx/commit/64c1cbec91a86bf72fdbaedd5cf750275b29a729) (2.7.0-alpha):

- **Controller screens on macOS:** the screens render with OpenGL on macOS, and the two screens take turns rendering. This fixes the crash when the screen mapping loads, and a second crash with two screens.
- **Quitting from the Dock:** Mixxx runs its normal shutdown instead of crashing.
- **Controller disconnects:** Mixxx waits for the screens to stop rendering before it tears them down, so a USB dropout doesn't crash it.
- **Own settings folder:** builds that don't run in the App Sandbox keep their settings in their own folder, copied once from regular Mixxx, so macOS doesn't ask for permission again after every update.
- **Controller shared data:** the draft API from Mixxx ([mixxxdj/mixxx#16129](https://github.com/mixxxdj/mixxx/pull/16129)) that lets the S4 MK3's buttons and screens share state.
- **Track list for controller screens:** Mixxx publishes the rows around your library selection to controller screens (`Mixxx.LibraryBrowser` in QML).
- **S4 MK3 mapping:** always-on CDJ-style scrolling waveform, tuned multicolour waveform, brighter beat lines, phase meter, steady 30 fps, screens that follow the deck buttons, and the track list.
- **Packaging:** the app is ad-hoc signed without the App Sandbox, so it can read DJ USB sticks.

The reasons, details and the files each patch touches are in [docs/CHANGES.md](docs/CHANGES.md).

## Relation to Mixxx, and contributing

This is a separate, fork-style build of Mixxx under the same license. The goal is to get these changes into Mixxx itself, and to drop each patch from here once Mixxx has an equivalent.

Where things stand upstream:

- The macOS screen fix was first proposed in [mixxxdj/mixxx#17439](https://github.com/mixxxdj/mixxx/pull/17439), closed because it relies on OpenGL, which Apple has deprecated. A rework that renders with Metal, through Qt's RHI, is under review in [mixxxdj/mixxx#17712](https://github.com/mixxxdj/mixxx/pull/17712).
- The screens follow the deck buttons using the draft [mixxxdj/mixxx#16129](https://github.com/mixxxdj/mixxx/pull/16129) (controller shared data), included here as a patch until Mixxx merges it.
- The S4 MK3 screen mapping itself came to Mixxx with [mixxxdj/mixxx#13653](https://github.com/mixxxdj/mixxx/pull/13653).

Bug reports and pull requests for this project are welcome here. The patches are generated from a Mixxx checkout, so change them there and regenerate `patches/` with `scripts/export-patches.sh` ([how](docs/BUILDING.md#changing-the-patches)).

To send a change to Mixxx itself, follow Mixxx's [CONTRIBUTING.md](https://github.com/mixxxdj/mixxx/blob/main/CONTRIBUTING.md). Mixxx asks that pull requests come from a person who has tested the change on a real DJ setup, and it doesn't accept pull requests that AI agents open on their own (see its [AGENTS.md](https://github.com/mixxxdj/mixxx/blob/main/AGENTS.md)).

## Credits

- The [Mixxx](https://mixxx.org) team and contributors, who make Mixxx.
- Antoine Colombier, for the S4 MK3 screen mapping this project builds on ([mixxxdj/mixxx#13653](https://github.com/mixxxdj/mixxx/pull/13653)).

## Disclaimer

Mixxx for Traktor is an independent project. It is not affiliated with, endorsed by or supported by Native Instruments or the Mixxx project. Please report problems with this build here, not to them.

Traktor, Kontrol, rekordbox, CDJ, Serato, Mixxx and other product names are trademarks of their respective owners. They're only used here to say what this software works with.

## License

GPL-2.0-or-later, the same as Mixxx. [LICENSE](LICENSE) has the license text, and [NOTICE.md](NOTICE.md) explains what it covers.
