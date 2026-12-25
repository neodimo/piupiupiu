extends Node2D
## Title screen — the game runs as a softened demo behind the "piu piu piu"
## neon handwriting. Two ways to play: Arcade, the tight score chase, and Evolve,
## where the ship keeps growing.

var _logo_rest: Rect2
var _t := 0.0
var _modes: Array[Button] = []
var _settings: Button
var _version: Label

func _ready() -> void:
	Evolve.on = false
	# spin up the background demo BEFORE it enters the tree so its _ready sees demo mode
	Main.demo_mode = true
	var demo: Node = load("res://scenes/Main.tscn").instantiate()
	add_child(demo)
	move_child(demo, 0)   # keep it underneath the blur + UI

	var arcade := "Best  %s" % Look.commas(GameSession.high_score) if GameSession.high_score > 0 else "Pure score, one life"
	var evolve := "Best  %s" % Look.commas(Evolve.best_score) if Evolve.best_score > 0 else "Pick upgrades as you fly"
	_mode("Arcade", arcade, "play", Glass.MAIN_BLUE, _start)
	_mode("Evolve", evolve, "fusion", Glass.MAIN, _evolve)
	_settings = Look.button(Glass.frost(200.0, Glass.between(Look.TUBE_VIOLET, Look.TUBE_BLUE)), _open_settings)
	_settings.tooltip_text = "Settings"
	$UI.add_child(_settings)
	var sliders := Look.icon("gear")
	_settings.add_child(sliders)
	Look.fill(sliders, 26.0)
	_version = Look.label("v%s" % ProjectSettings.get_setting("application/config/version"), 26, Color(Look.SOFT, 0.6), 700, HORIZONTAL_ALIGNMENT_RIGHT)
	$UI.add_child(_version)

	_layout()
	ScreenLayout.changed.connect(_layout)

func _mode(caption: String, line: String, icon: String, look: Dictionary, action: Callable) -> void:
	var b := Look.button(Glass.frost(200.0, look), action)
	$UI.add_child(b)
	var i := Look.icon(icon)
	var name := Look.label(caption, 60, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	var words := Look.label(line, 32, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	for c: Control in [i, name, words]:
		b.add_child(c)
	b.resized.connect(func():
		var s := b.size
		Look.fit(words, s.x - 210.0, 32)
		ScreenLayout.place(i, Rect2(40.0, (s.y - 96.0) * 0.5, 96.0, 96.0))
		ScreenLayout.place(name, Rect2(160.0, s.y * 0.5 - 68.0, s.x - 200.0, 76.0))
		ScreenLayout.place(words, Rect2(160.0, s.y * 0.5 + 8.0, s.x - 200.0, 46.0)))
	_modes.append(b)

## Logo above the buttons on an upright phone; otherwise logo in one half and
## buttons in the other, so an opened iPhone Duo's crease falls between them.
func _layout() -> void:
	const TALL := 168.0
	const GAP := 28.0
	const WIDTH := 780.0
	const HIGH := TALL * 2.0 + GAP
	var safe: Rect2 = ScreenLayout.safe
	var logo := safe
	var box: Rect2
	if ScreenLayout.split:
		logo = ScreenLayout.info
		box = ScreenLayout.centered(ScreenLayout.actions, Vector2(WIDTH, HIGH))
	else:
		box = Rect2(safe.get_center().x - WIDTH * 0.5, safe.end.y - HIGH - 110.0, WIDTH, HIGH)
		logo.position.y += 60.0
		logo.size.y = box.position.y - 40.0 - logo.position.y
	_logo_rest = logo.grow_individual(-30.0, -13.0, -30.0, -13.0)
	ScreenLayout.place($UI/Logo, _logo_rest)
	$UI/Logo.pivot_offset = _logo_rest.size * 0.5
	for i in 2:
		ScreenLayout.place(_modes[i], Rect2(box.position + Vector2(0, i * (TALL + GAP)), Vector2(box.size.x, TALL)))
	ScreenLayout.place(_settings, Hud.button_rect())
	ScreenLayout.place(_version, Rect2(safe.end.x - 230.0, safe.end.y - 56.0, 190.0, 40.0))

## Animated logo: gentle bob + breathing pulse around wherever it was placed.
func _process(delta: float) -> void:
	_t += delta
	$UI/Logo.position.y = _logo_rest.position.y + 13.0 * (1.0 - cos(_t * TAU / 3.2)) - 13.0
	$UI/Logo.scale = Vector2.ONE * (0.985 - 0.015 * cos(_t * TAU / 2.2))

func _open_settings() -> void:
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Settings.tscn")

## The first run comes before anything there is to read or choose.
func _evolve() -> void:
	if Evolve.runs == 0:
		Evolve.launch()
	else:
		get_tree().change_scene_to_file("res://scenes/Hangar.tscn")

func _start() -> void:
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
