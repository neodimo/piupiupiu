extends Node
## Foldable-display tracker (autoload). iPhone Duo has two screens with the
## SAME aspect ratio: a 5.4" outer display (1398x2034) and a 7.6" inner folding
## display (1878x2670). Because the aspect matches, the logical viewport is the
## same either way — the only reliable signal is physical pixel width. Anything
## whose short edge is >= OPEN_MIN_PX is treated as "unfolded" (Duo open; iPads
## get the same big-screen treatment for free).
##
## Emits `fold_changed(open)` when the device is folded/unfolded mid-session.
## Desktop testing: env PIU_DUO=1 starts unfolded; press F to fold/unfold.

signal fold_changed(open: bool)

const OPEN_MIN_PX := 1600

var is_open: bool = false
## True once this session has ever been unfolded; decides whether the hinge
## HUD is worth showing on the closed (outer) display.
var seen_open: bool = false
var _force: int = -1   # -1 auto, 0 closed, 1 open (desktop simulation)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_environment("PIU_DUO"):
		_force = 1 if OS.get_environment("PIU_DUO") != "0" else 0
	get_tree().root.size_changed.connect(_refresh)
	is_open = _compute_open()
	seen_open = is_open

func _compute_open() -> bool:
	if not Settings.duo_mode:
		return false
	if _force >= 0:
		return _force == 1
	var s := DisplayServer.window_get_size()
	return mini(s.x, s.y) >= OPEN_MIN_PX

func _refresh() -> void:
	var now := _compute_open()
	if now == is_open:
		return
	is_open = now
	if now:
		seen_open = true
	fold_changed.emit(now)

## Re-evaluate after the Settings toggle changes.
func settings_changed() -> void:
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if OS.get_name() == "iOS" or OS.get_name() == "Android":
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		_force = 0 if is_open else 1
		_refresh()
		get_viewport().set_input_as_handled()
