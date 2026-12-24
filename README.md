# piupiupiu

One-finger neon arena survivor (Geometry Wars-flavored). **Now a Godot 4 rewrite.**

## Versions
- **`master`** — Godot 4 rewrite (current).
- **branch `unity-original`** / **tag `v1-unity`** — the original Unity build, preserved untouched. `git checkout v1-unity` to get it back exactly.

## Run (Godot 4.8+)
Open the folder in Godot, or: `godot4 res://scenes/Main.tscn`

## Current slice
Player drag-move + auto-fire at nearest enemy, homing enemies, ramping wave spawner, score/multiplier, and a native mass-spring "vector grid" background (SpringGrid.gd) rebuilt from the Unity VectorGrid asset. Art (player/enemy sprite sheets, music) reused from the Unity build.


## Screens
`scripts/ScreenLayout.gd` is the only place that knows the shape of the screen. Every screen asks it for the safe area and for the two halves either side of the iPhone Duo's crease, and re-lays itself out when the phone is opened, closed or turned.

On a desktop, press **F** to step through the phone screens, or start on one with `PIU_SCREEN=duo_inner_landscape`. `godot --headless --path . -s tools/layout_check.gd` checks every screen of the game on all of them.

To fill the iPhone Duo the app must be built with the iOS 27.1 SDK (Xcode 27.1+), and `tools/patch_info_plist.py` must run on the exported project; both are in `.github/actions/export-ios`. Opening or closing the phone is never a move in the game.
