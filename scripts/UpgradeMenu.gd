extends CanvasLayer
class_name UpgradeMenu
## Level-up pause and upgrade selection. Built in code to remain independent of
## the game HUD; it processes while the gameplay tree is paused.

signal chosen(kind: String)

const UPGRADES := [
	{"kind":"drone", "name":"Orbit Drone", "detail":"A neon satellite joins your firing pattern", "color":Look.VIOLET},
	{"kind":"drone_swarm", "name":"Drone Swarm", "detail":"Deploy two more orbiting attack drones", "color":Look.VIOLET},
	{"kind":"spread", "name":"Twin Laser", "detail":"Add another forward laser to every volley", "color":Look.BLUE},
	{"kind":"pierce", "name":"Phase Pierce", "detail":"Lasers punch through one additional enemy", "color":Look.BLUE},
	{"kind":"overcharge", "name":"Overcharge", "detail":"15% faster auto-fire", "color":Look.AMBER},
	{"kind":"echo", "name":"Echo Twin", "detail":"A mirror ship fights on the far side of the arena", "color":Look.PINK},
	{"kind":"amplify", "name":"Amplifier Core", "detail":"Increase every laser's damage", "color":Look.AMBER},
]

const CARD_HEIGHT := 246.0
const GAP := 28.0
const HEADER := 220.0

var _panel: ColorRect
var _plate: Control
var _title: Label
var _hint: Label
var _cards: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	_panel = ColorRect.new()
	_panel.color = Look.SCRIM
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_plate = Look.box(Glass.frost(Look.PANEL))
	_panel.add_child(_plate)
	_title = Look.label("", Look.TITLE)
	_plate.add_child(_title)
	_hint = Look.label("Choose one mutation", 42, Look.SOFT)
	_plate.add_child(_hint)
	for upgrade in _draw_choices():
		_add_card(upgrade)
	visible = false
	_layout()
	ScreenLayout.changed.connect(_layout)

## Heading and cards share one column on an upright phone; otherwise the cards
## take the half nearest the thumbs, clear of the iPhone Duo's crease.
func _layout() -> void:
	var count := _cards.size()
	var body := CARD_HEIGHT * count + GAP * (count - 1)
	var head: Rect2
	var list: Rect2
	if ScreenLayout.split:
		head = ScreenLayout.centered(ScreenLayout.info, Vector2(620, HEADER))
		list = ScreenLayout.centered(ScreenLayout.actions, Vector2(940, body))
	else:
		var all: Rect2 = ScreenLayout.centered(ScreenLayout.safe, Vector2(940, HEADER + 40.0 + body))
		head = Rect2(all.get_center().x - 310.0, all.position.y, 620.0, HEADER)
		list = Rect2(all.position + Vector2(0, HEADER + 40.0), Vector2(all.size.x, body))
	ScreenLayout.place(_plate, head)
	ScreenLayout.place(_title, Rect2(0.0, 14.0, head.size.x, 124.0))
	ScreenLayout.place(_hint, Rect2(0.0, 134.0, head.size.x, 58.0))
	var tall := (list.size.y - GAP * (count - 1)) / count
	for i in count:
		ScreenLayout.place(_cards[i], Rect2(list.position + Vector2(0, i * (tall + GAP)), Vector2(list.size.x, tall)))

func _draw_choices() -> Array:
	var pool := UPGRADES.duplicate()
	pool.shuffle()
	return [pool[0], pool[1], pool[2]]

func _add_card(upgrade: Dictionary) -> void:
	var color: Color = upgrade["color"]
	var card := Look.button(Glass.frost(Look.CARD), _choose.bind(upgrade["kind"]))
	card.tooltip_text = upgrade["detail"]
	var tile := Look.box(Glass.solid(Look.TILE, Color(color, 0.34), Color(color, 0.10), Color(color.lightened(0.3), 0.75)))
	card.add_child(tile)
	var art := Look.icon(upgrade["kind"], color.lightened(0.35))
	tile.add_child(art)
	Look.fill(art)
	var name := Look.label(upgrade["name"], 50, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	card.add_child(name)
	var detail := Look.label(upgrade["detail"], Look.BODY, Look.SOFT, 700, HORIZONTAL_ALIGNMENT_LEFT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.clip_text = true   # otherwise a label keeps the height it had when it was narrow
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	detail.add_theme_constant_override("line_spacing", -4)
	card.add_child(detail)
	card.resized.connect(_layout_card.bind(card, tile, name, detail))
	_panel.add_child(card)
	_cards.append(card)

func _layout_card(card: Button, tile: Control, name: Label, detail: Label) -> void:
	var s := card.size.y - 56.0
	var x := 28.0 + s + 32.0
	var w := card.size.x - x - 30.0
	# The words sit in the middle of the card, whether they take one line or two.
	var lines := Look.font().get_multiline_string_size(detail.text, HORIZONTAL_ALIGNMENT_LEFT, w, Look.BODY).y
	var top := (card.size.y - 62.0 - lines) * 0.5
	ScreenLayout.place(tile, Rect2(28.0, 28.0, s, s))
	ScreenLayout.place(name, Rect2(x, top - 2.0, w, 62.0))
	ScreenLayout.place(detail, Rect2(x, top + 62.0, w, lines))

func present(level: int) -> void:
	_title.text = "Level %d" % level
	visible = true
	get_tree().paused = true

func _choose(kind: String) -> void:
	visible = false
	get_tree().paused = false
	chosen.emit(kind)
