# Notice

Mixxx for Traktor is a modified version of [Mixxx](https://mixxx.org) ([source code](https://github.com/mixxxdj/mixxx)), the free DJ software made by the Mixxx team and contributors.

## License

Mixxx is licensed under the GNU General Public License, version 2 or (at your option) any later version. Mixxx for Traktor uses the same license: **GPL-2.0-or-later**. [LICENSE](LICENSE) has the text of the GPL version 2.

That covers everything in this repository:

- **`patches/`** contains modified Mixxx source code, as patches against Mixxx commit `64c1cbec91a86bf72fdbaedd5cf750275b29a729`. The original code is copyright the Mixxx team and contributors, and the changes are copyright their authors. All of it is licensed GPL-2.0-or-later.
- **`scripts/`** and **`docs/`** are this project's own build scripts and documentation, also GPL-2.0-or-later.

The rest of Mixxx's source isn't copied into this repository. The build script downloads it from the Mixxx repository. [docs/CHANGES.md](docs/CHANGES.md) describes every change made to it.

Mixxx's own license file adds a special exception for distribution through the Mac App Store. This repository's LICENSE contains only the plain GPL version 2 text.

## Binary releases

A release of Mixxx for Traktor.app is built with `scripts/build-macos.sh` from this repository at the release's tag. It contains:

- Mixxx, built from the commit above with the patches in `patches/` applied.
- Libraries from Mixxx's official macOS dependency kit (`mixxx-deps-2.7-arm64-osx-rel-ee6dc7fe`), linked into the app or bundled with it.

The app includes Mixxx's full license file, with the licenses of the libraries it ships, at `Mixxx for Traktor.app/Contents/Resources/licenses/LICENSE`. It also links the FDK AAC codec (the Fedora-approved build without HE-AAC, used by FFmpeg in Mixxx's dependency kit); its license is in `Contents/Resources/licenses/FDK-AAC.txt`.

Each release also has a `-source.tar.gz` with the exact Mixxx source the app was built from, patches included.

## Not affiliated

Mixxx for Traktor is an independent project. It is not affiliated with, endorsed by or supported by Native Instruments or the Mixxx project. Traktor, Kontrol, Mixxx, CDJ and other product names are trademarks of their respective owners.
