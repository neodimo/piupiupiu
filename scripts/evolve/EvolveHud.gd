class_name EvolveHud
extends Control
## What an Evolve run adds to the display: the build as a short row of icons, the
## sector, and big short messages. Icons only, because this is read at a glance.

const ICON := 58.0
const GAP := 12.0

var run: EvolveRun
var _plate: Control
var _row: Control
var _sector: Label
var _title: Label
var _line: Label
var _tween: Tween
var _told: Array = []            # messages that wait for a quiet moment
var _now: Array = []             # the one of those on show, if any
var _since := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = Look.box(Glass.frost(44.0, Glass.between(Look.TUBE_PINK, Look.TUBE_VIOLET, {"rim_w": 3.0, "halo": 0.35})))
	add_child(_plate)
	_row = Look.box()
	add_child(_row)
	_sector = Look.label("", 34, Color(Look.INK, 0.9), 700, HORIZONTAL_ALIGNMENT_RIGHT)
	_sector.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.16, 0.8))
	_sector.add_theme_constant_override("outline_size", 10)
	add_child(_sector)
	_title = Look.label("", 92)
	_line = Look.label("", 40, Look.SOFT)
	for l: Label in [_title, _line]:
		l.modulate.a = 0.0
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.16, 0.85))
		l.add_theme_constant_override("outline_size", 16)
		add_child(l)
	ScreenLayout.changed.connect(_layout)
	_layout()

func _layout() -> void:
	var b := Hud.button_rect()
	var safe: Rect2 = ScreenLayout.safe
	ScreenLayout.place(_row, Rect2(safe.position.x + 56.0, b.end.y + 28.0, 560.0, ICON))
	ScreenLayout.place(_sector, Rect2(b.end.x - 330.0, b.end.y + 26.0, 330.0, 50.0))
	var pane: Rect2 = ScreenLayout.info
	var top := maxf(b.end.y + 150.0, pane.position.y + 40.0)
	ScreenLayout.place(_title, Rect2(pane.position.x, top, pane.size.x, 116.0))
	ScreenLayout.place(_line, Rect2(pane.position.x, top + 118.0, pane.size.x, 56.0))

## Draw the build again: abilities, then cores. A fusion shows both its halves.
func refresh() -> void:
	for c in _row.get_children():
		c.queue_free()
	var x := 0.0
	for id in run.build.slots():
		var fused: bool = Kit.FUSIONS.has(id)
		var parts: Array = Kit.FUSIONS[id].of if fused else [id]
		for k in parts.size():
			_icon(parts[k], x + k * 34.0, Kit.info(id).color, 0 if fused else run.build.level(id))
		x += ICON + GAP + (34.0 if fused else 0.0)
	x += 10.0
	for id in run.build.cores():
		_icon(id, x, Look.INK, 0)
		x += ICON * 0.8 + 6.0
	_plate.visible = x > 20.0
	ScreenLayout.place(_plate, Rect2(_row.position - Vector2(22.0, 10.0), Vector2(x + 30.0, ICON + 32.0)))
	if run.director != null:
		_sector.text = "Sector %d" % run.director.sector

func _icon(id: String, x: float, color: Color, level: int) -> void:
	var core: bool = Kit.CORES.has(id)
	var s := ICON * (0.72 if core else 1.0)
	var i := Look.icon(Kit.info(id).icon, color.lightened(0.35))
	_row.add_child(i)
	ScreenLayout.place(i, Rect2(x, (ICON - s) * 0.5, s, s))
	if level > 0:
		i.draw.connect(func():
			for k in Kit.ABILITY_MAX:
				i.draw_circle(Vector2(s * 0.5 + (k - 2) * 10.0, s + 8.0), 3.6, Color(1, 1, 1, 1.0 if k < level else 0.25), true, -1.0, true))

## Take the message away at once, when a menu is about to cover it. One that had
## no time to be read comes back later.
func hush() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if not _now.is_empty() and Time.get_ticks_msec() - _since < 1500:
		_told.push_front(_now)
	_now = []
	_title.modulate.a = 0.0
	_line.modulate.a = 0.0

## Something to read rather than to react to: it waits its turn.
func tell(title: String, line: String, color: Color) -> void:
	_told.append([title, line, color])
	resume()

func resume() -> void:
	if _tween != null or _told.is_empty() or run.cards.visible:
		return
	var next: Array = _told.pop_front()
	toast(next[0], next[1], next[2], 2.2)
	_now = next

func toast(title: String, line: String, color: Color, hold := 1.5) -> void:
	hush()
	_since = Time.get_ticks_msec()
	_title.text = title
	_line.text = line
	_title.add_theme_color_override("font_color", color.lightened(0.35))
	Look.fit(_title, _title.size.x - 40.0, 92)
	Look.fit(_line, _line.size.x - 40.0, 40)
	_tween = create_tween()
	_tween.tween_property(_title, "modulate:a", 1.0, 0.12)
	_tween.parallel().tween_property(_line, "modulate:a", 1.0, 0.2)
	_tween.tween_interval(hold)
	_tween.tween_property(_title, "modulate:a", 0.0, 0.4)
	_tween.parallel().tween_property(_line, "modulate:a", 0.0, 0.4)
	_tween.tween_callback(func():
		_tween = null
		_now = []
		resume())
