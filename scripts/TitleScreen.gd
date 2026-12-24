extends Node2D
## Title screen — the game runs as an unfocused blurred demo behind an animated
## "piu piu piu" neon logo. Tap anywhere (except the settings button) to play.

var _logo_rest: Rect2
var _t := 0.0

func _ready() -> void:
	# spin up the background demo BEFORE it enters the tree so its _ready sees demo mode
	Main.demo_mode = true
	var demo: Node = load("res://scenes/Main.tscn").instantiate()
	add_child(demo)
	move_child(demo, 0)   # keep it underneath the blur + UI

	$UI/Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	_layout()
	ScreenLayout.changed.connect(_layout)

	var tap_label: Label = $UI/Tap
	var t := create_tween().set_loops()
	t.tween_property(tap_label, "modulate:a", 0.25, 0.9)
	t.tween_property(tap_label, "modulate:a", 1.0, 0.9)

	$UI/SettingsBtn.pressed.connect(_open_settings)

## Logo above the buttons on an upright phone; otherwise logo in one half and
## buttons in the other, so an opened iPhone Duo's crease falls between them.
func _layout() -> void:
	var safe: Rect2 = ScreenLayout.safe
	var logo := safe
	var tap := safe
	if ScreenLayout.split:
		logo = ScreenLayout.info
		tap = Rect2(ScreenLayout.centered(ScreenLayout.actions, Vector2(440, 290)))
	else:
		tap = Rect2(safe.get_center().x - 220.0, safe.end.y - 329.0, 440.0, 290.0)
		logo.position.y += 13.0
		logo.size.y = minf(1440.0, tap.position.y - 20.0 - logo.position.y)
	_logo_rest = logo.grow_individual(-40.0, 0.0, -40.0, 0.0)
	ScreenLayout.place($UI/Logo, _logo_rest)
	$UI/Logo.pivot_offset = _logo_rest.size * 0.5
	ScreenLayout.place($UI/Tap, Rect2(tap.position, Vector2(tap.size.x, 90.0)))
	ScreenLayout.place($UI/SettingsBtn, Rect2(tap.position + Vector2(40.0, 200.0), Vector2(tap.size.x - 80.0, 90.0)))
	ScreenLayout.place($UI/Version, Rect2(safe.end.x - 220.0, safe.end.y - 56.0, 188.0, 44.0))

## Animated logo: gentle bob + breathing pulse around wherever it was placed.
func _process(delta: float) -> void:
	_t += delta
	$UI/Logo.position.y = _logo_rest.position.y + 13.0 * (1.0 - cos(_t * TAU / 3.2))
	$UI/Logo.scale = Vector2.ONE * (1.025 - 0.025 * cos(_t * TAU / 2.2))

func _open_settings() -> void:
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Settings.tscn")

func _unhandled_input(event: InputEvent) -> void:
	var go := false
	if event is InputEventScreenTouch and event.pressed:
		go = true
	elif event is InputEventMouseButton and event.pressed:
		go = true
	elif event is InputEventKey and event.pressed:
		go = true
	if go:
		_start()

func _start() -> void:
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
