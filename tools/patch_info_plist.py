#!/usr/bin/env python3
"""Make the exported iOS app fill the iPhone Duo and keep its HDR there.

Godot's Xcode template always sets UIRequiresFullScreen. On the Duo's inner
display that key makes iOS treat the app as one fixed screen and shrink it
between black bars, and Godot has no export option for it, so clear it here.

It also adds tools/ios/duo_headroom.cpp to the app, which says why.

    python3 tools/patch_info_plist.py build/ios
"""
import pathlib
import plistlib
import sys

ALL = {
    "UIInterfaceOrientationPortrait",
    "UIInterfaceOrientationPortraitUpsideDown",
    "UIInterfaceOrientationLandscapeLeft",
    "UIInterfaceOrientationLandscapeRight",
}

def main() -> int:
    paths = sorted(pathlib.Path(sys.argv[1]).glob("*/*-Info.plist"))
    if len(paths) != 1:
        print(f"expected one exported Info.plist, found {paths}", file=sys.stderr)
        return 1
    path = paths[0]
    info = plistlib.loads(path.read_bytes())
    info["UIRequiresFullScreen"] = False
    # Without that key Apple wants every orientation, and the layout has them.
    for key in ("UISupportedInterfaceOrientations", "UISupportedInterfaceOrientations~ipad"):
        if set(info.get(key, [])) != ALL:
            print(f"{key} is {info.get(key)}; set the project's handheld orientation to Sensor", file=sys.stderr)
            return 1
    if "UILaunchStoryboardName" not in info:
        print("no launch screen, so iOS would letterbox the app", file=sys.stderr)
        return 1
    path.write_bytes(plistlib.dumps(info, sort_keys=False))
    # The template compiles exactly one C++ file, empty unless there are plugins.
    extra = pathlib.Path(__file__).with_name("ios") / "duo_headroom.cpp"
    slot = path.parent / "dummy.cpp"
    if not slot.is_file():
        print(f"{slot} is gone, so {extra.name} has nowhere to go", file=sys.stderr)
        return 1
    if extra.read_text() not in slot.read_text():
        slot.write_text(slot.read_text() + "\n" + extra.read_text())
    print(f"{path}: full-screen lock cleared, {len(ALL)} orientations, launch screen present, {extra.name} added")
    return 0

if __name__ == "__main__":
    sys.exit(main())
