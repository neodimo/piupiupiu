class_name EvolveResult
extends CanvasLayer
## The end of an Evolve run: how far it went, what it brought home, and the way
## back in.

var _panel: ColorRect
var _plate: Control
var _dots: Control               # how far it went
var _score: Label
var _best: Label
var _pay: Label
var _coin: TextureRect
var _news: Control               # pictures of what is new
var _run: EvolveRun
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
	_dots = Look.box()
	_dots.draw.connect(func():
		if _run != null:
			EvolveHud.Track.paint(_dots, _run.director.sector, clampf(_run.director.clock / Director.LENGTH, 0.0, 1.0)))
	_plate.add_child(_dots)
	_score = Look.label("", 116)
	_best = Look.label("", 40, Look.SOFT)
	_pay = Look.label("", 50, Look.AMBER.lightened(0.4))
	_coin = Look.icon("spark", Look.AMBER.lightened(0.3))
	_plate.add_child(_coin)
	_news = Look.box()
	_plate.add_child(_news)
	for l: Label in [_score, _best, _pay]:
		_plate.add_child(l)
	for item: Array in [["Fly again", "play", _again], ["Hangar", "up", _hangar], ["Title", "home", _home]]:
		var b := Look.pill(item[0], item[1], item[2], _buttons.is_empty())
		_panel.add_child(b)
		_buttons.append(b)
	ScreenLayout.changed.connect(_layout)

func show_run(run: EvolveRun, score: int, record: bool) -> void:
	_run = run
	_score.text = Look.commas(score)
	_best.text = "New best!" if record else "Best  %s" % Look.commas(Evolve.best_score)
	# Sparks stay out of it until there is something to buy with them.
	_pay.text = "+%d" % run.earned if Evolve.shop else ""
	_buttons[1].visible = Evolve.shop
	if run.shop_opened:
		_beckon(_buttons[1])
	var seen: Array[String] = []
	for id in run.news:
		_picture("fusion", Kit.FUSIONS[id].color, false)
	for icon in run.opened:
		if not icon in seen:
			seen.append(icon)
			_picture(icon, _tone_of(icon), true)
	visible = true
	if Main.instance != null:
		Main.instance.dim(Look.DIM)
	_layout()
	# A thumb that was steering must not press a button that appears under it.
	for b in _buttons:
		b.disabled = true
	await get_tree().create_timer(0.7).timeout
	for b in _buttons:
		b.disabled = false

func _tone_of(icon: String) -> Color:
	for id: String in Kit.ABILITIES.keys() + Kit.CORES.keys():
		if Kit.info(id).icon == icon:
			return Kit.info(id).color
	return Look.VIOLET

## One thing that is new, in a ring of light. What has just been unlocked still
## has its open padlock on it.
func _picture(icon: String, color: Color, unlocked: bool) -> void:
	var box := Look.box()
	var i := Look.icon(icon, color.lightened(0.6))
	box.add_child(i)
	Look.fill(i, 16.0)
	box.draw.connect(func():
		var c := box.size * 0.5
		box.draw_circle(c, c.x, Color(color, 0.22), true, -1.0, true)
		box.draw_arc(c, c.x - 2.0, 0.0, TAU, 40, color.lightened(0.3), 4.0, true)
		if unlocked:
			var p := Vector2(box.size.x - 14.0, box.size.y - 14.0)
			box.draw_circle(p, 24.0, Color(0.04, 0.01, 0.12), true, -1.0, true)
			box.draw_rect(Rect2(p + Vector2(-11, -2), Vector2(22, 16)), Color.WHITE)
			box.draw_arc(p + Vector2(0, -7), 8.0, PI, TAU, 12, Color.WHITE, 4.0, true))
	_news.add_child(box)

## A button that asks to be pressed, the first time there is something behind it.
func _beckon(b: Button) -> void:
	var t := b.create_tween().set_loops(8)
	t.tween_property(b, "scale", Vector2(1.05, 1.05), 0.35).set_trans(Tween.TRANS_SINE)
	t.tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)

func _layout() -> void:
	const GAP := 24.0
	const TALL := 136.0
	var fresh := _news.get_child_count()
	var pay := 84.0 if _pay.text != "" else 0.0
	var high := 396.0 + pay + (150.0 if fresh > 0 else 0.0)
	var shown := _buttons.filter(func(b: Button): return b.visible)
	var body := TALL * shown.size() + GAP * (shown.size() - 1)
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
	ScreenLayout.place(_dots, Rect2(w * 0.5 - 210.0, 44, 420.0, 90))
	ScreenLayout.place(_score, Rect2(0, 142, w, 146))
	ScreenLayout.place(_best, Rect2(0, 290, w, 56))
	var wide := Look.font().get_string_size(_pay.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
	_coin.visible = _pay.text != ""
	ScreenLayout.place(_coin, Rect2((w - wide) * 0.5 - 50.0, 362, 72, 72))
	ScreenLayout.place(_pay, Rect2((w - wide) * 0.5 + 26.0, 362, wide + 4.0, 70))
	for k in fresh:
		ScreenLayout.place(_news.get_child(k), Rect2(w * 0.5 + (k - (fresh - 1) * 0.5) * 142.0 - 58.0, 0, 116, 116))
	ScreenLayout.place(_news, Rect2(0, 366.0 + pay, w, 116))
	var tall := (list.size.y - GAP * (shown.size() - 1)) / shown.size()
	for i in shown.size():
		ScreenLayout.place(shown[i], Rect2(list.position + Vector2(0, i * (tall + GAP)), Vector2(list.size.x, tall)))

func _again() -> void:
	get_tree().reload_current_scene()

func _hangar() -> void:
	get_tree().change_scene_to_file("res://scenes/Hangar.tscn")

func _home() -> void:
	get_tree().change_scene_to_file("res://scenes/TitleScreen.tscn")
