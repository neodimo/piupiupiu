class_name CardMenu
extends CanvasLayer
## The level-up screen of an Evolve run: a few cards, and a button to swap them for
## others. Nothing on it has to be read. Each card plays a scene of what it does
## (Demo.gd), shows how far it has come in dots, and has the picture that stands
## for it on the display during play. If it could combine with something on the
## ship, that is beside it, and shines once it is ready. The cards lie on one sheet
## of frosted glass, with the game soft behind it.

signal chosen(id: String)
signal swapped

const CARD := 292.0
const GAP := 20.0
## Glass around the cards.
const EDGE := 26.0
## A card never gets lower than this while the display is in view beside it.
const LOW := 190.0
const SWAP := 108.0
## Taps are ignored for this long, so a thumb still steering picks nothing.
const GUARD := 0.35
const INSET := 20.0

const REPAIR := {"name": "Repair", "icon": "heart", "color": Color("9dffc6")}
const SPARKS := {"name": "Sparks", "icon": "spark", "color": Color("ffd15c")}

var _panel: ColorRect
var _sheet: Control
var _swap: Button
var _swap_dots: Pips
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
	_panel.add_child(_sheet)
	_swap = Look.button(Glass.inset(200.0), func():
		if _awake():
			swapped.emit())
	_panel.add_child(_swap)
	var dice := Look.icon("dice")
	_swap.add_child(dice)
	_swap_dots = Pips.of(1, 1, Look.INK, 10.0)
	_swap.add_child(_swap_dots)
	_swap.resized.connect(func():
		var s := _swap.size.y - 24.0
		var x := (_swap.size.x - s - 26.0 - _swap_dots.wide()) * 0.5
		ScreenLayout.place(dice, Rect2(x, 12.0, s, s))
		ScreenLayout.place(_swap_dots, Rect2(x + s + 26.0, 0.0, _swap_dots.wide(), _swap.size.y)))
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
	_swap.visible = swaps > 0
	_swap_dots.have = swaps
	_swap_dots.most = maxi(swaps, 1)
	_swap.resized.emit()
	_opened = Time.get_ticks_msec()
	visible = true
	if Main.instance != null:
		Main.instance.dim(Look.DIM)
	get_tree().paused = true
	_layout()

func done() -> void:
	visible = false
	if Main.instance != null:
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
		back = Glass.solid(Look.PANEL - EDGE, Color(Look.deep(color, 0.20), 0.60), Color(Look.deep(color, 0.09), 0.50), Color(color.lightened(0.7), 1.0), 0.3, 0.15)
	var card := Look.button(back, func():
		if _awake():
			chosen.emit(id))
	card.set_meta("id", id)
	card.accessibility_name = info.name
	card.accessibility_description = "" if id in ["repair", "sparks"] else Kit.says(id, next)
	var plain := id in ["repair", "sparks"]
	var scene := Demo.of(id, 0 if plain or fusion else next - 1, 1 if plain or fusion else next)
	card.add_child(scene)
	var art := Look.icon("fusion" if fusion else info.icon, Color.WHITE)
	card.add_child(art)
	var title := Look.label(info.name, 46, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	card.add_child(title)
	var dots: Pips = null
	if not plain and not fusion:
		dots = Pips.of(next - 1, build.most(id), color)
		dots.adding = next
		dots.follow = scene
		card.add_child(dots)
	var mates: Array[Control] = []
	for mate in _mates(id, build):
		var ready := build.level(mate) >= Kit.FUSE_AT and next >= Kit.FUSE_AT
		mates.append(Mate.of(mate, ready))
		card.add_child(mates[-1])
	card.resized.connect(_layout_card.bind(card, scene, art, title, dots, mates))
	_panel.add_child(card)
	_cards.append(card)

## What on the ship this could still combine with, once the player has met that.
func _mates(id: String, build: Build) -> Array:
	if not build.fuses or not Kit.ABILITIES.has(id) or build.fusion_with(id) != "":
		return []
	return Kit.neighbours(id).filter(func(n: String): return build.level(n) > 0 and build.fusion_with(n) == "")

## A partner beside a card's own picture: a link, and what it leads to. Dim while
## either is too low, and bright and beating once this card would make it ready.
class Mate extends Control:
	var ready_now := false
	var _icon: TextureRect
	var _tint: Color

	static func of(id: String, is_ready: bool) -> Mate:
		var m := Mate.new()
		m.ready_now = is_ready
		m._tint = Kit.info(id).color
		m._icon = Look.icon(Kit.info(id).icon, Color(m._tint.lightened(0.7), 1.0 if is_ready else 0.6))
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.add_child(m._icon)
		return m

	func _process(_delta: float) -> void:
		if ready_now:
			queue_redraw()

	func _draw() -> void:
		var s := size.y
		ScreenLayout.place(_icon, Rect2(size.x - s, 0.0, s, s))
		var a := 0.45
		if ready_now:
			a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
			draw_arc(Vector2(size.x - s * 0.5, s * 0.5), s * 0.56, 0.0, TAU, 32, Color(_tint.lightened(0.4), a), 4.0, true)
		# a plus sign
		var c := Vector2((size.x - s) * 0.5, s * 0.5)
		for way: Vector2 in [Vector2(9, 0), Vector2(0, 9)]:
			draw_line(c - way, c + way, Color(1, 1, 1, a), 5.0, true)

func _layout() -> void:
	var count := _cards.size()
	if count == 0:
		return
	var foot := SWAP + GAP if _swap.visible else 0.0
	var gaps := GAP * (count - 1) + foot + EDGE * 2.0
	var corner := Hud.button_rect()
	var low: Rect2 = ScreenLayout.low
	if _in_row():
		_layout_row(count, foot, corner, low)
		return
	# One sheet, clear of the display above it and over the progress bar.
	var pane: Rect2 = ScreenLayout.actions if ScreenLayout.split else low
	var above := maxf(pane.position.y + 16.0, corner.end.y + 130.0)
	var below := minf(pane.end.y - 16.0, low.end.y - 122.0)
	var tall := minf(CARD, (below - above - gaps) / count)
	var room := tall >= LOW
	if not room:   # a short pane: the display makes way
		above = pane.position.y + 16.0
		below = pane.end.y - 16.0
		tall = minf(CARD, (below - above - gaps) / count)
	if Main.instance != null:
		Main.instance.show_display(room)
	var w := minf(1000.0, pane.size.x - 40.0)
	var x := pane.get_center().x - w * 0.5
	if ScreenLayout.split and ScreenLayout.view.x > ScreenLayout.view.y:
		# Sideways it hugs the thumb's edge, in line with the corner button.
		x = maxf(minf(corner.end.x, pane.end.x - 16.0) - w, pane.position.x + 16.0)
		w = minf(corner.end.x, pane.end.x - 16.0) - x
	var used := tall * count + gaps
	var y := above + maxf(below - above - used, 0.0) * 0.5
	ScreenLayout.place(_sheet, Rect2(x, y, w, used))
	x += EDGE
	y += EDGE
	w -= EDGE * 2.0
	for i in count:
		ScreenLayout.place(_cards[i], Rect2(x, y, w, tall))
		y += tall + GAP
	var wide := minf(320.0, w)
	ScreenLayout.place(_swap, Rect2(x + (w - wide) * 0.5, y, wide, SWAP))

## The folded iPhone Duo on its side is low but wide, with no crease: there the
## cards stand next to each other under the display, instead of in one half.
func _in_row() -> bool:
	return ScreenLayout.is_closed and ScreenLayout.view.x > ScreenLayout.view.y

const _WORDS := 236.0            # under the scene of a standing card

func _layout_row(count: int, foot: float, corner: Rect2, low: Rect2) -> void:
	if Main.instance != null:
		Main.instance.show_display(true)
	var above := corner.end.y + 126.0
	var below := low.end.y - 122.0
	var most := low.size.x - 68.0
	var wide := minf((most - EDGE * 2.0 - GAP * (count - 1)) / count, 560.0)
	# The scenes want to be half as wide again as they are high.
	var tall := minf((wide - INSET * 2.0) / 1.5 + INSET + _WORDS, below - above - foot - EDGE * 2.0)
	var sheet := Vector2(wide * count + GAP * (count - 1) + EDGE * 2.0, tall + foot + EDGE * 2.0)
	var at := Vector2(low.get_center().x - sheet.x * 0.5, above + (below - above - sheet.y) * 0.5)
	ScreenLayout.place(_sheet, Rect2(at, sheet))
	at += Vector2(EDGE, EDGE)
	for i in count:
		ScreenLayout.place(_cards[i], Rect2(at + Vector2(i * (wide + GAP), 0.0), Vector2(wide, tall)))
	ScreenLayout.place(_swap, Rect2(low.get_center().x - 160.0, at.y + tall + GAP, 320.0, SWAP))

## The scene takes the left of the card and as much of it as it can. The picture,
## its partners, the name and the dots stand beside it, or under it on a card that
## stands in a row.
func _layout_card(card: Button, scene: Demo, art: Control, title: Label, dots: Pips, mates: Array[Control]) -> void:
	if card.size.y > 300.0 and _in_row():
		var top := card.size.y - _WORDS
		ScreenLayout.place(scene, Rect2(INSET, INSET, card.size.x - INSET * 2.0, top - INSET))
		ScreenLayout.place(art, Rect2(INSET + 6.0, top + 14.0, 96.0, 96.0))
		for k in mates.size():
			ScreenLayout.place(mates[k], Rect2(INSET + 106.0 + k * 104.0, top + 28.0, 102.0, 70.0))
		Look.fit(title, card.size.x - INSET * 2.0 - 20.0, 52)
		ScreenLayout.place(title, Rect2(INSET + 12.0, top + 112.0, card.size.x - INSET * 2.0 - 20.0, 62.0))
		if dots != null:
			ScreenLayout.place(dots, Rect2(INSET + 14.0, top + 178.0, dots.wide(), 34.0))
		return
	var side := clampf(card.size.x * 0.36, 250.0, 340.0)
	var high := card.size.y - INSET * 2.0
	ScreenLayout.place(scene, Rect2(INSET, INSET, card.size.x - side - INSET * 2.0, high))
	var x := card.size.x - side + 8.0
	var w := side - 34.0
	var s := minf(high * 0.44, 96.0)
	var lines := s + 60.0 + (34.0 if dots != null else 0.0)
	var y := (card.size.y - lines) * 0.5
	ScreenLayout.place(art, Rect2(x - 4.0, y, s, s))
	var m := s * 0.72
	for k in mates.size():
		ScreenLayout.place(mates[k], Rect2(x + s + k * (m + 34.0), y + (s - m) * 0.5, m + 32.0, m))
	Look.fit(title, w, 46)
	ScreenLayout.place(title, Rect2(x, y + s, w, 60.0))
	if dots != null:
		ScreenLayout.place(dots, Rect2(x + 2.0, y + s + 60.0, dots.wide(), 34.0))
