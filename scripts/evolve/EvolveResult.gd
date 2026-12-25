class_name EvolveResult
extends CanvasLayer
## The end of an Evolve run: how far it went, what it brought home, and the way
## back in.

var _panel: ColorRect
var _plate: Control
var _title: Label
var _score: Label
var _best: Label
var _pay: Label
var _news: Label
var _buttons: Array[Button] = []

func _ready() -> void:
	layer = 5
	visible = false
	_panel = ColorRect.new()
	_panel.color = Color.TRANSPARENT
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	_plate = Look.box(Glass.frost(Look.PANEL))
	_panel.add_child(_plate)
	_title = Look.label("", 58, Look.SOFT)
	_score = Look.label("", 116)
	_best = Look.label("", 40, Look.SOFT)
	_pay = Look.label("", 50, Look.AMBER.lightened(0.4))
	_news = Look.label("", 38, Look.BLUE.lightened(0.45))
	for l: Label in [_title, _score, _best, _pay, _news]:
		_plate.add_child(l)
	for item: Array in [["Fly again", "play", _again], ["Hangar", "up", _hangar], ["Title", "home", _home]]:
		var b := Look.pill(item[0], item[1], item[2], _buttons.is_empty())
		_panel.add_child(b)
		_buttons.append(b)
	ScreenLayout.changed.connect(_layout)

func show_run(run: EvolveRun, score: int, record: bool) -> void:
	_title.text = "Depth %d, sector %d" % [Evolve.depth, run.director.sector]
	_score.text = Look.commas(score)
	_best.text = "New best!" if record else "Best  %s" % Look.commas(Evolve.best_score)
	_pay.text = "+%d Sparks" % run.earned
	_news.text = "\n".join(run.news.slice(0, 3))
	visible = true
	Main.instance.dim(Look.DIM)
	_layout()
	# A thumb that was steering must not press a button that appears under it.
	for b in _buttons:
		b.disabled = true
	await get_tree().create_timer(0.7).timeout
	for b in _buttons:
		b.disabled = false

func _layout() -> void:
	const GAP := 24.0
	const TALL := 136.0
	var lines := _news.text.count("\n") + 1 if _news.text != "" else 0
	var high := 470.0 + 50.0 * lines
	var body := TALL * 3 + GAP * 2
	var head: Rect2
	var list: Rect2
	if ScreenLayout.split:
		head = ScreenLayout.centered(ScreenLayout.info, Vector2(860, high))
		list = ScreenLayout.centered(ScreenLayout.actions, Vector2(620, body))
	else:
		var all: Rect2 = ScreenLayout.centered(ScreenLayout.safe, Vector2(860, high + 40.0 + body))
		head = Rect2(all.position, Vector2(all.size.x, high))
		list = Rect2(all.get_center().x - 310.0, all.position.y + high + 40.0, 620.0, body)
	ScreenLayout.place(_plate, head)
	var w := head.size.x
	ScreenLayout.place(_title, Rect2(0, 38, w, 76))
	ScreenLayout.place(_score, Rect2(0, 112, w, 146))
	ScreenLayout.place(_best, Rect2(0, 262, w, 56))
	ScreenLayout.place(_pay, Rect2(0, 346, w, 70))
	ScreenLayout.place(_news, Rect2(0, 424, w, 50.0 * lines))
	var tall := (list.size.y - GAP * 2) / 3
	for i in 3:
		ScreenLayout.place(_buttons[i], Rect2(list.position + Vector2(0, i * (tall + GAP)), Vector2(list.size.x, tall)))

func _again() -> void:
	get_tree().reload_current_scene()

func _hangar() -> void:
	get_tree().change_scene_to_file("res://scenes/Hangar.tscn")

func _home() -> void:
	get_tree().change_scene_to_file("res://scenes/TitleScreen.tscn")
