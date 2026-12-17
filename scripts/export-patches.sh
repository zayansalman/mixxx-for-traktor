#!/usr/bin/env bash
#
# Regenerate patches/ from a local Mixxx checkout that has the changes applied.
#
# Takes everything that differs from the base commit (committed, staged and
# unstaged changes, plus new files git doesn't ignore) and splits it into one
# patch per feature with scripts/split-patches.py. Files that several features
# touch (src/main.cpp, src/coreservices.cpp, CMakeLists.txt) are split by hunk.
# A changed file that no rule covers stops the export, so nothing is dropped.
#
# The checkout is only read, never changed.
#
# Usage: scripts/export-patches.sh [--base <commit>] <mixxx-checkout>

set -euo pipefail

# The Mixxx commit the patches apply to.
# Keep in sync with MIXXX_COMMIT in scripts/build-macos.sh.
BASE="64c1cbec91a86bf72fdbaedd5cf750275b29a729"
if [[ "${1:-}" == "--base" ]]; then
    BASE="${2:?--base needs a commit}"
    shift 2
fi
CHECKOUT="${1:?usage: scripts/export-patches.sh [--base <commit>] <mixxx-checkout>}"
CHECKOUT="$(cd "$CHECKOUT" && pwd)"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATCH_DIR="$ROOT_DIR/patches"

# Never take git's optional locks, and don't depend on anyone's git config.
export GIT_OPTIONAL_LOCKS=0
git_() {
    git -C "$CHECKOUT" -c core.quotePath=false -c diff.noprefix=false \
        -c diff.mnemonicPrefix=false -c diff.renames=false "$@"
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

git_ diff --binary "$BASE" > "$TMP/full.diff"
# New, untracked files.
while IFS= read -r -d '' file; do
    git_ diff --no-index --binary /dev/null "$file" >> "$TMP/full.diff" || true
done < <(git_ ls-files -z --others --exclude-standard)

mkdir -p "$PATCH_DIR"
rm -f "$PATCH_DIR"/*.patch
python3 -I "$ROOT_DIR/scripts/split-patches.py" "$TMP/full.diff" "$PATCH_DIR"
echo "Patches written to $PATCH_DIR"
