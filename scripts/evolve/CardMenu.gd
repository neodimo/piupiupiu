class_name CardMenu
extends CanvasLayer
## The level-up screen of an Evolve run: three or four cards, and a button to
## swap them for others. Everything a choice needs is on its card: what it does,
## whether it is new, and what it could fuse with. All of it lies on one sheet of
## frosted glass, with the game soft behind it.

signal chosen(id: String)
signal swapped

const CARD := 264.0
const GAP := 20.0
const HEADER := 118.0
## Glass around the cards.
const EDGE := 26.0
## A card never gets lower than this while the display is in view beside it.
const LOW := 190.0
const SWAP := 108.0
## Taps are ignored for this long, so a thumb still steering picks nothing.
const GUARD := 0.35

const REPAIR := {"name": "Repair", "icon": "heart", "color": Color("9dffc6"), "line": "Take back one hit your ship has lost"}
const SPARKS := {"name": "Sparks", "icon": "spark", "color": Color("ffd15c"), "line": "6 Sparks to spend on upgrades after the run"}

var _panel: ColorRect
var _sheet: Control
var _aside: Control   # behind the title when it has a pane of its own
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
	_panel.color = Color.TRANSPARENT   # the arena itself goes dark, see Main.dim
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_sheet = Look.box(Glass.frost(Look.PANEL))
	_aside = Look.box(Glass.frost(Look.PANEL))
	_panel.add_child(_sheet)
	_panel.add_child(_aside)
	_title = Look.label("", 84)
	_hint = Look.label("", 42)
	for l: Label in [_title, _hint]:
		l.clip_text = true   # or it would not get smaller than its largest words
		_panel.add_child(l)
	_swap = Look.button(Glass.inset(200.0), func():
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
	Main.instance.dim(Look.DIM)
	get_tree().paused = true
	_layout()

func done() -> void:
	visible = false
	Main.instance.dim(0.0)
	Main.instance.show_display(true)
	get_tree().paused = false

func _add(id: String, build: Build) -> void:
	var info := REPAIR if id == "repair" else SPARKS if id == "sparks" else Kit.info(id)
	var fusion: bool = Kit.FUSIONS.has(id)
	var color: Color = info.color
	var next := build.level(id) + 1
	var back := Glass.inset(Look.PANEL - EDGE, color)
	if fusion:   # the rare one: filled with its colour
		back = Glass.solid(Look.PANEL - EDGE, Look.deep(color, 0.20), Look.deep(color, 0.09), Color(color.lightened(0.7), 1.0), 0.3, 0.15)
	var card := Look.button(back, func():
		if _awake():
			chosen.emit(id))
	card.set_meta("id", id)
	var tile := Look.box(Glass.tile(color))
	card.add_child(tile)
	var art: Array[Control] = []
	for part: String in (info.of if fusion else [id]):
		var i := Look.icon(Kit.info(part).icon if fusion else info.icon, Color.WHITE)
		tile.add_child(i)
		art.append(i)
	var name := Look.label(info.name, 50, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	var tag_text := "Fusion" if fusion else "" if id in ["repair", "sparks"] else "New" if next == 1 else "Level %d" % next
	var tag := Look.label(tag_text, 34, Color(0.05, 0.02, 0.13))
	if tag_text != "":
		tag.add_child(Glass.solid(30.0, color.lightened(0.72), color.lightened(0.45), Color(1, 1, 1, 0.9), 0.0, 0.12))
	var line := Look.label(info.line if id in ["repair", "sparks"] else Kit.says(id, next), Look.BODY, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.clip_text = true
	line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	line.add_theme_constant_override("line_spacing", -4)
	var mix := Look.label(_mix(id, build), 32, color.lightened(0.65), 700, HORIZONTAL_ALIGNMENT_LEFT)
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
	var foot := SWAP + GAP if _swap.visible else 0.0
	var gaps := GAP * (count - 1) + foot + EDGE * 2.0
	var corner := Hud.button_rect()
	var low: Rect2 = ScreenLayout.low
	# One sheet, clear of the display above it and over the progress bar.
	var pane: Rect2 = ScreenLayout.actions if ScreenLayout.split else low
	var above := maxf(pane.position.y + 16.0, corner.end.y + 104.0)
	var below := minf(pane.end.y - 16.0, low.end.y - 122.0)
	var beside := ScreenLayout.split and (below - above - HEADER - gaps) / count < LOW
	var tall := minf(CARD, (below - above - gaps - (0.0 if beside else HEADER)) / count)
	var room := tall >= LOW
	if not room:   # a short pane: the display makes way
		above = pane.position.y + 16.0
		below = pane.end.y - 16.0
		beside = ScreenLayout.split and (below - above - HEADER - gaps) / count < LOW
		tall = minf(CARD, (below - above - gaps - (0.0 if beside else HEADER)) / count)
	Main.instance.show_display(room)
	var w := minf(1040.0, pane.size.x - 40.0)
	var x := pane.get_center().x - w * 0.5
	if ScreenLayout.split and ScreenLayout.view.x > ScreenLayout.view.y:
		# Sideways it hugs the thumb's edge, in line with the corner button.
		x = maxf(minf(corner.end.x, pane.end.x - 16.0) - w, pane.position.x + 16.0)
		w = minf(corner.end.x, pane.end.x - 16.0) - x
	var used := tall * count + gaps + (0.0 if beside else HEADER)
	var y := above + maxf(below - above - used, 0.0) * 0.5
	ScreenLayout.place(_sheet, Rect2(x, y, w, used))
	x += EDGE
	y += EDGE
	w -= EDGE * 2.0
	_aside.visible = beside
	if beside:
		var words := Look.font().get_string_size(_hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
		var side: Rect2 = ScreenLayout.centered(ScreenLayout.info, Vector2(maxf(words + 110.0, 520.0), 236.0), 20.0)
		ScreenLayout.place(_aside, side)
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Look.fit(_title, side.size.x - 60.0, 84)
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Look.fit(_hint, side.size.x - 50.0, 42)
		ScreenLayout.place(_title, Rect2(side.position.x, side.position.y + 28.0, side.size.x, 110.0))
		ScreenLayout.place(_hint, Rect2(side.position.x, side.position.y + 144.0, side.size.x, 56.0))
	else:
		# A narrow sheet sets both smaller, the title first.
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		Look.fit(_hint, w * 0.55 - 20.0, 42)
		var says := Look.font().get_string_size(_hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _hint.get_theme_font_size("font_size")).x + 12.0
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Look.fit(_title, w - says - 72.0, 84)
		ScreenLayout.place(_title, Rect2(x + 16.0, y - 10.0, w - says - 66.0, 110.0))
		ScreenLayout.place(_hint, Rect2(x + w - says - 18.0, y + 20.0, says, 60.0))
		y += HEADER
	for i in count:
		ScreenLayout.place(_cards[i], Rect2(x, y, w, tall))
		y += tall + GAP
	var wide := minf(620.0, w)
	ScreenLayout.place(_swap, Rect2(x + (w - wide) * 0.5, y, wide, SWAP))

## Where a card shows what it gives, clear of its words.
static func art_rect(card: Vector2) -> Rect2:
	return Rect2(18.0, 18.0, maxf(card.y - 36.0, minf(card.x * 0.32, (card.y - 36.0) * 1.35)), card.y - 36.0)

func _layout_card(card: Button, tile: Control, art: Array[Control], name: Label, tag: Label, line: Label, mix: Label) -> void:
	var box := art_rect(card.size)
	var x := box.end.x + 28.0
	var w := card.size.x - x - 28.0
	ScreenLayout.place(tile, box)
	var s := box.size.y * 0.90
	var from := (box.size - Vector2(s, s)) * 0.5
	for k in art.size():
		var part := s * (0.66 if art.size() > 1 else 1.0)
		ScreenLayout.place(art[k], Rect2(from + Vector2(s - part, s - part) * k, Vector2(part, part)))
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
	var tag_w := Look.font().get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 44.0 if tag.text != "" else 0.0
	Look.fit(name, w - tag_w - 16.0, 50)
	ScreenLayout.place(name, Rect2(x, top - 2.0, w - tag_w - 10.0, 64.0))
	ScreenLayout.place(tag, Rect2(x + w - tag_w, top + 6.0, tag_w, 50.0))
	ScreenLayout.place(line, Rect2(x, top + 64.0, w, high))
	ScreenLayout.place(mix, Rect2(x, top + 66.0 + high, w, 42.0))
