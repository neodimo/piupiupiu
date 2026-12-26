extends Node
## Screen layout (autoload): the one place that knows the shape of the screen.
##
## The iPhone Duo has an outer display (466 x 678 pt) and an inner folding one
## (669 x 951 pt), and each can be held upright or sideways. Every screen in the
## game asks this node where it may put things and re-lays itself out on
## `changed`, so nothing depends on a particular device or orientation:
##
## * `safe`    - the area clear of the camera, status column and home indicator.
## * `info`    - where titles, logos and results go.
## * `actions` - where buttons go, on the side nearest the thumbs.
## * `low`     - like `safe`, but on the folded Duo held upright it takes the whole
##   width of the glass. Only the camera's corner is in the way there, so what
##   sits lower down is centred on the screen and not beside an empty strip.
## * `column`  - like `safe`, but centred on the glass: as wide as fits beside the
##   camera's corner, so narrow things can be in the middle at any height.
## * `lens`    - the camera itself. Lists that scroll may run past the rest of its
##   corner, never under this.
##
## Upright phones stack both in `safe`. Sideways, `info` is the left half and
## `actions` the right. Opened upright, they are the top and bottom halves. On
## the inner display the two never touch the crease.
##
## All rects are in viewport units. Text and buttons keep the same physical size
## on both displays because the viewport is sized from points, not pixels.
##
## Desktop testing: PIU_SCREEN=<name from SIM_SCREENS> starts on that screen, and
## F steps through them.

## The window changed size, or the system moved the safe area.
signal changed
## The game moved between the outer and the inner display.
signal display_switched

enum Crease { NONE, VERTICAL, HORIZONTAL }

## An ordinary iPhone is 402 pt wide and the game was drawn for 1080 units.
const UNITS_PER_PT := 1080.0 / 402.0
const BASE_SHORT_UNITS := 1080.0
const MAX_SHORT_UNITS := 1800.0
## Ordinary iPhones are about 2.17:1; both Duo displays are about 1.4:1.
const TALL_PHONE_ASPECT := 1.6
## Only the Duo's inner display is a phone screen this wide (outer: 466 pt).
const INNER_MIN_SHORT_PT := 600.0
## Width of the folding region to keep clear.
const CREASE_PT := 40.0
## The camera's corner of the outer display. iOS reports it as 84 x 170 pt in the
## simulator, camera and Dynamic Island together; the camera alone ends 67 pt from
## either edge.
const CAMERA_PT := 176.0
const LENS_PT := 74.0
const DUO_MODEL := "iPhone19,4"
const GAP := 40.0

## Points, and safe-area insets as left, top, right, bottom.
const SIM_SCREENS := {
	"duo_outer_portrait": {"size": Vector2(466, 678), "insets": Vector4(0, 0, 84, 34)},
	"duo_outer_landscape": {"size": Vector2(678, 466), "insets": Vector4(84, 0, 0, 21)},
	"duo_outer_landscape_flipped": {"size": Vector2(678, 466), "insets": Vector4(0, 0, 84, 21)},
	"duo_inner_landscape": {"size": Vector2(951, 669), "insets": Vector4(0, 0, 84, 34)},
	"duo_inner_landscape_flipped": {"size": Vector2(951, 669), "insets": Vector4(84, 0, 0, 34)},
	"duo_inner_portrait": {"size": Vector2(669, 951), "insets": Vector4(0, 82, 0, 34)},
	"iphone": {"size": Vector2(402, 874), "insets": Vector4(0, 62, 0, 34)},
}

var view := Vector2(1080, 1920)
var safe := Rect2(0, 0, 1080, 1920)
var low := Rect2(0, 0, 1080, 1920)
var column := Rect2(0, 0, 1080, 1920)
var lens := Rect2()
var info := Rect2(0, 0, 1080, 1920)
var actions := Rect2(0, 0, 1080, 1920)
var crease: Crease = Crease.NONE
## True when `info` and `actions` are separate halves.
var split := false
## True on the Duo's inner display.
var is_inner := false
## True on its outer one, which is short and wide for a phone.
var is_closed := false

var _sim := ""
var _seen_px := Vector2i.ZERO
var _seen_insets := Vector4(-1, -1, -1, -1)
var _ready_once := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _on_device() and OS.has_environment("PIU_SCREEN"):
		simulate(OS.get_environment("PIU_SCREEN"))
	_refresh()

## The size and the safe area can arrive on different frames when the phone is
## opened, closed or turned, so watch both instead of trusting size_changed.
func _process(_delta: float) -> void:
	_refresh()

func _on_device() -> bool:
	return OS.get_name() == "iOS" or OS.get_name() == "Android"

## Pixels per point.
func _scale(px: Vector2i) -> float:
	if _sim != "":
		return px.x / (SIM_SCREENS[_sim]["size"] as Vector2).x
	if _on_device():
		return maxf(1.0, DisplayServer.screen_get_scale())
	return 3.0

## Safe-area insets in pixels, as left, top, right, bottom.
func _insets(px: Vector2i, scale: float) -> Vector4:
	if _sim != "":
		return (SIM_SCREENS[_sim]["insets"] as Vector4) * scale
	if not _on_device():
		return Vector4.ZERO
	var r := DisplayServer.get_display_safe_area()
	if r.size.x <= 0 or r.size.y <= 0:
		return Vector4.ZERO
	return Vector4(
		clampf(r.position.x, 0.0, px.x * 0.25),
		clampf(r.position.y, 0.0, px.y * 0.25),
		clampf(px.x - r.end.x, 0.0, px.x * 0.25),
		clampf(px.y - r.end.y, 0.0, px.y * 0.25))

func _refresh() -> void:
	var root := get_tree().root
	var px := root.size
	if px.x <= 0 or px.y <= 0:
		return
	var scale := _scale(px)
	var ins := _insets(px, scale)
	if px == _seen_px and ins.is_equal_approx(_seen_insets):
		return
	_seen_px = px
	_seen_insets = ins

	var pt := Vector2(px) / scale
	var short_pt := minf(pt.x, pt.y)
	var aspect := maxf(pt.x, pt.y) / short_pt
	var tall_phone := aspect > TALL_PHONE_ASPECT

	# One viewport unit covers the same number of points on either Duo display.
	var short_units := BASE_SHORT_UNITS
	if not tall_phone:
		short_units = clampf(short_pt * UNITS_PER_PT, BASE_SHORT_UNITS, MAX_SHORT_UNITS)
	var units_per_px := short_units / minf(px.x, px.y)
	root.content_scale_size = Vector2i((Vector2(px) * units_per_px).round())
	view = root.get_visible_rect().size

	var u := ins * units_per_px
	safe = Rect2(u.x, u.y, view.x - u.x - u.z, view.y - u.y - u.w)

	is_closed = not tall_phone and short_pt < INNER_MIN_SHORT_PT
	low = safe
	column = safe
	lens = Rect2()
	if is_closed and view.y > view.x and u.z > 0.0 and u.x <= 0.0 and u.y <= 0.0:
		var top := CAMERA_PT * scale * units_per_px
		low = Rect2(0.0, top, view.x, safe.end.y - top)
		column = Rect2(u.z, 0.0, view.x - u.z * 2.0, safe.end.y)
		var eye := LENS_PT * scale * units_per_px
		lens = Rect2(view.x - eye, 0.0, eye, eye)

	var was_inner := is_inner
	is_inner = short_pt >= INNER_MIN_SHORT_PT and _is_phone()
	var wide := view.x > view.y
	crease = Crease.NONE
	if is_inner:
		crease = Crease.VERTICAL if wide else Crease.HORIZONTAL
	split = wide or is_inner
	_split_panes(wide, CREASE_PT * scale * units_per_px)

	_update_rotation(tall_phone)
	changed.emit()
	if _ready_once and was_inner != is_inner:
		display_switched.emit()
	_ready_once = true

func _split_panes(wide: bool, crease_units: float) -> void:
	info = safe
	actions = safe
	if not split:
		return
	# Only a crease needs a wide gutter.
	var gap := maxf(GAP, crease_units) if is_inner else 28.0
	# The crease is in the middle of the glass, which is not the middle of the
	# safe area when the camera column takes one side.
	var mid := view * 0.5 if is_inner else safe.get_center()
	if wide:
		info.size.x = mid.x - gap * 0.5 - safe.position.x
		actions.position.x = mid.x + gap * 0.5
		actions.size.x = safe.end.x - actions.position.x
	else:
		info.size.y = mid.y - gap * 0.5 - safe.position.y
		actions.position.y = mid.y + gap * 0.5
		actions.size.y = safe.end.y - actions.position.y

func _is_phone() -> bool:
	if _sim != "":
		return true
	return OS.get_name() == "iOS" and not OS.get_model_name().begins_with("iPad")

## The project allows every orientation, because an app that asks for portrait
## only is shrunk between black bars on the Duo's inner display. Ordinary
## iPhones stay upright, as the game has always been on them.
func _update_rotation(tall_phone: bool) -> void:
	if OS.get_name() != "iOS" or not _is_phone():
		return
	var want := DisplayServer.SCREEN_SENSOR
	if tall_phone and OS.get_model_name() != DUO_MODEL:
		want = DisplayServer.SCREEN_PORTRAIT
	if DisplayServer.screen_get_orientation() != want:
		DisplayServer.screen_set_orientation(want)

## Desktop only: take on the shape of one of SIM_SCREENS.
func simulate(screen: String, px_per_pt: float = 0.0) -> void:
	if not SIM_SCREENS.has(screen):
		push_warning("Unknown PIU_SCREEN '%s'. Use one of: %s" % [screen, ", ".join(SIM_SCREENS.keys())])
		return
	if px_per_pt <= 0.0:
		px_per_pt = float(OS.get_environment("PIU_SCREEN_SCALE")) if OS.has_environment("PIU_SCREEN_SCALE") else 1.0
	_sim = screen
	get_tree().root.size = Vector2i((SIM_SCREENS[screen]["size"] as Vector2) * px_per_pt)

func _unhandled_key_input(event: InputEvent) -> void:
	if _on_device() or not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		var names := SIM_SCREENS.keys()
		simulate(names[(names.find(_sim) + 1) % names.size()])
		get_viewport().set_input_as_handled()

## Put a control at a rect given in viewport units.
static func place(c: Control, r: Rect2) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = r.position
	c.size = r.size

## A rect of `size` centred in `pane`, shrunk to stay inside its margins.
static func centered(pane: Rect2, size: Vector2, margin: float = GAP) -> Rect2:
	var s := size.min(pane.size - Vector2(margin, margin) * 2.0)
	return Rect2(pane.get_center() - s * 0.5, s)
