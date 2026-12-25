class_name CardMenu
extends CanvasLayer
## The level-up screen of an Evolve run: three or four cards, and a button to
## swap them for others. Everything a choice needs is on its card: what it does,
## whether it is new, and what it could fuse with.

signal chosen(id: String)
signal swapped

const CARD := 252.0
const GAP := 24.0
const HEADER := 200.0
const SWAP := 116.0
## Taps are ignored for this long, so a thumb still steering picks nothing.
const GUARD := 0.35

const REPAIR := {"name": "Repair", "icon": "heart", "color": Color("9dffc6"), "line": "Take back one hit your ship has lost"}
const SPARKS := {"name": "Sparks", "icon": "spark", "color": Color("ffd15c"), "line": "6 Sparks to spend on upgrades after the run"}

var _panel: ColorRect
var _plate: Control
var _title: Label
var _hint: Label
var _swap: Button
var _swap_text: Label
var _cards: Array[Button] = []
var _opened := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	visible = false
	_panel = ColorRect.new()
	_panel.color = Look.SCRIM
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_plate = Look.box(Glass.frost(Look.PANEL))
	_panel.add_child(_plate)
	_title = Look.label("", Look.TITLE)
	_plate.add_child(_title)
	_hint = Look.label("", 40, Look.SOFT)
	_plate.add_child(_hint)
	_swap = Look.button(Glass.frost(200.0), func():
		if _awake():
			swapped.emit())
	_panel.add_child(_swap)
	_swap_text = Look.label("", 42)
	_swap.add_child(_swap_text)
	Look.fill(_swap_text)
	ScreenLayout.changed.connect(_layout)

func _awake() -> bool:
	return Time.get_ticks_msec() - _opened >= int(GUARD * 1000.0)

func present(offers: Array[String], build: Build, swaps: int) -> void:
	for c in _cards:
		_panel.remove_child(c)
		c.queue_free()
	_cards.clear()
	for id in offers:
		_add(id, build)
	_title.text = "Level up" if GameSession.level > 0 else "Head start"
	_hint.text = "Two of your abilities can combine" if not build.ready_fusions().is_empty() else "Choose one for your ship"
	_swap.visible = swaps > 0
	_swap_text.text = "Show other cards (%d left)" % swaps
	_opened = Time.get_ticks_msec()
	visible = true
	get_tree().paused = true
	_layout()

func done() -> void:
	visible = false
	get_tree().paused = false

func _add(id: String, build: Build) -> void:
	var info := REPAIR if id == "repair" else SPARKS if id == "sparks" else Kit.info(id)
	var fusion: bool = Kit.FUSIONS.has(id)
	var color: Color = info.color
	var next := build.level(id) + 1
	var gold := {"tint": Color(color.darkened(0.35), 0.62), "rim": Color(color.lightened(0.5), 1.0)}
	var card := Look.button(Glass.frost(Look.CARD, gold if fusion else {}), func():
		if _awake():
			chosen.emit(id))
	card.set_meta("id", id)
	var tile := Look.box(Glass.solid(Look.TILE, Color(color, 0.34), Color(color, 0.10), Color(color.lightened(0.3), 0.75)))
	card.add_child(tile)
	var art: Array[Control] = []
	for part: String in (info.of if fusion else [id]):
		var i := Look.icon(Kit.info(part).icon if fusion else info.icon, color.lightened(0.35))
		tile.add_child(i)
		art.append(i)
	var name := Look.label(info.name, 50, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	var tag_text := "Fusion" if fusion else "" if id in ["repair", "sparks"] else "New" if next == 1 else "Level %d" % next
	var tag := Look.label(tag_text, 34, color.lightened(0.45), 700, HORIZONTAL_ALIGNMENT_RIGHT)
	var line := Look.label(info.line if id in ["repair", "sparks"] else Kit.says(id, next), Look.BODY, Look.SOFT, 700, HORIZONTAL_ALIGNMENT_LEFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.clip_text = true
	line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	line.add_theme_constant_override("line_spacing", -4)
	var mix := Look.label(_mix(id, build), 32, color.lightened(0.45), 700, HORIZONTAL_ALIGNMENT_LEFT)
	mix.clip_text = true
	for l: Label in [name, tag, line, mix]:
		card.add_child(l)
	card.resized.connect(_layout_card.bind(card, tile, art, name, tag, line, mix))
	_panel.add_child(card)
	_cards.append(card)

## What this could combine with, if the ship has it and the player has met
## fusions. Otherwise nothing: one thing to read is enough.
func _mix(id: String, build: Build) -> String:
	if Kit.FUSIONS.has(id):
		return "%s and %s become one" % [Kit.info(Kit.FUSIONS[id].of[0]).name, Kit.info(Kit.FUSIONS[id].of[1]).name]
	if not build.fuses or not Kit.ABILITIES.has(id) or build.fusion_with(id) != "":
		return ""
	var mine := Kit.neighbours(id).filter(func(n: String): return build.level(n) > 0 and build.fusion_with(n) == "")
	var names := " or ".join(mine.map(func(n: String): return Kit.info(n).name))
	if mine.is_empty():
		return ""
	if build.level(id) + 1 >= Kit.FUSE_AT and mine.any(func(n: String): return build.level(n) >= Kit.FUSE_AT):
		return "Ready to combine with %s after this" % names
	return "Combines with %s once both are level %d" % [names, Kit.FUSE_AT] if mine.size() == 1 else "Combines with %s at level %d" % [names, Kit.FUSE_AT]

func _layout() -> void:
	var count := _cards.size()
	if count == 0:
		return
	var foot := SWAP + GAP
	var body := CARD * count + GAP * (count - 1) + foot
	var head: Rect2
	var list: Rect2
	if ScreenLayout.split:
		head = ScreenLayout.centered(ScreenLayout.info, Vector2(620, HEADER))
		list = ScreenLayout.centered(ScreenLayout.actions, Vector2(940, body), 26.0)
	else:
		var all: Rect2 = ScreenLayout.centered(ScreenLayout.safe, Vector2(960, HEADER + 36.0 + body))
		head = Rect2(all.get_center().x - 310.0, all.position.y, 620.0, HEADER)
		list = Rect2(all.position + Vector2(0, HEADER + 36.0), Vector2(all.size.x, all.size.y - HEADER - 36.0))
	ScreenLayout.place(_plate, head)
	ScreenLayout.place(_title, Rect2(0.0, 10.0, head.size.x, 120.0))
	ScreenLayout.place(_hint, Rect2(0.0, 132.0, head.size.x, 52.0))
	var tall := (list.size.y - foot - GAP * (count - 1)) / count
	for i in count:
		ScreenLayout.place(_cards[i], Rect2(list.position + Vector2(0, i * (tall + GAP)), Vector2(list.size.x, tall)))
	var w := minf(560.0, list.size.x)
	ScreenLayout.place(_swap, Rect2(list.get_center().x - w * 0.5, list.end.y - SWAP, w, SWAP))

func _layout_card(card: Button, tile: Control, art: Array[Control], name: Label, tag: Label, line: Label, mix: Label) -> void:
	var s := minf(card.size.y - 52.0, card.size.x * 0.24)
	var x := 26.0 + s + 28.0
	var w := card.size.x - x - 30.0
	ScreenLayout.place(tile, Rect2(26.0, (card.size.y - s) * 0.5, s, s))
	for k in art.size():
		var part := s * (0.66 if art.size() > 1 else 1.0)
		ScreenLayout.place(art[k], Rect2((s - part) * k, (s - part) * k, part, part))
	# Short cards drop the smallest line first, then set the words smaller.
	var size := Look.BODY
	var show_mix := mix.text != ""
	var high := 0.0
	while true:
		high = Look.font().get_multiline_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, w, size).y
		if 66.0 + high + (44.0 if show_mix else 0.0) <= card.size.y - 24.0:
			break
		if show_mix and size <= 34:
			show_mix = false
		elif size <= 26:
			break
		else:
			size -= 1
	line.add_theme_font_size_override("font_size", size)
	mix.visible = show_mix
	Look.fit(mix, w, 32)
	var top := (card.size.y - 66.0 - high - (44.0 if show_mix else 0.0)) * 0.5
	var tag_w := Look.font().get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 8.0
	ScreenLayout.place(name, Rect2(x, top - 2.0, w - tag_w, 64.0))
	ScreenLayout.place(tag, Rect2(x + w - tag_w, top, tag_w, 60.0))
	ScreenLayout.place(line, Rect2(x, top + 64.0, w, high))
	ScreenLayout.place(mix, Rect2(x, top + 66.0 + high, w, 42.0))
