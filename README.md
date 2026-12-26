# piupiupiu

One-finger neon arena survivor (Geometry Wars-flavored). **Now a Godot 4 rewrite.**

## Versions
- **`master`** — Godot 4 rewrite (current).
- **branch `unity-original`** / **tag `v1-unity`** — the original Unity build, preserved untouched. `git checkout v1-unity` to get it back exactly.

## Run (Godot 4.8+)
Open the folder in Godot, or: `godot4 res://scenes/Main.tscn`

## Current slice
Player drag-move + auto-fire at nearest enemy, homing enemies, ramping wave spawner, score/multiplier, a second mode where the ship is built during the run, and a native mass-spring "vector grid" background (SpringGrid.gd) rebuilt from the Unity VectorGrid asset. Art (player/enemy sprite sheets, music) reused from the Unity build.


## The field and its enemies
The flow takes its cue from the arcade arena shooters of the late 2000s. `scripts/Arena.gd` sets the size of the field: only a little bigger than the screen, always the same area, and shaped to the screen a run starts on. `scripts/ArenaCamera.gd` shows most of it at once.

A run is a string of waves: a build-up that trickles in anywhere on the field, faster the faster you clear it, a peak of set pieces (swarms from the corners, rows from the walls, packs of dodgers, a ring around the ship), and a breather. The first six peaks each show one new thing; after that they are fresh mixes, with more set pieces, bigger ones and shorter breathers the longer you last, without a ceiling. A boss takes a peak every two and a half minutes. Every number behind this is in `scripts/Ramp.gd`; `scripts/EnemySpawner.gd` only plays it, so a mode with its own pace sets `ramp` on the Spawner node to its own `Ramp` before the run starts. Each peak emits `peaked(wave)`. Basic enemies chase as a crowd (`scripts/Herd.gd` keeps them from stacking) and hurry if left alone, wave enemies race straight back and forth, and smart enemies weave and sidestep shots.

`Player.gd` holds the steering: a stick that starts wherever the thumb lands, reaches full speed 26 points out, follows a thumb that goes further, and has no smoothing.

The ship paints the net it flies through (`SpringGrid.paint`). `paint_time`, `paint_sheet` and `paint_colors` set how long, how strong and which colours.

## Two modes
The title offers **Arcade** and **Evolve**.

* **Arcade** is the tight one: one life, no menus, and the same rules every time. `Main.ARCADE_STEPS` is what the gun gains at each level, always in the same order, so scores compare.
* **Evolve** lets the player build a ship. A run is six sectors of about a minute (`scripts/evolve/Director.gd`), then no upper limit. Levels bring cards; three hits end it. Sparks earned on the way buy lasting upgrades in the Hangar, and clearing the sixth sector opens the next difficulty (a Depth in the code).

Everything Evolve lives in `scripts/evolve/`:

| File | What it holds |
| --- | --- |
| `Kit.gd` | every ability, fusion, core, Hangar upgrade and Depth, with their words and prices, and `OPENS`, the order in which a new player meets them |
| `Build.gd` | what a ship has in this run, and which cards come next |
| `Arsenal.gd` | what the abilities do and how they look; the damage numbers are here |
| `Director.gd` | sectors, set pieces, golden enemies, bosses, and how hard it all gets |
| `Evolve.gd` | the autoload that saves what lasts, in `user://evolve.cfg` with a backup beside it. Arcade's best score and the settings are separate files that it never writes |

The twelve abilities sit on a wheel, in the order of `Kit.ABILITIES`. Each can fuse with either neighbour once both are at level 3, and only once, so a new ability means two new fusions.

A new player starts with three abilities and two cards at a time. Each sector cleared opens the next step of `Kit.OPENS`, at most two in a run: abilities one by one, then boosts, fusions and other cards. The Hangar shows Sparks once they can buy something and the difficulty once there is a second one. The first run starts with an opening that is played and never told (`Opening.gd`): fly, one sleeping target, a few more, two cards, then the new ability alone. Nothing can hurt the ship until it is over, and it plays for everyone whose save does not say `taught`. Cards, the Hangar and what opens during a run show a small looping scene instead of a sentence (`Demo.gd`), the display shows sectors as dots (`EvolveHud.Track`) and icons light up when their ability acts. A new ability is always shown working by itself for a moment (`Arsenal.show_off`), and a golden enemy wears the picture of what it upgrades. Sentences in `Kit.gd` are for screen readers. Saves from before 0.14 keep everything open, and Settings can trade them for a fresh start and back (`Evolve.trade`), so nobody's progress is ever wiped. `PIU_NEW=1` makes the self-playing runs start as a new player.

Checks:

```
godot --headless --path . -s tools/evolve_check.gd                 # rules, saving, whole runs
PIU_RELAUNCH=1 godot --headless --path . -s tools/evolve_check.gd  # what a second launch finds
PIU_WANT=halo,drones godot --headless --fixed-fps 60 --path . -s tools/evolve_sim.gd   # a pilot plays, for balance
```

## Look
"Midnight neon": frosted glass over a glowing net. The glass is clear and only lightly frosted, so shapes behind it can still be made out, the edge is a fine line of light, and nothing in the display glows, so the glow belongs to the game. `scripts/Look.gd` holds the colours, type sizes and controls, and `scripts/Glass.gd` with `art/glass.gdshader` makes the frosted panels, so new screens should be built from those two. The glass caps how bright the picture behind it may get (`cap`), which keeps white text on it at 5:1 contrast even over pure white; `Look.deep` picks colours that are deep enough for white in the same way. A menu is one sheet of glass, and what lies on it is `Glass.inset`. Put panels that show together on one CanvasLayer: the engine copies the screen once per layer that has glass.

The arena is close to black, and only light things are bright: `art/backdrop.gdshader` and the net's resting colours hold it down, and `tools/deepen_sprites.py` gave the ships and enemies their dark bodies.

**The lens.** The arena is drawn on a sheet that reaches past every edge of the screen, exactly as far as the lens bend can look, and `art/post_fx.gdshader` bends that sheet onto the screen. `scripts/Stage.gd` keeps the sheet, its size and its sharpness, which gives way before the frame rate does. The arena is on canvas layer bit 2; anything in it that sets `top_level` has to call `Stage.join` as well.

**Glow.** The environment in `scenes/Main.tscn` adds up five sizes of blur, the small ones strongest, so light falls away exponentially from a hot core. Menus take the arena down with `Main.dim`, never with a sheet over everything, so the display stays bright.

**HDR.** Colours in the arena may go past 1.0, and shots and sparks do. `art/post_fx.gdshader` is the only place that fits them to the screen, up to the shader global `hdr_peak`: 1.0 on an ordinary screen, more on an HDR one. `scripts/HdrOutput.gd` keeps that number in step with what the phone allows right now and with the player's HDR brightness setting. Words and icons take a fifth of the extra light (`art/ink.gdshader`), or they would look grey beside the shots, and the logo takes a share too (`art/neon_light.gdshader`). While a menu is up the arena gives its HDR light back. Always judge the display with `PIU_HDR=4` as well as without. On a desktop, `PIU_HDR=4` pretends the screen can go to four times white. `tools/ios/duo_headroom.cpp` works around Godot losing HDR on an opened iPhone Duo.

Sprites, icons and the logo are in `art/neon/`. The typeface is Quicksand, under the SIL Open Font License (`art/fonts/Quicksand-OFL.txt`), which ships inside the app.

## Screens
`scripts/ScreenLayout.gd` is the only place that knows the shape of the screen. Every screen asks it for the safe area and for the two halves either side of the iPhone Duo's crease, and re-lays itself out when the phone is opened, closed or turned. On the closed Duo held upright only the camera's corner is taken, so screens use `low` (the whole width, below that corner) or `column` (centred, any height) there and not `safe`.

On a desktop, press **F** to step through the phone screens, or start on one with `PIU_SCREEN=duo_inner_landscape`. `godot --headless --path . -s tools/layout_check.gd` checks every screen of the game on all of them.

To fill the iPhone Duo the app must be built with the iOS 27.1 SDK (Xcode 27.1+), and `tools/patch_info_plist.py` must run on the exported project; both are in `.github/actions/export-ios`. Opening or closing the phone is never a move in the game.
