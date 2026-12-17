#!/usr/bin/env bash
#
# Build "Mixxx for Traktor.app": Mixxx at a fixed upstream commit, plus the
# patches in patches/, packaged as an ad-hoc signed macOS app for Apple Silicon.
#
# Usage: scripts/build-macos.sh [--help]
#
# Settings (environment variables, all optional):
#   WORK_DIR           Mixxx source, build folder and tools. Default: work/
#   DIST_DIR           Where the finished app goes.          Default: dist/
#   BUILDENV_BASEPATH  Where Mixxx's macOS dependency kit is downloaded and
#                      unpacked (1.3 GB download, 3.2 GB unpacked).
#                      Default: $WORK_DIR/buildenv
#   MIXXX_REPO_URL     Mixxx git repository. Default: the official one.
#   MIXXX_COMMIT       Mixxx commit to build (full 40-character hash).
#
# Safe to run again: steps that are already done are reused, so a second run
# only rebuilds what changed. Works with the bash 3.2 that ships with macOS.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

MIXXX_REPO_URL="${MIXXX_REPO_URL:-https://github.com/mixxxdj/mixxx.git}"
# Mixxx main, 2.7.0-alpha. Keep in sync with DEFAULT_BASE in export-patches.sh.
MIXXX_COMMIT="${MIXXX_COMMIT:-64c1cbec91a86bf72fdbaedd5cf750275b29a729}"
WORK_DIR="${WORK_DIR:-$ROOT_DIR/work}"
DIST_DIR="${DIST_DIR:-$ROOT_DIR/dist}"
PATCH_DIR="$ROOT_DIR/patches"

APP_NAME="Mixxx for Traktor"
APP_BUNDLE_ID="io.github.zayansalman.mixxx-for-traktor"
TRIPLET="arm64-osx-min1100-release"
# Versions used for the project's builds. Only installed if cmake or ninja
# are missing (or cmake is older than Mixxx needs).
CMAKE_PIP_SPEC="cmake==3.31.10"
NINJA_PIP_SPEC="ninja==1.13.2"
MIN_CMAKE_VERSION="3.22"
# Rough disk space needed for a first build, in GB.
MIN_FREE_GB=7

STEP=0
STEPS=8

log() { printf '==> %s\n' "$*"; }
step() {
    STEP=$((STEP + 1))
    printf '\n[%d/%d] %s\n' "$STEP" "$STEPS" "$*"
}
warn() { printf 'warning: %s\n' "$*" >&2; }
die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

usage() {
    # Print the comment block at the top of this file.
    sed -n '3,/^$/s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
}

# True if version $1 is at least version $2 (numeric, dot-separated).
version_ge() {
    local IFS=.
    local -a have want
    read -r -a have <<<"$1"
    read -r -a want <<<"$2"
    local i h w
    for i in 0 1 2; do
        h="${have[$i]:-0}"
        w="${want[$i]:-0}"
        h="${h%%[!0-9]*}"
        w="${w%%[!0-9]*}"
        h=$((10#${h:-0}))
        w=$((10#${w:-0}))
        if [[ $h -gt $w ]]; then return 0; fi
        if [[ $h -lt $w ]]; then return 1; fi
    done
    return 0
}

# Libraries a Mach-O file links to that macOS doesn't provide, one per line.
non_system_libs() {
    local out
    out="$(otool -L "$1")" || die "otool failed on $1"
    printf '%s\n' "$out" |
        sed -n 's/^[[:space:]]*\(.*\) (compatibility version .*/\1/p' |
        { grep -v -E '^(/System/Library/|/usr/lib/)' || true; }
}

# The LC_RPATH entries of a Mach-O file, one per line.
rpaths_of() {
    local out
    out="$(otool -l "$1")" || die "otool failed on $1"
    printf '%s\n' "$out" | awk '
        $1 == "cmd" && $2 == "LC_RPATH" {
            getline; getline
            sub(/^[ \t]*path /, "")
            sub(/ \(offset [0-9]+\)$/, "")
            print
        }'
}

# Make $2 the only LC_RPATH of Mach-O file $1.
set_only_rpath() {
    local file="$1" want="$2" rpaths rp found=0
    rpaths="$(rpaths_of "$file")"
    while IFS= read -r rp; do
        [[ -n "$rp" ]] || continue
        if [[ "$rp" == "$want" && $found -eq 0 ]]; then
            found=1
        else
            install_name_tool -delete_rpath "$rp" "$file"
        fi
    done <<<"$rpaths"
    if [[ $found -eq 0 ]]; then
        install_name_tool -add_rpath "$want" "$file"
    fi
}

check_system() {
    step "Checking this Mac"
    [[ "$(uname -s)" == "Darwin" ]] || die "this script builds the macOS app, so it has to run on a Mac"
    [[ "$(uname -m)" == "arm64" ]] || die "this build needs an Apple Silicon Mac (this one is $(uname -m))"
    xcode-select -p >/dev/null 2>&1 ||
        die "the Xcode Command Line Tools are missing. Install them with: xcode-select --install"
    local tool
    for tool in git clang codesign install_name_tool otool shasum xattr; do
        command -v "$tool" >/dev/null 2>&1 ||
            die "'$tool' not found. Install the Xcode Command Line Tools: xcode-select --install"
    done
    [[ "$MIXXX_COMMIT" =~ ^[0-9a-f]{40}$ ]] ||
        die "MIXXX_COMMIT must be a full 40-character commit hash, not '$MIXXX_COMMIT'"

    PATCHES=()
    local p
    for p in "$PATCH_DIR"/*.patch; do
        [[ -e "$p" ]] && PATCHES+=("$p")
    done
    [[ ${#PATCHES[@]} -gt 0 ]] || die "no patches found in $PATCH_DIR"

    local free_gb
    free_gb="$(df -Pk "$WORK_DIR" | awk 'NR == 2 { printf "%d", $4 / 1048576 }')"
    if [[ -n "$free_gb" && "$free_gb" -lt "$MIN_FREE_GB" ]]; then
        warn "only ${free_gb} GB free in $WORK_DIR. A first build needs about ${MIN_FREE_GB} GB."
    fi
    log "OK: macOS $(sw_vers -productVersion 2>/dev/null || echo '?') on arm64, ${#PATCHES[@]} patches"
}

fetch_source() {
    step "Getting Mixxx ${MIXXX_COMMIT:0:10}"
    # This checkout gets reset and cleaned, so only ever touch one this
    # script created (marked by a file in its .git folder).
    local marker="$SRC_DIR/.git/created-by-mixxx-for-traktor"
    if [[ ! -d "$SRC_DIR/.git" ]]; then
        mkdir -p "$SRC_DIR"
        git -C "$SRC_DIR" init -q
        touch "$marker"
    fi
    [[ -f "$marker" ]] ||
        die "$SRC_DIR is a git checkout this script didn't create, so it won't reset it. Set WORK_DIR to another folder."
    if git -C "$SRC_DIR" remote get-url origin >/dev/null 2>&1; then
        git -C "$SRC_DIR" remote set-url origin "$MIXXX_REPO_URL"
    else
        git -C "$SRC_DIR" remote add origin "$MIXXX_REPO_URL"
    fi

    local head
    head="$(git -C "$SRC_DIR" rev-parse -q --verify HEAD 2>/dev/null || true)"
    if [[ "$head" == "$MIXXX_COMMIT" ]]; then
        log "Already there: $SRC_DIR"
        return
    fi
    log "Fetching that one commit (shallow) from $MIXXX_REPO_URL"
    git -C "$SRC_DIR" fetch --depth 1 --no-tags origin "$MIXXX_COMMIT" ||
        die "couldn't fetch Mixxx $MIXXX_COMMIT from $MIXXX_REPO_URL. Check your internet connection."
    git -C "$SRC_DIR" -c advice.detachedHead=false checkout -q --force --detach FETCH_HEAD
    rm -f "$PATCH_STAMP"
    log "Checked out into $SRC_DIR"
}

apply_patches() {
    step "Applying patches"
    local p base stamp
    stamp="$({
        echo "$MIXXX_COMMIT"
        cat "${PATCHES[@]}"
    } | shasum -a 256 | cut -d ' ' -f 1)"
    if [[ -f "$PATCH_STAMP" && "$(cat "$PATCH_STAMP")" == "$stamp" ]]; then
        log "Already applied (patches unchanged since the last run)"
        return
    fi

    for p in "${PATCHES[@]}"; do
        base="$(awk '/^diff --git /{exit} /^Mixxx-Base:/{print $2; exit}' "$p")"
        if [[ -n "$base" && "$base" != "$MIXXX_COMMIT" ]]; then
            warn "$(basename "$p") was made for Mixxx ${base:0:10}, but this build uses ${MIXXX_COMMIT:0:10}"
        fi
    done

    # Start from a clean checkout, so patches from an earlier run don't stack up.
    rm -f "$PATCH_STAMP"
    git -C "$SRC_DIR" reset -q --hard "$MIXXX_COMMIT"
    git -C "$SRC_DIR" clean -q -f -d
    for p in "${PATCHES[@]}"; do
        log "$(basename "$p")"
        git -C "$SRC_DIR" apply --whitespace=nowarn "$p" ||
            die "$(basename "$p") doesn't apply to Mixxx ${MIXXX_COMMIT:0:10}. Regenerate it with scripts/export-patches.sh."
    done
    echo "$stamp" >"$PATCH_STAMP"
}

setup_kit() {
    step "Setting up Mixxx's macOS dependency kit"
    export BUILDENV_BASEPATH="${BUILDENV_BASEPATH:-$WORK_DIR/buildenv}"
    mkdir -p "$BUILDENV_BASEPATH"
    BUILDENV_BASEPATH="$(cd "$BUILDENV_BASEPATH" && pwd)"
    export BUILDENV_RELEASE=1

    # Mixxx's own setup script. It reads variables that may be unset (for
    # example GITHUB_ENV), so don't treat unset variables as errors meanwhile.
    set +u
    # shellcheck source=/dev/null
    source "$SRC_DIR/tools/macos_buildenv.sh" setup
    set -u
    [[ -n "${MIXXX_VCPKG_ROOT:-}" && -n "${BUILDENV_NAME:-}" ]] ||
        die "tools/macos_buildenv.sh didn't set up the kit"
    KIT_LIB_DIR="$MIXXX_VCPKG_ROOT/installed/$TRIPLET/lib"
    KIT_ZIP="$BUILDENV_BASEPATH/$BUILDENV_NAME.zip"

    if [[ -d "$MIXXX_VCPKG_ROOT" ]]; then
        [[ -f "$MIXXX_VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" ]] ||
            die "the kit in $MIXXX_VCPKG_ROOT looks incomplete. Delete that folder and run this script again."
        log "Kit ready: $MIXXX_VCPKG_ROOT"
        return
    fi
    # A download that was cut off makes CMake stop with a checksum error.
    if [[ -f "$KIT_ZIP" && -n "${BUILDENV_SHA256:-}" ]] &&
        [[ "$(shasum -a 256 "$KIT_ZIP" | cut -d ' ' -f 1)" != "$BUILDENV_SHA256" ]]; then
        warn "removing the incomplete download $KIT_ZIP"
        rm -f "$KIT_ZIP"
    fi
    log "The kit ($BUILDENV_NAME, about 1.3 GB) downloads and unpacks during the first configure"
}

ensure_tools() {
    step "Getting CMake and Ninja"
    local version
    if command -v cmake >/dev/null 2>&1 && command -v ninja >/dev/null 2>&1; then
        version="$(cmake --version | awk 'NR == 1 { print $3 }')"
        if version_ge "$version" "$MIN_CMAKE_VERSION"; then
            log "Using $(command -v cmake) ($version) and $(command -v ninja)"
            return
        fi
        warn "CMake $version is too old (Mixxx needs $MIN_CMAKE_VERSION or newer)"
    fi
    if [[ ! -x "$VENV_DIR/bin/cmake" || ! -x "$VENV_DIR/bin/ninja" ]]; then
        command -v python3 >/dev/null 2>&1 ||
            die "python3 not found. It comes with the Xcode Command Line Tools: xcode-select --install"
        log "Installing $CMAKE_PIP_SPEC and $NINJA_PIP_SPEC into $VENV_DIR"
        python3 -m venv "$VENV_DIR"
        "$VENV_DIR/bin/python" -m pip install --quiet --disable-pip-version-check \
            "$CMAKE_PIP_SPEC" "$NINJA_PIP_SPEC"
    fi
    export PATH="$VENV_DIR/bin:$PATH"
    log "Using CMake and Ninja from $VENV_DIR"
}

configure() {
    step "Configuring"
    local -a flags=(
        -G Ninja
        -DCMAKE_TOOLCHAIN_FILE="$MIXXX_VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake"
        -DBULK=ON
        -DCOREAUDIO=ON
        -DHSS1394=ON
        -DMACOS_BUNDLE=ON
        -DMODPLUG=ON
        -DQML=ON
        -DWAVPACK=ON
        -DVCPKG_TARGET_TRIPLET="$TRIPLET"
        -DCMAKE_BUILD_TYPE=Release
        -DBUILD_TESTING=OFF
        -DBUILD_BENCH=OFF
        -DBATTERY=ON
        -DBROADCAST=ON
        -DHID=ON
        -DKEYFINDER=ON
        -DLILV=ON
        -DOPUS=ON
        -DQTKEYCHAIN=ON
        -DVINYLCONTROL=ON
        -DDOWNLOAD_MANUAL=OFF
        -DWARNINGS_FATAL=OFF
    )
    cmake -S "$SRC_DIR" -B "$BUILD_DIR" "${flags[@]}"
}

build() {
    step "Building Mixxx (the first build takes a while)"
    cmake --build "$BUILD_DIR" --target mixxx
}

# Copy the non-system libraries the executable links to (libfdk-aac) from the
# kit into Contents/Frameworks, and point the executable's rpath there.
bundle_libraries() {
    local app="$1"
    local exe="$app/Contents/MacOS/Mixxx" frameworks="$app/Contents/Frameworks"
    local libs lib name
    mkdir -p "$frameworks"
    libs="$(non_system_libs "$exe")"
    while IFS= read -r lib; do
        [[ -n "$lib" ]] || continue
        name="${lib##*/}"
        [[ -f "$KIT_LIB_DIR/$name" ]] ||
            die "Mixxx links to $lib, but $KIT_LIB_DIR/$name doesn't exist"
        log "Bundling $name"
        cp -f "$KIT_LIB_DIR/$name" "$frameworks/$name"
        chmod 755 "$frameworks/$name"
        if [[ "$(otool -D "$frameworks/$name" | sed -n 2p)" != "@rpath/$name" ]]; then
            install_name_tool -id "@rpath/$name" "$frameworks/$name"
        fi
        if [[ "$lib" != "@rpath/$name" ]]; then
            install_name_tool -change "$lib" "@rpath/$name" "$exe"
        fi
    done <<<"$libs"
    # Libraries a partly finished fixup_bundle may have copied next to the
    # executable. Mixxx now loads them from Contents/Frameworks.
    rm -f "$app/Contents/MacOS/"*.dylib
    set_only_rpath "$exe" "@executable_path/../Frameworks"
}

# Ad-hoc signature without entitlements: no sandbox, so Mixxx can read music
# from USB drives. Nested libraries first, then the app.
sign_app() {
    local app="$1" lib
    # Extended attributes (Finder info, resource forks) break codesign.
    xattr -cr "$app" 2>/dev/null || true
    for lib in "$app/Contents/Frameworks/"*.dylib; do
        [[ -e "$lib" ]] || continue
        codesign --force --sign - "$lib"
    done
    codesign --force --sign - "$app"
}

verify_app() {
    local app="$1"
    local exe="$app/Contents/MacOS/Mixxx" libs lib name entitlements rpaths
    codesign --verify --strict --deep "$app" || die "the code signature of $app doesn't verify"
    entitlements="$(codesign -d --entitlements - "$app" 2>/dev/null || true)"
    [[ "$entitlements" != *app-sandbox* ]] ||
        die "$app is sandboxed. It must not be, or Mixxx can't read USB drives."
    libs="$(non_system_libs "$exe")"
    while IFS= read -r lib; do
        [[ -n "$lib" ]] || continue
        name="${lib##*/}"
        [[ "$lib" == "@rpath/$name" && -f "$app/Contents/Frameworks/$name" ]] ||
            die "Mixxx links to $lib, which isn't bundled in Contents/Frameworks"
    done <<<"$libs"
    rpaths="$(rpaths_of "$exe")"
    [[ "$rpaths" == "@executable_path/../Frameworks" ]] ||
        die "unexpected rpath in $exe: $rpaths"
    [[ -f "$app/Contents/Resources/images/templates/logo_mixxx.png" ]] ||
        die "the screen splash logo is missing from $app"
    [[ -f "$app/Contents/Resources/controllers/Traktor Kontrol S4 MK3.bulk.xml" ]] ||
        die "the S4 MK3 screen mapping is missing from $app"
}

# Gives the app its own name and identifier (so it doesn't clash with the
# official Mixxx) and ships the FDK AAC license next to Mixxx's licenses.
name_app() {
    local app="$1" plist="$1/Contents/Info.plist" key
    log "Naming the app $APP_NAME ($APP_BUNDLE_ID)"
    for key in CFBundleName CFBundleDisplayName; do
        /usr/libexec/PlistBuddy -c "Set :$key $APP_NAME" "$plist" 2>/dev/null ||
            /usr/libexec/PlistBuddy -c "Add :$key string $APP_NAME" "$plist"
    done
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $APP_BUNDLE_ID" "$plist"
    cp -f "$MIXXX_VCPKG_ROOT/installed/$TRIPLET/share/fdk-aac/copyright" \
        "$app/Contents/Resources/licenses/FDK-AAC.txt"
}

package_app() {
    step "Packaging $APP_NAME.app"
    local stage="$WORK_DIR/inst" install_log="$WORK_DIR/install.log"
    rm -rf "$stage"

    log "cmake --install (log: $install_log)"
    if ! cmake --install "$BUILD_DIR" --prefix "$stage" >"$install_log" 2>&1; then
        # The last install step, fixup_bundle, fails with the dependency kit.
        # Everything else is installed by then, and the steps below do its job.
        if grep -q -E 'fixup_bundle|BundleUtilities|BundleInstall' "$install_log"; then
            log "fixup_bundle failed, as expected; finishing the app here instead"
        else
            tail -n 30 "$install_log" >&2
            die "cmake --install failed. Full log: $install_log"
        fi
    fi

    local app="$stage/Mixxx.app"
    [[ -x "$app/Contents/MacOS/Mixxx" ]] ||
        die "cmake --install didn't produce $app/Contents/MacOS/Mixxx. See $install_log"
    [[ -d "$app/Contents/Resources/qml" ]] ||
        die "cmake --install didn't install the QML files. See $install_log"

    bundle_libraries "$app"

    # The S4 MK3 screens show this logo when Mixxx quits (SplashOff.qml).
    # Upstream doesn't install it into the macOS bundle.
    log "Adding the screens' splash logo"
    mkdir -p "$app/Contents/Resources/images/templates"
    cp -f "$SRC_DIR/res/images/templates/logo_mixxx.png" "$app/Contents/Resources/images/templates/"

    name_app "$app"

    # Drop debug information: the linker's debug map records build folder paths.
    log "Stripping debug information"
    strip -S "$app/Contents/MacOS/Mixxx" 2>/dev/null

    log "Signing (ad-hoc, no entitlements, not sandboxed)"
    sign_app "$app"

    mkdir -p "$DIST_DIR"
    FINAL_APP="$DIST_DIR/$APP_NAME.app"
    rm -rf "$FINAL_APP"
    mv "$app" "$FINAL_APP"
    rm -rf "$stage"
    verify_app "$FINAL_APP"
}

main() {
    case "${1:-}" in
    "") ;;
    -h | --help)
        usage
        exit 0
        ;;
    *)
        usage >&2
        die "unknown argument: $1"
        ;;
    esac

    mkdir -p "$WORK_DIR" "$DIST_DIR"
    WORK_DIR="$(cd "$WORK_DIR" && pwd)"
    DIST_DIR="$(cd "$DIST_DIR" && pwd)"
    SRC_DIR="$WORK_DIR/mixxx"
    BUILD_DIR="$WORK_DIR/build"
    VENV_DIR="$WORK_DIR/venv"
    PATCH_STAMP="$WORK_DIR/.patches-applied"

    check_system
    fetch_source
    apply_patches
    setup_kit
    ensure_tools
    configure
    build
    package_app

    printf '\nDone: %s\n' "$FINAL_APP"
    printf 'Try it:  open "%s"\n' "$FINAL_APP"
    if [[ -f "$KIT_ZIP" && -d "$MIXXX_VCPKG_ROOT" ]]; then
        printf 'To free 1.3 GB, delete the kit download (the unpacked kit stays):  rm "%s"\n' "$KIT_ZIP"
    fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
