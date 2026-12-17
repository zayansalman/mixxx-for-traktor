# Changes compared to Mixxx

Mixxx for Traktor is Mixxx `main` at commit [`64c1cbec91a86bf72fdbaedd5cf750275b29a729`](https://github.com/mixxxdj/mixxx/commit/64c1cbec91a86bf72fdbaedd5cf750275b29a729) (2.7.0-alpha), with the patches below applied in order, packaged by [`scripts/build-macos.sh`](../scripts/build-macos.sh).

| Patch | What it does | Files |
| --- | --- | --- |
| [0001-macos-controller-screens](../patches/0001-macos-controller-screens.patch) | Controller screens work on macOS | `src/coreservices.cpp`, `src/controllers/rendering/controllerrenderingengine.cpp` |
| [0002-dock-quit-shutdown](../patches/0002-dock-quit-shutdown.patch) | No crash when quitting from the Dock | `src/main.cpp` |
| [0003-screen-teardown-race](../patches/0003-screen-teardown-race.patch) | No crash when the controller disconnects | `src/controllers/scripting/legacy/controllerscriptenginelegacy.cpp` |
| [0004-own-settings-folder](../patches/0004-own-settings-folder.patch) | Own settings folder for builds without the App Sandbox | `src/main.cpp`, `src/coreservices.cpp`, `src/util/sandbox.*` |
| [0005-controller-shared-data](../patches/0005-controller-shared-data.patch) | Controller shared data API (upstream draft #16129) | `src/controllers/`, `res/controllers/engine-api.d.ts`, `CMakeLists.txt`, tests |
| [0006-library-browser-for-screens](../patches/0006-library-browser-for-screens.patch) | Library rows for controller screens (`Mixxx.LibraryBrowser`) | `src/library/librarybrowsestate.*`, `src/library/librarycontrol.*`, `src/qml/qmllibrarybrowserproxy.*`, `CMakeLists.txt` |
| [0007-s4mk3-mapping](../patches/0007-s4mk3-mapping.patch) | Traktor Kontrol S4 MK3 mapping: CDJ-style screens, deck following, track list | `res/controllers/Traktor Kontrol S4 MK3.*.xml`, `Traktor-Kontrol-S4-MK3.js`, `TraktorKontrolS4MK3Screens*` |

## 0001: Controller screens on macOS

**Problem 1: crash as soon as the screen mapping loads.** Mixxx renders controller screens off-screen, into an OpenGL texture. On macOS, Qt Quick uses its Metal backend, because Mixxx asks for OpenGL everywhere except macOS and Windows. So the first frame crashes in `QRhiMetal::beginPass()`.

**Fix:** `src/coreservices.cpp` asks for Qt Quick's OpenGL backend on macOS too (still not on Windows).

**Problem 2: crash with two screens.** With OpenGL, one screen works. The S4 MK3 has two, and each renders on its own thread. Their first frames crash inside Qt's OpenGL backend (`QGles2TextureRenderTarget::create()`).

**Fix:** `src/controllers/rendering/controllerrenderingengine.cpp` adds one process-wide lock that serializes the OpenGL and Qt Quick work of all screen render threads, in `setup()`, `renderFrame()` and `finish()`. A render thread lets go of the lock while it waits for the main thread (to create its off-screen surface) or for the controller script thread, so it can't deadlock with them.

**Side effect:** Qt Quick now uses OpenGL for everything on macOS, not only for the controller screens. Apple has deprecated OpenGL, though it still works.

**Upstream:** first proposed in [mixxxdj/mixxx#17439](https://github.com/mixxxdj/mixxx/pull/17439), closed because OpenGL is deprecated on macOS. A rework that renders the screens with Metal, through Qt's RHI, is under review in [mixxxdj/mixxx#17712](https://github.com/mixxxdj/mixxx/pull/17712). Once it lands, this patch can be dropped.

## 0002: Quitting from the Dock

**Problem:** quitting from the Dock, with AppleScript or by logging out sends Mixxx a "quit" Apple Event. Mixxx closes its window, and the handler for "last window closed" called `QCoreApplication::quit()`. On macOS, `quit()` goes through Qt's Cocoa integration (`[NSApp terminate:]`). Nested inside the first terminate, that makes AppKit end the process right away: Mixxx's shutdown is skipped, and it crashes while the controller screens are still rendering.

**Fix:** `src/main.cpp` ends the event loop with `QCoreApplication::exit(0)` instead, so Mixxx runs its normal shutdown.

## 0003: Controller disconnects

**Problem:** when the controller disconnects (a USB dropout mid-set, for example), its screen render threads stop themselves and start tearing down their Qt Quick scenes. The script engine's shutdown destroyed the QML scenes first, and didn't wait for render threads that had already stopped themselves. Both threads then freed the same `ShaderEffectSource` texture, and Mixxx crashed in `QQuickShaderEffectSourceCleanup::run()`.

**Fix:** `ControllerScriptEngineLegacy::shutdown()` in `src/controllers/scripting/legacy/controllerscriptenginelegacy.cpp` waits for every screen render thread that is still running, including ones that stopped themselves, and only then destroys the QML scenes.

## 0004: Own settings folder

**Problem:** on macOS, Mixxx keeps its settings in the folder of the official, sandboxed Mixxx app (`~/Library/Containers/org.mixxx.mixxx/...`). macOS protects that folder: any other app that reads it, including a self-built Mixxx that isn't sandboxed, gets the "would like to access data from other apps" prompt, and every new build counts as a new app. So every update asked again, and Mixxx waited at start-up until you answered.

**Fix:** builds that don't run in the App Sandbox use `~/Library/Application Support/Mixxx for Traktor`. On the first start Mixxx copies the official app's settings there once (library, cue points, controller setup), and points settings that referred to the old folder, such as the recordings folder, at your home folder. `Sandbox::unsandboxedSettingsPath()` in `src/util/sandbox.cpp`, used from `src/main.cpp` and `src/coreservices.cpp`. Sandboxed builds behave as before.

## 0005: Controller shared data

The draft API from Mixxx [mixxxdj/mixxx#16129](https://github.com/mixxxdj/mixxx/pull/16129) (implementing the [controller shared data proposal](https://github.com/mixxxdj/proposals/blob/main/proposals/2025-12-02_controller_shared_data.md)), applied as is, plus a missing `#include <QElapsedTimer>` in its test. Mappings that set `sharedDataNamespace` on their `<controller>` element can share values between controllers through `engine.getSharedValue()`, `engine.setSharedValue()` and `engine.makeSharedValueConnection()`. The S4 MK3 is two controllers in Mixxx (buttons over HID, screens over USB bulk), so this is how the screens learn about deck switches and browsing.

## 0006: Track list for controller screens

**New:** `LibraryBrowseState` (`src/library/librarybrowsestate.*`) watches the library list you're browsing, the track table or the sidebar, and publishes the rows around the selection: title, artist, BPM, key and length, plus the name of the selected playlist or crate. It polls 10 times a second on the main thread and only sends updates when something changed. QML code, including controller screens, reads it through the `Mixxx.LibraryBrowser` singleton (`src/qml/qmllibrarybrowserproxy.*`), which gets the updates through a queued connection on its own thread.

## 0007: Traktor Kontrol S4 MK3 mapping

These change the S4 MK3 mappings that ship with Mixxx.

- **Screens follow the deck buttons.** The buttons mapping (`Traktor-Kontrol-S4-MK3.js`) already sent the deck selection and pad modes to the screens through an older, never merged API. It now uses controller shared data (patch 0005), and both mapping files set `sharedDataNamespace="TraktorKontrolS4MK3"`. When you switch the left side to deck C (or the right side to D), that side's screen switches too, and an orange **C** or **D** badge shows in its corner.
- **Track list while browsing.** Turning a side's browse knob, pressing it to open a folder, or pressing **VIEW** shows the track list (patch 0006) on that side's screen: the rows around the selection, with BPM and key. It hides 5 seconds after the last turn, or when a new track loads on that deck. While the library is maximized (**VIEW**), it stays open.
- **Fallback.** If Mixxx has no shared data for the mapping, the mappings carry on without it instead of failing to start.

- **Always-on scrolling waveform.** Upstream shows the zoomed, scrolling waveform only while you touch a jog wheel, and hides it 4 seconds later. Now it stays on whenever a track is loaded, like on a CDJ.
- **Multicolour waveform.** The RGB waveform is rebalanced (less bass, more treble, a little more overall) so kicks show orange-red, hi-hats blue, and vocals and synths green. A 3-band style is available too: lows blue, mids amber, highs white.
- **Brighter beat lines:** white instead of light grey.
- **Phase meter.** A thin bar at the top of the scrolling waveform shows how far this deck's beat is from the other deck's. It grows right of centre when this deck is ahead and left when it's behind, and turns green when the beats are less than 2% of a beat apart. The other deck is the one on the other side: A with B, C with D. It only shows when that deck has a track loaded.
- **Steady 30 fps.** Both screens render at 30 fps instead of 60, which stuttered on macOS. The scrolling waveform is set to 30 fps to match.
- **Cheaper frame comparison.** The screen script compares each new frame with the last one, to send only the lines that changed. It runs for every frame of both screens in the JavaScript engine. It now compares two pixels at a time, and no longer allocates an unused 76,800-byte buffer and runs an empty loop on every frame.

New settings, in the **Traktor Kontrol S4 MK3 (Screens)** mapping (Preferences > Controllers). They only affect the Classic screen theme, which is the default:

| Setting | Default | Choices |
| --- | --- | --- |
| Always show the scrolling waveform (Classic theme) | On | On, off |
| Scrolling waveform style (Classic theme) | RGB multicolour (CDJ style) | RGB multicolour (CDJ style), 3-band (blue, amber, white) |
| Show a phase meter against the other deck (Classic theme) | On | On, off |

Files:

- `res/controllers/Traktor Kontrol S4 MK3.bulk.xml`: the three settings, 30 fps for both screens, and the shared data namespace.
- `res/controllers/TraktorKontrolS4MK3Screens/S4MK3/StockScreen.qml`: always-on waveform, waveform styles and colours, beat lines, phase meter, 30 fps waveform, deck following, deck badge, track list.
- `res/controllers/TraktorKontrolS4MK3Screens.qml`: the cheaper frame comparison.
- `res/controllers/Traktor-Kontrol-S4-MK3.js` and `Traktor Kontrol S4 MK3.hid.xml`: shared data for deck selection, pad modes and browsing.

The mapping itself is Antoine Colombier's, from [mixxxdj/mixxx#13653](https://github.com/mixxxdj/mixxx/pull/13653).

## Packaging

Done by `scripts/build-macos.sh`, not by the patches:

- Built with Mixxx's official macOS dependency kit, release flavour (`mixxx-deps-2.7-arm64-osx-rel-ee6dc7fe`), for Apple Silicon.
- `cmake --install` ends with a failing `fixup_bundle` step with this kit. The script finishes the app bundle itself.
- `libfdk-aac.2.0.3.dylib` is copied from the kit into `Contents/Frameworks`, and the executable's rpath is changed from the kit folder to `@executable_path/../Frameworks`. Mixxx links to this library, so it won't start without it.
- `res/images/templates/logo_mixxx.png` is copied into `Contents/Resources/images/templates/`. The S4 MK3 screens show it when Mixxx stops (`SplashOff.qml`). Upstream's macOS bundle doesn't include it, and without it Mixxx disables the screen mapping.
- The app is ad-hoc signed without entitlements, so it runs without the App Sandbox. Sandboxed, it can't read DJ USB sticks.
- The app is called **Mixxx for Traktor.app**. It keeps Mixxx's bundle identifier (`org.mixxx.mixxx`), but has its own settings folder (patch 0004).

## Not included

- **Reconnecting a controller that drops out.** Mixxx only looks for controllers when it starts, and its code warns that adding devices while it runs isn't safe yet. If the S4 MK3 drops out, quit and restart Mixxx.
- **Rendering with Metal.** Patch 0001 switches Qt Quick to OpenGL on macOS. The Metal version is under review upstream in [mixxxdj/mixxx#17712](https://github.com/mixxxdj/mixxx/pull/17712).
