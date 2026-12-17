# Mixxx for Traktor

A patched build of [Mixxx](https://mixxx.org), the free and open-source DJ software, that makes the two built-in screens of the Native Instruments Traktor Kontrol S4 MK3 work on macOS, with a few CDJ-style touches on top.

Mixxx 2.7 (its current development version) already drives the S4 MK3 screens on Linux. On macOS it crashes as soon as the screen mapping loads. This project fixes that and two related crashes, and adds a few features, with a small set of patches on top of Mixxx. Everything else is regular Mixxx. It is not affiliated with Native Instruments or the Mixxx project.

What you get:

- Both S4 MK3 screens working on macOS (Apple Silicon).
- A zoomed, scrolling waveform that stays on while a track is loaded, like on a CDJ.
- A multicolour waveform: kicks show orange-red, hi-hats blue, vocals and synths green. A 3-band blue, amber and white style is there too.
- Brighter beat lines, and a phase meter that shows how far your beat is from the other deck's.
- Steady 30 fps screens.
- Screens that follow the deck buttons: switch a side to deck C or D and its screen follows, with an orange C or D badge.
- A track list on the screen while you browse with that side's browse knob.
- No crash when you quit from the Dock, or when the controller disconnects mid-set.
- Its own settings folder, so updating the app doesn't keep asking for permission.

## Requirements

- A Mac with Apple Silicon (M1 or newer)
- macOS 13 Ventura or newer
- A Native Instruments Traktor Kontrol S4 MK3

Only the S4 MK3 is covered for now. Other Traktor controllers aren't part of this project yet.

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
4. The screen options are in the settings of the **(Screens)** mapping. They apply to the **Classic** screen theme, which is the default:
   - **Always show the scrolling waveform (Classic theme)**: on by default.
   - **Scrolling waveform style (Classic theme)**: **RGB multicolour (CDJ style)** (the default) or **3-band (blue, amber, white)**.
   - **Show a phase meter against the other deck (Classic theme)**: on by default.

## Tips

- Plug the S4 MK3 straight into your Mac, with its power supply connected. Avoid USB hubs.
- If the controller drops out (a loose cable, for example), Mixxx doesn't reconnect it on its own. Quit Mixxx and start it again. Mixxx itself doesn't support reconnecting controllers yet.
- The **A** and **C** buttons on the left switch that side between deck A and deck C (**B** and **D** do the same on the right). The screen follows, and shows an orange **C** or **D** while that side controls deck C or D. If a side controls the wrong deck, press **A** (or **B**).
- Turn a side's browse knob to see the track list on that side's screen, with BPM and key. It hides after 5 seconds or when you load a track. Press **VIEW** to keep it open (it also maximizes the library in Mixxx).
- macOS may also ask about files on removable volumes. Click **Allow**, or Mixxx can't read music from your USB sticks.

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

- The macOS screen fix was proposed in [mixxxdj/mixxx#17439](https://github.com/mixxxdj/mixxx/pull/17439). It was closed because it relies on OpenGL, which Apple has deprecated. A rework that renders with Metal, through Qt's RHI, is being prepared.
- The screens follow the deck buttons using the draft [mixxxdj/mixxx#16129](https://github.com/mixxxdj/mixxx/pull/16129) (controller shared data), included here as a patch until Mixxx merges it.
- The S4 MK3 screen mapping itself came to Mixxx with [mixxxdj/mixxx#13653](https://github.com/mixxxdj/mixxx/pull/13653).

Bug reports and pull requests for this project are welcome here. The patches are generated from a Mixxx checkout, so change them there and regenerate `patches/` with `scripts/export-patches.sh` ([how](docs/BUILDING.md#changing-the-patches)).

To send a change to Mixxx itself, follow Mixxx's [CONTRIBUTING.md](https://github.com/mixxxdj/mixxx/blob/main/CONTRIBUTING.md). Mixxx asks that pull requests come from a person who has tested the change on a real DJ setup, and it doesn't accept pull requests that AI agents open on their own (see its [AGENTS.md](https://github.com/mixxxdj/mixxx/blob/main/AGENTS.md)).

## Credits

- The [Mixxx](https://mixxx.org) team and contributors, who make Mixxx.
- Antoine Colombier, for the S4 MK3 screen mapping this project builds on ([mixxxdj/mixxx#13653](https://github.com/mixxxdj/mixxx/pull/13653)).

## Disclaimer

Mixxx for Traktor is an independent project. It is not affiliated with, endorsed by or supported by Native Instruments or the Mixxx project. Please report problems with this build here, not to them.

Traktor, Kontrol, Mixxx, CDJ and other product names are trademarks of their respective owners. They're only used here to say what this software works with.

## License

GPL-2.0-or-later, the same as Mixxx. [LICENSE](LICENSE) has the license text, and [NOTICE.md](NOTICE.md) explains what it covers.
