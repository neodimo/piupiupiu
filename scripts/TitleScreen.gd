extends Node2D
## Title screen — the game runs as a softened demo behind the "piu piu piu"
## neon handwriting. Tap anywhere (except the settings button) to play.

var _logo_rest: Rect2
var _t := 0.0
var _play: Button
var _settings: Button
var _version: Label

func _ready() -> void:
	# spin up the background demo BEFORE it enters the tree so its _ready sees demo mode
	Main.demo_mode = true
	var demo: Node = load("res://scenes/Main.tscn").instantiate()
	add_child(demo)
	move_child(demo, 0)   # keep it underneath the blur + UI

	_play = Look.button(Glass.frost(200.0, Glass.MAIN), _start)
	$UI.add_child(_play)
	var arrow := Look.icon("play")
	_play.add_child(arrow)
	var words := Look.label("Tap to play", 60)
	_play.add_child(words)
	_play.resized.connect(func():
		ScreenLayout.place(arrow, Rect2(36.0, (_play.size.y - 92.0) * 0.5, 92.0, 92.0))
		ScreenLayout.place(words, Rect2(120.0, 0.0, _play.size.x - 156.0, _play.size.y)))
	_settings = Look.button(Glass.frost(200.0), _open_settings)
	_settings.tooltip_text = "Settings"
	$UI.add_child(_settings)
	var sliders := Look.icon("gear")
	_settings.add_child(sliders)
	Look.fill(sliders, 34.0)
	_version = Look.label("v%s" % ProjectSettings.get_setting("application/config/version"), 26, Color(Look.SOFT, 0.6), 700, HORIZONTAL_ALIGNMENT_RIGHT)
	$UI.add_child(_version)

	_layout()
	ScreenLayout.changed.connect(_layout)

## Logo above the buttons on an upright phone; otherwise logo in one half and
## buttons in the other, so an opened iPhone Duo's crease falls between them.
func _layout() -> void:
	const TALL := 168.0
	const GAP := 28.0
	const WIDTH := 520.0 + GAP + TALL
	var safe: Rect2 = ScreenLayout.safe
	var logo := safe
	var row: Rect2
	if ScreenLayout.split:
		logo = ScreenLayout.info
		row = ScreenLayout.centered(ScreenLayout.actions, Vector2(WIDTH, TALL))
	else:
		row = Rect2(safe.get_center().x - WIDTH * 0.5, safe.end.y - TALL - 130.0, WIDTH, TALL)
		logo.position.y += 60.0
		logo.size.y = row.position.y - 60.0 - logo.position.y
	_logo_rest = logo.grow_individual(-30.0, -13.0, -30.0, -13.0)
	ScreenLayout.place($UI/Logo, _logo_rest)
	$UI/Logo.pivot_offset = _logo_rest.size * 0.5
	ScreenLayout.place(_play, Rect2(row.position, Vector2(row.size.x - GAP - TALL, TALL)))
	ScreenLayout.place(_settings, Rect2(row.end.x - TALL, row.position.y, TALL, TALL))
	ScreenLayout.place(_version, Rect2(safe.end.x - 230.0, safe.end.y - 56.0, 190.0, 40.0))

## Animated logo: gentle bob + breathing pulse around wherever it was placed.
func _process(delta: float) -> void:
	_t += delta
	$UI/Logo.position.y = _logo_rest.position.y + 13.0 * (1.0 - cos(_t * TAU / 3.2)) - 13.0
	$UI/Logo.scale = Vector2.ONE * (0.985 - 0.015 * cos(_t * TAU / 2.2))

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
