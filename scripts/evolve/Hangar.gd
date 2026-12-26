extends Node2D
## Between Evolve runs: choose what to start with, how hard it should be, and
## spend Sparks on upgrades that last. Each of those shows up only once the player
## has something to do with it. The game plays itself behind the glass.

const ROW := 176.0
const EDGE := 24

var _ui: CanvasLayer
var _home: Control
var _shop: Control
var _wheel: Wheel
var _words: Control
var _name: Label
var _scene: Demo
var _extra: Control              # whether it can start a run, and what it combines with
var _depth: Label
var _depth_line: Label
var _less: Button
var _more: Button
var _depth_plate: Control
var _go: Button
var _open_shop: Button
var _leave: Button
var _wallet: Control
var _sparks: Label
var _heading: Label
var _scroll: ScrollContainer
var _list: GridContainer
var _rows := {}
var _back: Button
var _refund: Button
var _offer: Control
var _offer_plate: Control
var _offer_title: Label
var _offer_line: Label
var _fresh: Button
var _keep: Button

func _ready() -> void:
	Evolve.on = false
	Main.demo_mode = true
	var demo: Node = load("res://scenes/Main.tscn").instantiate()
	add_child(demo)
	move_child(demo, 0)
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var scrim := ColorRect.new()
	scrim.color = Color(Look.SCRIM, 0.68)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(scrim)
	_heading = Look.label("Evolve", Look.TITLE, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	_ui.add_child(_heading)
	_wallet = Look.box(Glass.frost(60.0, Glass.lit(Look.AMBER)))
	_ui.add_child(_wallet)
	var coin := Look.icon("spark", Look.AMBER.lightened(0.2))
	_wallet.add_child(coin)
	ScreenLayout.place(coin, Rect2(18, 12, 76, 76))
	_sparks = Look.label("0", 46, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	_wallet.add_child(_sparks)
	_build_home()
	_build_shop()
	_shop.visible = false
	_build_offer()
	_offer.visible = Evolve.ask
	_home.visible = not Evolve.ask
	_read(Evolve.starter)
	_refresh()
	_layout()
	ScreenLayout.changed.connect(_layout)

func _page() -> Control:
	var p := Look.box()
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(p)
	return p

func _build_home() -> void:
	_home = _page()
	_wheel = Wheel.new()
	_wheel.picked.connect(_on_picked)
	_home.add_child(_wheel)
	_words = Look.box(Glass.frost(Look.CARD))
	_home.add_child(_words)
	_name = Look.label("", 54)
	_extra = Look.box()
	_words.add_child(_name)
	_words.add_child(_extra)
	_depth_plate = Look.box(Glass.frost(Look.CARD))
	_home.add_child(_depth_plate)
	_depth = Look.label("", 52)
	_depth_line = Look.label("", 34, Look.SOFT)
	_depth_plate.add_child(_depth)
	_depth_plate.add_child(_depth_line)
	_less = _step("back", -1)
	_more = _step("next", 1)
	_go = Look.pill("Launch", "play", _launch, true)
	_open_shop = Look.pill("Upgrades", "up", _show_shop.bind(true))
	_leave = Look.pill("Title", "home", func(): get_tree().change_scene_to_file("res://scenes/TitleScreen.tscn"))
	for b: Button in [_go, _open_shop, _leave]:
		_home.add_child(b)

func _step(icon: String, by: int) -> Button:
	var b := Look.button(Glass.inset(60.0), func():
		Evolve.depth = clampi(Evolve.depth + by, 1, Evolve.depth_open)
		_refresh())
	var i := Look.icon(icon)
	b.add_child(i)
	Look.fill(i, 14.0)
	_depth_plate.add_child(b)
	return b

func _build_shop() -> void:
	_shop = _page()
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_shop.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, EDGE)
	margin.add_theme_constant_override("margin_bottom", 230)
	_scroll.add_child(margin)
	_list = GridContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("v_separation", 24)
	margin.add_child(_list)
	var held := false
	for id: String in Kit.HANGAR:
		if Evolve.opened >= Kit.HANGAR[id].at or Evolve.has(id) > 0:
			_list.add_child(_shop_row(id))
		else:
			held = true
	if held:
		var more := Look.label("More upgrades open as you play", 34, Look.SOFT)
		more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		more.custom_minimum_size = Vector2(0, 110)
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(more)
	_back = Look.pill("Back", "back", _show_shop.bind(false), true)
	_shop.add_child(_back)
	_refund = Look.pill("Refund", "restart", func():
		Evolve.refund()
		_refresh())
	_shop.add_child(_refund)

## For someone who played before abilities opened one by one.
func _build_offer() -> void:
	_offer = _page()
	_offer_plate = Look.box(Glass.frost(Look.PANEL))
	_offer.add_child(_offer_plate)
	_offer_title = Look.label("Evolve has a new start", 62)
	_offer_line = Look.label("It begins with 3 abilities and opens the rest as you play. Want to see it? What you have now is kept, and Settings brings it back.", Look.BODY, Look.SOFT)
	_offer_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offer_line.clip_text = true
	_offer_plate.add_child(_offer_title)
	_offer_plate.add_child(_offer_line)
	_fresh = Look.pill("Try the new start", "play", func():
		if Evolve.trade():
			Evolve.launch(), true)
	_keep = Look.pill("Keep everything open", "next", func():
		Evolve.ask = false
		Evolve.save()
		_offer.visible = false
		_home.visible = true)
	_offer.add_child(_fresh)
	_offer.add_child(_keep)

func _shop_row(id: String) -> Control:
	var info: Dictionary = Kit.HANGAR[id]
	var color: Color = info.color
	var card := Look.button(Glass.frost(Look.CARD, Glass.lit(color)), func():
		if Evolve.buy(id):
			Settings.buzz(25)
			_refresh())
	card.mouse_filter = Control.MOUSE_FILTER_PASS   # a drag on a card scrolls the list
	card.custom_minimum_size = Vector2(0, ROW)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tile := Look.box(Glass.tile(color))
	card.add_child(tile)
	var art := Look.icon(info.icon, Color.WHITE)
	tile.add_child(art)
	Look.fill(art, 4.0)
	var name := Look.label(info.name, 44, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	var line := Look.label(info.line, 32, Look.SOFT, 700, HORIZONTAL_ALIGNMENT_LEFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.clip_text = true
	line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	line.add_theme_constant_override("line_spacing", -4)
	var cost := Look.label("", 44, Look.INK, 700, HORIZONTAL_ALIGNMENT_RIGHT)
	var pips := Look.box()
	pips.draw.connect(func():
		var most: int = info.cost.size()
		for k in most:
			pips.draw_circle(Vector2(pips.size.x - 9.0 - (most - 1 - k) * 24.0, 9.0), 7.5, color.lightened(0.3) if k < Evolve.has(id) else Color(1, 1, 1, 0.3), true, -1.0, true))
	for c: Control in [name, line, cost, pips]:
		card.add_child(c)
	card.resized.connect(func():
		var s := card.size.y - 44.0
		var x := 22.0 + s + 24.0
		var right := 156.0
		var w := card.size.x - x - right - 34.0
		# Two lines at most: smaller letters before a cut sentence.
		var letters := 33
		var high := INF
		while high > 84.0 and letters > 24:
			letters -= 1
			high = Look.font().get_multiline_string_size(info.line, HORIZONTAL_ALIGNMENT_LEFT, w, letters).y
		high = minf(high, 84.0)
		line.add_theme_font_size_override("font_size", letters)
		var top := (card.size.y - 54.0 - high) * 0.5
		ScreenLayout.place(tile, Rect2(22, 22, s, s))
		ScreenLayout.place(name, Rect2(x, top, w + 20.0, 54))
		ScreenLayout.place(line, Rect2(x, top + 54.0, w, high))
		ScreenLayout.place(cost, Rect2(card.size.x - right - 34.0, card.size.y * 0.5 - 52.0, right, 56))
		ScreenLayout.place(pips, Rect2(card.size.x - right - 34.0, card.size.y * 0.5 + 24.0, right, 18)))
	_rows[id] = {"cost": cost, "pips": pips, "card": card}
	return card

func _on_picked(id: String) -> void:
	if id in Evolve.starters:
		Evolve.starter = id
		Evolve.save()
	_read(id)

## Show what an ability does and, in small pictures under it, whether it can start
## a run (the arrow lights up once it has been to level 5) and what it combines
## with, once the player has met that.
func _read(id: String) -> void:
	_wheel.chosen = id
	if _scene != null:
		_scene.queue_free()
	_scene = Demo.of(id if id != "" else "locked")
	_words.add_child(_scene)
	for c in _extra.get_children():
		c.free()
	if id == "":
		_name.text = ""
		(_words.get_child(0) as Glass).relight(Look.TUBE_VIOLET)
		_layout_words()
		return
	var open: bool = id in Evolve.starters
	var color: Color = Kit.ABILITIES[id].color
	_name.text = Kit.ABILITIES[id].name
	_name.add_theme_color_override("font_color", color.lightened(0.4))
	(_words.get_child(0) as Glass).relight(color)
	var dots := Pips.of(Kit.ABILITY_MAX if open else 0, Kit.ABILITY_MAX, color, 7.0)
	_extra.add_child(dots)
	_extra.add_child(Look.icon("play", Color(1, 1, 1, 1.0) if open else Color(1, 1, 1, 0.3)))
	var shut := Evolve.shut()
	for n: String in Kit.neighbours(id):
		if Evolve.can_fuse() and not shut.has(n):
			_extra.add_child(CardMenu.Mate.of(n, Kit.fusion_of(id, n) in Evolve.found))
	_layout_words()

func _refresh() -> void:
	_sparks.text = Look.commas(Evolve.sparks)
	_depth.text = "Difficulty %d" % Evolve.depth
	_depth_line.text = Kit.depth_line(Evolve.depth)
	Look.fit(_depth_line, maxf(_depth_plate.size.x - 300.0, 200.0), 34)
	_fade(_less, Evolve.depth > 1)
	_fade(_more, Evolve.depth < Evolve.depth_open)
	_fade(_refund, not Evolve.owned.is_empty())
	for id: String in _rows:
		var p := Evolve.price(id)
		var l: Label = _rows[id].cost
		l.text = "Full" if p == 0 else str(p)
		l.add_theme_color_override("font_color", Look.SOFT if p == 0 else Look.AMBER.lightened(0.35) if p <= Evolve.sparks else Color(Look.SOFT, 0.7))
		(_rows[id].pips as Control).queue_redraw()
	_layout_wallet()

func _fade(b: Button, on: bool) -> void:
	b.disabled = not on
	b.modulate.a = 1.0 if on else 0.35

func _show_shop(on: bool) -> void:
	_offer.visible = false
	_shop.visible = on
	_home.visible = not on
	_heading.text = "Upgrades" if on else "Evolve"
	_layout_wallet()

func _launch() -> void:
	Evolve.launch()

func _head() -> Rect2:
	var pane: Rect2 = ScreenLayout.info if ScreenLayout.view.x > ScreenLayout.view.y else ScreenLayout.safe
	return Rect2(pane.position.x + 40.0, pane.position.y + 26.0, pane.size.x - 80.0, 100.0)

func _layout_wallet() -> void:
	var head := _head()
	var w := Look.font().get_string_size(_sparks.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 132.0
	_wallet.visible = Evolve.shop and not _offer.visible
	ScreenLayout.place(_wallet, Rect2(head.end.x - w, head.position.y, w, 100.0))
	ScreenLayout.place(_sparks, Rect2(100.0, 0.0, w - 112.0, 100.0))
	Look.fit(_heading, head.size.x - w - 30.0, Look.TITLE)

## The wheel and its words in one half, the choices in the other. On an upright
## phone they follow one another down the screen.
func _layout() -> void:
	const GAP := 24.0
	const TALL := 128.0
	var head := _head()
	ScreenLayout.place(_heading, Rect2(head.position, Vector2(head.size.x * 0.6, 100.0)))
	_layout_wallet()
	var sideways: bool = ScreenLayout.view.x > ScreenLayout.view.y
	var top: Rect2 = ScreenLayout.info
	var act: Rect2
	# The difficulty and the upgrades take up room only once there is a choice.
	_depth_plate.visible = Evolve.depth_open > 1
	_open_shop.visible = Evolve.shop
	var plate := 176.0 + GAP if _depth_plate.visible else 0.0
	var rows := 2 if not sideways or not _open_shop.visible else 3
	var choices := plate + TALL * rows + GAP * (rows - 1)
	if ScreenLayout.split:
		act = ScreenLayout.centered(ScreenLayout.actions, Vector2(900, choices), 30.0)
	else:
		top = ScreenLayout.low
		act = Rect2(top.position.x + 40.0, top.end.y - 34.0 - choices, top.size.x - 80.0, choices)
		top.size.y = act.position.y - 20.0 - top.position.y
	top.position.y = head.end.y + 14.0
	top.size.y = (act.position.y - 20.0 if not ScreenLayout.split else ScreenLayout.info.end.y) - top.position.y
	# The words go under the ring where there is room, and inside it where not.
	const WORDS := 290.0
	var ring := minf(top.size.x - 40.0, top.size.y - WORDS - 16.0)
	if ScreenLayout.is_closed and not ScreenLayout.split:
		ring = minf(ring, 850.0)   # up to here it curves round the camera's corner
	var inside := ring < 600.0
	if inside:
		ring = minf(top.size.x - 20.0, top.size.y - 10.0)
	var spare := 0.0 if inside else (top.size.y - ring - WORDS - 16.0) * 0.4
	var wheel := Rect2(top.get_center().x - ring * 0.5, top.position.y + spare, ring, ring)
	ScreenLayout.place(_wheel, wheel)
	_words.get_child(0).visible = not inside
	if inside:
		ScreenLayout.place(_words, Rect2(wheel.get_center() - Vector2(ring * 0.29, WORDS * 0.5), Vector2(ring * 0.58, WORDS)))
	else:
		ScreenLayout.place(_words, Rect2(top.position.x + 40.0, wheel.end.y + 16.0, top.size.x - 80.0, WORDS))
	_layout_words()
	var tall := minf(TALL, (act.size.y - plate - GAP * (rows - 1)) / rows)
	ScreenLayout.place(_depth_plate, Rect2(act.position, Vector2(act.size.x, 176.0)))
	ScreenLayout.place(_less, Rect2(24, 34, 108, 108))
	ScreenLayout.place(_more, Rect2(act.size.x - 132.0, 34, 108, 108))
	ScreenLayout.place(_depth, Rect2(140, 26, act.size.x - 280.0, 68))
	ScreenLayout.place(_depth_line, Rect2(140, 94, act.size.x - 280.0, 52))
	Look.fit(_depth_line, act.size.x - 300.0, 34)
	var y := act.position.y + plate
	ScreenLayout.place(_go, Rect2(act.position.x, y, act.size.x, tall))
	y += tall + GAP
	if not _open_shop.visible:
		ScreenLayout.place(_leave, Rect2(act.position.x, y, act.size.x, tall))
	elif sideways:
		ScreenLayout.place(_open_shop, Rect2(act.position.x, y, act.size.x, tall))
		ScreenLayout.place(_leave, Rect2(act.position.x, y + tall + GAP, act.size.x, tall))
	else:
		var half := (act.size.x - GAP) * 0.5
		ScreenLayout.place(_open_shop, Rect2(act.position.x, y, half, tall))
		ScreenLayout.place(_leave, Rect2(act.position.x + half + GAP, y, half, tall))
	_layout_shop(head, sideways)
	_layout_offer()

func _layout_offer() -> void:
	const TALL := 136.0
	const HIGH := 460.0
	var plate: Rect2
	var list: Rect2
	if ScreenLayout.split:
		plate = ScreenLayout.centered(ScreenLayout.info, Vector2(860, HIGH))
		list = ScreenLayout.centered(ScreenLayout.actions, Vector2(760, TALL * 2.0 + 24.0))
	else:
		var all: Rect2 = ScreenLayout.centered(ScreenLayout.low, Vector2(960, HIGH + 40.0 + TALL * 2.0 + 24.0))
		plate = Rect2(all.position, Vector2(all.size.x, HIGH))
		list = Rect2(all.get_center().x - 380.0, plate.end.y + 40.0, 760.0, TALL * 2.0 + 24.0)
	ScreenLayout.place(_offer_plate, plate)
	Look.fit(_offer_title, plate.size.x - 80.0, 62)
	ScreenLayout.place(_offer_title, Rect2(40.0, 40.0, plate.size.x - 80.0, 90.0))
	ScreenLayout.place(_offer_line, Rect2(50.0, 140.0, plate.size.x - 100.0, plate.size.y - 180.0))
	ScreenLayout.place(_fresh, Rect2(list.position, Vector2(list.size.x, TALL)))
	ScreenLayout.place(_keep, Rect2(list.position + Vector2(0, TALL + 24.0), Vector2(list.size.x, TALL)))

func _layout_words() -> void:
	var area := _words.size
	if area.x <= 60.0:
		return
	var kids := _extra.get_children()
	const M := 62.0
	if _words.get_child(0).visible:   # beside each other, like the cards
		var side := clampf(area.x * 0.36, 230.0, 330.0)
		ScreenLayout.place(_scene, Rect2(22.0, 22.0, area.x - side - 44.0, area.y - 44.0))
		var x := area.x - side + 6.0
		Look.fit(_name, side - 30.0, 50)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ScreenLayout.place(_name, Rect2(x, 40.0, side - 30.0, 64.0))
		ScreenLayout.place(_extra, Rect2(x, 116.0, side - 30.0, 150.0))
		if not kids.is_empty():
			ScreenLayout.place(kids[0], Rect2(8.0, 0.0, (kids[0] as Pips).wide(), 46.0))
			ScreenLayout.place(kids[1], Rect2((kids[0] as Pips).wide() + 22.0, 0.0, 46.0, 46.0))
		for k in range(2, kids.size()):
			ScreenLayout.place(kids[k], Rect2((k - 2) * (M + 40.0) - 6.0, 72.0, M + 34.0, M))
	else:   # one above the other, inside the ring
		Look.fit(_name, area.x - 40.0, 46)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ScreenLayout.place(_name, Rect2(20.0, 0.0, area.x - 40.0, 56.0))
		ScreenLayout.place(_scene, Rect2(0.0, 60.0, area.x, 150.0))
		var wide := 150.0 + (M * 0.8 + 30.0) * maxi(0, kids.size() - 2)
		ScreenLayout.place(_extra, Rect2((area.x - wide) * 0.5, 224.0, wide, 56.0))
		if not kids.is_empty():
			ScreenLayout.place(kids[0], Rect2(0.0, 4.0, (kids[0] as Pips).wide(), 44.0))
			ScreenLayout.place(kids[1], Rect2((kids[0] as Pips).wide() + 10.0, 4.0, 42.0, 42.0))
		for k in range(2, kids.size()):
			ScreenLayout.place(kids[k], Rect2(150.0 + (k - 2) * (M * 0.8 + 30.0), 0.0, M * 0.8 + 28.0, M * 0.8))

func _layout_shop(head: Rect2, sideways: bool) -> void:
	var safe: Rect2 = ScreenLayout.safe
	_list.columns = 2 if sideways else 1
	var area := Rect2(safe.position.x + 16.0, head.end.y + 10.0, safe.size.x - 32.0, ScreenLayout.view.y - head.end.y - 10.0)
	if ScreenLayout.is_closed and not sideways:   # the whole width, starting just under the camera
		var y := maxf(area.position.y, ScreenLayout.lens.end.y)
		area = Rect2(16.0, y, ScreenLayout.view.x - 32.0, ScreenLayout.view.y - y)
	if sideways:
		# The two columns meet either side of the middle of the glass.
		var mid: float = (ScreenLayout.info.end.x + ScreenLayout.actions.position.x) * 0.5
		var reach := minf(mid - safe.position.x, safe.end.x - mid) - 16.0
		area.position.x = mid - reach
		area.size.x = reach * 2.0
		_list.add_theme_constant_override("h_separation", int(ScreenLayout.actions.position.x - ScreenLayout.info.end.x) + 20)
	ScreenLayout.place(_scroll, area)
	var foot: Rect2 = ScreenLayout.actions if ScreenLayout.split else ScreenLayout.low
	var w := minf(foot.size.x - 60.0, 1000.0)
	var y := safe.end.y - 146.0
	ScreenLayout.place(_back, Rect2(foot.get_center().x - w * 0.5, y, (w - 24.0) * 0.5, 124.0))
	ScreenLayout.place(_refund, Rect2(foot.get_center().x + 12.0, y, (w - 24.0) * 0.5, 124.0))
