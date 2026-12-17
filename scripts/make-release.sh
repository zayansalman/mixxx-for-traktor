#!/usr/bin/env bash
#
# Makes the release files from a finished build: the app as a zip, the matching
# Mixxx source with the patches applied, and checksums. The version comes from
# the VERSION file.
#
# Usage: WORK_DIR=... DIST_DIR=... scripts/make-release.sh
# (the same WORK_DIR and DIST_DIR you gave scripts/build-macos.sh)

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${WORK_DIR:-$ROOT_DIR/work}"
DIST_DIR="${DIST_DIR:-$ROOT_DIR/dist}"
NAME="Mixxx-for-Traktor-$(cat "$ROOT_DIR/VERSION")"
APP="$DIST_DIR/Mixxx for Traktor.app"
SRC="$WORK_DIR/mixxx"
OUT="$DIST_DIR/release"

[[ -d "$APP" ]] || { echo "error: no app in $DIST_DIR. Run scripts/build-macos.sh first." >&2; exit 1; }

# Nothing from your home folder may end up in a release.
if grep -r -a -q -F "$HOME" "$APP"; then
    echo "error: the app contains your home folder path ($HOME)." >&2
    echo "Build outside your home folder, e.g. WORK_DIR=/Users/Shared/mixxx-for-traktor-build/work" >&2
    exit 1
fi
codesign --verify --strict --deep "$APP"

rm -rf "$OUT"
mkdir -p "$OUT"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUT/$NAME-macOS-arm64.zip"

# The exact source the app was built from: Mixxx plus the patches. A temporary
# index keeps the checkout's own index untouched.
index="$(mktemp -u)"
trap 'rm -f "$index"' EXIT
tree="$(cd "$SRC" && GIT_INDEX_FILE="$index" git read-tree HEAD &&
    GIT_INDEX_FILE="$index" git add -A && GIT_INDEX_FILE="$index" git write-tree)"
git -C "$SRC" archive --format=tar.gz --prefix="$NAME-source/" -o "$OUT/$NAME-source.tar.gz" "$tree"

(cd "$OUT" && shasum -a 256 "$NAME"-* >SHA256SUMS.txt)
ls -l "$OUT"
