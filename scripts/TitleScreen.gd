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
	_settings = Look.button(Glass.frost(200.0), _open_settings)
	_settings.tooltip_text = "Settings"
	$UI.add_child(_settings)
	var sliders := Look.icon("gear")
	_settings.add_child(sliders)
	Look.fill(sliders, 26.0)
	_version = Look.label("v%s" % ProjectSettings.get_setting("application/config/version"), 27, Color(Look.SOFT, 0.85), 700, HORIZONTAL_ALIGNMENT_RIGHT)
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

## The logo is as large as the screen allows. It stands above the buttons on an
## upright phone; otherwise it has one half and they have the other, so an opened
## iPhone Duo's crease falls between them.
##
## Its three lines step down to the right, so on the folded Duo the first one ends
## well short of the camera's corner and the logo can have the whole width.
func _layout() -> void:
	const TALL := 168.0
	const GAP := 28.0
	const HIGH := TALL * 2.0 + GAP
	var view: Vector2 = ScreenLayout.view
	var safe: Rect2 = ScreenLayout.low
	var gear := Hud.button_rect()
	var logo: Rect2
	var box: Rect2
	if ScreenLayout.is_closed and ScreenLayout.split:
		box = Rect2(safe.end.x - 38.0 - 640.0, safe.get_center().y - HIGH * 0.5, 640.0, HIGH)
		logo = Rect2(40.0, 30.0, box.position.x - 80.0, view.y - 60.0)
	elif ScreenLayout.split:
		logo = ScreenLayout.info.grow(-34.0)
		box = ScreenLayout.centered(ScreenLayout.actions, Vector2(860.0, HIGH))
	elif ScreenLayout.is_closed:
		gear.position = Vector2(view.x - 38.0 - gear.size.x, safe.end.y - 14.0 - gear.size.y)
		var wide := minf(1040.0, view.x - 76.0)
		box = Rect2((view.x - wide) * 0.5, gear.position.y - 30.0 - HIGH, wide, HIGH)
		logo = Rect2(32.0, 40.0, view.x - 64.0, box.position.y - 70.0)
	else:
		var wide := minf(900.0, safe.size.x - 100.0)
		box = Rect2(safe.get_center().x - wide * 0.5, safe.end.y - HIGH - 130.0, wide, HIGH)
		logo = Rect2(30.0, gear.end.y - 40.0, view.x - 60.0, box.position.y - 40.0 - gear.end.y)
	_place_logo(logo)
	for i in 2:
		ScreenLayout.place(_modes[i], Rect2(box.position + Vector2(0, i * (TALL + GAP)), Vector2(box.size.x, TALL)))
	ScreenLayout.place(_settings, gear)
	var corner := Vector2(gear.position.x - 30.0, gear.get_center().y + 20.0) if gear.position.y > view.y * 0.5 else safe.end - Vector2(40.0, 16.0)
	ScreenLayout.place(_version, Rect2(corner - Vector2(190.0, 40.0), Vector2(190.0, 40.0)))

## Fit the handwriting itself into `pane`, not the empty edge of its picture.
func _place_logo(pane: Rect2) -> void:
	const INK := Rect2(26.0, 34.0, 703.0, 656.0)   # where the letters are in logo.png
	var art: Vector2 = ($UI/Logo as TextureRect).texture.get_size()
	var s := minf(pane.size.x / INK.size.x, pane.size.y / INK.size.y)
	_logo_rest = Rect2(pane.get_center() - INK.get_center() * s, art * s)
	ScreenLayout.place($UI/Logo, _logo_rest)
	$UI/Logo.pivot_offset = INK.get_center() * s

## Animated logo: gentle bob + breathing pulse around wherever it was placed.
func _process(delta: float) -> void:
	_t += delta
	$UI/Logo.position.y = _logo_rest.position.y + 13.0 * (1.0 - cos(_t * TAU / 3.2)) - 13.0
	$UI/Logo.scale = Vector2.ONE * (0.985 - 0.015 * cos(_t * TAU / 2.2))

func _open_settings() -> void:
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Settings.tscn")

## The opening comes before anything there is to choose.
func _evolve() -> void:
	if not Evolve.taught:
		Evolve.launch()
	else:
		get_tree().change_scene_to_file("res://scenes/Hangar.tscn")

func _start() -> void:
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
