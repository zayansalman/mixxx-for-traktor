"""Split the full diff of the local Mixxx tree into per-feature patches.

Usage: python3 -I split_patches.py <full.diff> <out_dir>
Hunks of files shared by several features are assigned by content keywords.
"""
import re
import sys
from pathlib import Path

FEATURES = [
    ("0001-macos-controller-screens.patch", "Render controller screens on macOS (OpenGL scene graph, serialized screen render threads)"),
    ("0002-dock-quit-shutdown.patch", "Run the normal shutdown when quitting from the Dock"),
    ("0003-screen-teardown-race.patch", "Fix a crash when a controller with screens disconnects"),
    ("0004-own-settings-folder.patch", "Own settings folder for unsandboxed builds (no repeated macOS permission prompt)"),
    ("0005-controller-shared-data.patch", "Controller shared data API (upstream draft mixxxdj/mixxx#16129)"),
    ("0006-library-browser-for-screens.patch", "Library browse state for controller screens (Mixxx.LibraryBrowser)"),
    ("0007-s4mk3-mapping.patch", "Traktor Kontrol S4 MK3 mapping: CDJ-style screens, deck following, track list"),
]


def feature_for(path, hunk):
    if path == "src/controllers/rendering/controllerrenderingengine.cpp":
        return 0
    if path == "src/coreservices.cpp":
        return 0 if "setGraphicsApi" in hunk else 3
    if path == "src/main.cpp":
        return 1 if "QCoreApplication::exit" in hunk else 3
    if path == "src/controllers/scripting/legacy/controllerscriptenginelegacy.cpp":
        return 2
    if path.startswith("src/util/sandbox"):
        return 3
    if path == "CMakeLists.txt":
        return 5 if ("librarybrowsestate" in hunk or "qmllibrarybrowserproxy" in hunk) else 4
    if path.startswith(("src/library/", "src/qml/qmllibrarybrowserproxy")):
        return 5
    if path.startswith("res/controllers/") and path != "res/controllers/engine-api.d.ts":
        return 6
    if path.startswith(("src/controllers/", "src/test/", "res/controllers/engine-api.d.ts")):
        return 4
    raise SystemExit(f"unassigned file: {path}")


def main():
    diff = Path(sys.argv[1]).read_text()
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    files = re.split(r"(?m)^(?=diff --git )", diff)
    buckets = [[] for _ in FEATURES]
    for block in files:
        if not block.startswith("diff --git"):
            continue
        m = re.match(r"diff --git a/(.+?) b/", block)
        path = m.group(1).strip('"')
        parts = re.split(r"(?m)^(?=@@ )", block)
        header, hunks = parts[0], parts[1:]
        if not hunks:  # e.g. mode-only changes
            buckets[feature_for(path, "")].append(block)
            continue
        per_feature = {}
        for hunk in hunks:
            per_feature.setdefault(feature_for(path, hunk), []).append(hunk)
        for idx, hs in per_feature.items():
            buckets[idx].append(header + "".join(hs))
    for (name, title), blocks in zip(FEATURES, buckets):
        if not blocks:
            continue
        (out / name).write_text(f"{title}\n\n" + "".join(blocks))
        print(f"{name}: {len(blocks)} file(s)")


if __name__ == "__main__":
    main()
