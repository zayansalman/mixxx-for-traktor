# Building Mixxx for Traktor

This builds `dist/Mixxx for Traktor.app` from Mixxx's source code plus the patches in [`patches/`](../patches).

The build uses:

- Mixxx `main` at commit `64c1cbec91a86bf72fdbaedd5cf750275b29a729` (2.7.0-alpha)
- Mixxx's official macOS dependency kit, release flavour: `mixxx-deps-2.7-arm64-osx-rel-ee6dc7fe` (about 1.3 GB to download, 3.2 GB unpacked)
- CMake and Ninja. If you don't have them, CMake 3.31.10 and Ninja 1.13.2 get installed from PyPI into a Python virtual environment.

## What you need

- An Apple Silicon Mac. The build only targets arm64.
- The Xcode Command Line Tools, which include Git and Python 3:

  ```sh
  xcode-select --install
  ```

- About 7 GB of free disk space.
- An internet connection for the first build.

## Build with the script

```sh
git clone https://github.com/zayansalman/mixxx-for-traktor.git
cd mixxx-for-traktor
scripts/build-macos.sh
```

Then try the app:

```sh
open "dist/Mixxx for Traktor.app"
```

The first build takes a while. Running the script again reuses what's already done, so later builds only rebuild what changed.

A locally built app isn't quarantined, so macOS opens it without the Gatekeeper steps from the README.

### What the script does

1. Checks for an Apple Silicon Mac, the Command Line Tools and the patches.
2. Fetches Mixxx at the base commit into `work/mixxx` (a shallow fetch of that one commit).
3. Applies every `patches/*.patch` in order with `git apply`. When the patches change, it resets `work/mixxx` first, so old patches don't stack up.
4. Sets up the dependency kit with Mixxx's own script, `BUILDENV_RELEASE=1 source tools/macos_buildenv.sh setup`. CMake downloads and unpacks the kit during the first configure.
5. Uses `cmake` and `ninja` from your `PATH`, or installs them into `work/venv`.
6. Configures with CMake (flags below).
7. Builds the `mixxx` target.
8. Packages the app:
   - Runs `cmake --install` into `work/inst`. Its last step, `fixup_bundle`, fails with this kit. The script expects that and does the remaining work itself.
   - Copies `libfdk-aac.2.0.3.dylib` from the kit into `Contents/Frameworks`, and changes the executable's rpath from the kit folder to `@executable_path/../Frameworks`.
   - Copies `res/images/templates/logo_mixxx.png` into `Contents/Resources/images/templates/`. The S4 MK3 screens need it.
   - Ad-hoc signs the app (`codesign --force --sign -`) without entitlements, so it isn't sandboxed and can read DJ USB sticks.
   - Moves it to `dist/Mixxx for Traktor.app` and checks the signature, the bundled library and the rpath.

### Settings

All optional, as environment variables:

| Variable | Default | What it is |
| --- | --- | --- |
| `WORK_DIR` | `work` | Mixxx source, build folder and tools |
| `DIST_DIR` | `dist` | Where the finished app goes |
| `BUILDENV_BASEPATH` | `work/buildenv` | Where the dependency kit is downloaded and unpacked |
| `MIXXX_REPO_URL` | `https://github.com/mixxxdj/mixxx.git` | Mixxx git repository |
| `MIXXX_COMMIT` | `64c1cbec91a86bf72fdbaedd5cf750275b29a729` | Mixxx commit to build (full hash) |

For example, to keep the kit outside this folder so you can share it between checkouts:

```sh
BUILDENV_BASEPATH=~/mixxx-buildenv scripts/build-macos.sh
```

### Where things go

| Path | What's in it |
| --- | --- |
| `work/mixxx` | Mixxx source with the patches applied. The script resets it when the patches change, so don't edit files here. |
| `work/buildenv` | The dependency kit and its download |
| `work/build` | CMake build folder |
| `work/venv` | CMake and Ninja, if the script installed them |
| `work/install.log` | Output of `cmake --install` |
| `dist/Mixxx for Traktor.app` | The finished app |

After the first successful build you can delete the kit download to free 1.3 GB. The unpacked kit is what the build uses:

```sh
rm work/buildenv/mixxx-deps-2.7-arm64-osx-rel-ee6dc7fe.zip
```

To start over completely:

```sh
rm -rf work dist
```

## Build by hand

These are the same steps the script runs. Run them from the root of this repository, in one Terminal window, because later steps use variables from earlier ones. They work in zsh (the macOS default) and bash.

Set up the folders:

```sh
ROOT="$PWD"
WORK="$ROOT/work"
mkdir -p "$WORK"
```

Get Mixxx at the base commit. This fetches just that one commit:

```sh
git init "$WORK/mixxx"
cd "$WORK/mixxx"
git remote add origin https://github.com/mixxxdj/mixxx.git
git fetch --depth 1 origin 64c1cbec91a86bf72fdbaedd5cf750275b29a729
git checkout --detach FETCH_HEAD
```

Apply the patches, in order:

```sh
for p in "$ROOT"/patches/*.patch; do git apply "$p"; done
```

Point the build at Mixxx's dependency kit. This only sets environment variables; the kit downloads during the configure step:

```sh
export BUILDENV_BASEPATH="$WORK/buildenv"
mkdir -p "$BUILDENV_BASEPATH"
BUILDENV_RELEASE=1 source tools/macos_buildenv.sh setup
```

Get CMake and Ninja. Skip this if `cmake --version` shows 3.22 or newer and you have `ninja`:

```sh
python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" install cmake==3.31.10 ninja==1.13.2
export PATH="$WORK/venv/bin:$PATH"
```

Configure:

```sh
cmake -S . -B "$WORK/build" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$MIXXX_VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" \
  -DBULK=ON -DCOREAUDIO=ON -DHSS1394=ON -DMACOS_BUNDLE=ON -DMODPLUG=ON -DQML=ON -DWAVPACK=ON \
  -DVCPKG_TARGET_TRIPLET=arm64-osx-min1100-release -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_TESTING=OFF -DBUILD_BENCH=OFF \
  -DBATTERY=ON -DBROADCAST=ON -DHID=ON -DKEYFINDER=ON -DLILV=ON -DOPUS=ON -DQTKEYCHAIN=ON -DVINYLCONTROL=ON \
  -DDOWNLOAD_MANUAL=OFF -DWARNINGS_FATAL=OFF
```

Build:

```sh
cmake --build "$WORK/build" --target mixxx
```

Install into a staging folder. This ends with an error from `fixup_bundle`. That's expected: everything else is installed by then.

```sh
rm -rf "$WORK/inst"
cmake --install "$WORK/build" --prefix "$WORK/inst"
```

Bundle the fdk-aac library and the screens' splash logo:

```sh
APP="$WORK/inst/Mixxx.app"
mkdir -p "$APP/Contents/Frameworks" "$APP/Contents/Resources/images/templates"
cp "$MIXXX_VCPKG_ROOT/installed/arm64-osx-min1100-release/lib/libfdk-aac.2.0.3.dylib" "$APP/Contents/Frameworks/"
cp res/images/templates/logo_mixxx.png "$APP/Contents/Resources/images/templates/"
```

Point the executable's rpath at `Contents/Frameworks` instead of the kit folder:

```sh
OLD_RPATH="$(otool -l "$APP/Contents/MacOS/Mixxx" | sed -n 's/^ *path \(.*\) (offset [0-9]*)$/\1/p')"
echo "$OLD_RPATH"
install_name_tool -rpath "$OLD_RPATH" @executable_path/../Frameworks "$APP/Contents/MacOS/Mixxx"
```

`echo` should print one path, ending in `installed/arm64-osx-min1100-release/lib`.

Sign it ad hoc, without entitlements (the library first, then the app), and move it into place:

```sh
codesign --force --sign - "$APP/Contents/Frameworks/libfdk-aac.2.0.3.dylib"
codesign --force --sign - "$APP"
mkdir -p "$ROOT/dist"
rm -rf "$ROOT/dist/Mixxx for Traktor.app"
mv "$APP" "$ROOT/dist/Mixxx for Traktor.app"
codesign --verify --strict --deep "$ROOT/dist/Mixxx for Traktor.app"
```

## Making a release zip

`ditto` keeps the app's signature and symbolic links intact:

```sh
cd dist
ditto -c -k --keepParent "Mixxx for Traktor.app" "Mixxx-for-Traktor-macOS-arm64.zip"
```

## Changing the patches

The files in `patches/` are generated from a Mixxx checkout, so don't edit them by hand. Work in your own Mixxx checkout (not `work/mixxx`, which the build script resets).

Set one up with the current patches, from the root of this repository:

```sh
ROOT="$PWD"
git init ~/mixxx-dev
cd ~/mixxx-dev
git remote add origin https://github.com/mixxxdj/mixxx.git
git fetch --depth 1 origin 64c1cbec91a86bf72fdbaedd5cf750275b29a729
git checkout -b mixxx-for-traktor FETCH_HEAD
for p in "$ROOT"/patches/*.patch; do git apply "$p"; done
```

Make your changes in `~/mixxx-dev`, then regenerate `patches/` and rebuild:

```sh
cd "$ROOT"
scripts/export-patches.sh ~/mixxx-dev
scripts/build-macos.sh
```

How the export works:

- It takes everything that differs from the base commit (committed, staged and unstaged changes, plus new files git doesn't ignore) and splits it into one patch per feature with `scripts/split-patches.py`:

  | Patch | Covers |
  | --- | --- |
  | `0001-macos-controller-screens.patch` | `src/controllers/rendering/`, and the OpenGL hunk of `src/coreservices.cpp` |
  | `0002-dock-quit-shutdown.patch` | the quit hunk of `src/main.cpp` |
  | `0003-screen-teardown-race.patch` | `src/controllers/scripting/legacy/controllerscriptenginelegacy.cpp` |
  | `0004-own-settings-folder.patch` | `src/util/sandbox.*`, and the settings hunks of `src/main.cpp` and `src/coreservices.cpp` |
  | `0005-controller-shared-data.patch` | the rest of `src/controllers/`, `src/test/`, `res/controllers/engine-api.d.ts`, and `CMakeLists.txt` |
  | `0006-library-browser-for-screens.patch` | `src/library/`, `src/qml/qmllibrarybrowserproxy.*`, and their `CMakeLists.txt` lines |
  | `0007-s4mk3-mapping.patch` | the rest of `res/controllers/` |

- Files shared by several patches are split by hunk, using the keywords in `feature_for()` in `scripts/split-patches.py`. If a changed file isn't covered, the export stops and names it: add a rule there.
- To diff against another base commit:

  ```sh
  scripts/export-patches.sh --base <commit> ~/mixxx-dev
  ```

- It only reads the checkout, never changes it.

The build script notices that the patches changed, resets `work/mixxx` and applies them again.

To move to a newer Mixxx commit, update `MIXXX_COMMIT` in `scripts/build-macos.sh` and `BASE` in `scripts/export-patches.sh`, bring your checkout to that commit with the changes on top, and export again.

## Troubleshooting

- **"SHA256 checksum mismatch" while configuring:** the kit download was cut off. Run the script again; it removes a broken download first. By hand: `rm work/buildenv/*.zip`.
- **"The kit ... looks incomplete":** unpacking was interrupted. Delete the kit folder and run the script again:

  ```sh
  rm -rf work/buildenv/mixxx-deps-2.7-arm64-osx-rel-ee6dc7fe
  ```

- **"... doesn't apply to Mixxx ...":** the patches don't match the Mixxx commit being built. Export them again against that commit.
- **"cmake --install failed":** the last 30 lines of the log are printed, and the full log is in `work/install.log`. A `fixup_bundle` error is expected and handled; anything else isn't.
