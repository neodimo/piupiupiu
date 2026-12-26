class_name EvolveHud
extends Control
## What an Evolve run adds to the display, all of it pictures: the build as a row
## of icons that light up when their ability acts, the sectors as dots, a small
## scene for something newly opened, and light round the edges as a warning.

const ICON := 76.0
const GAP := 16.0
const PRESENT := 3.6             # seconds a scene stays up

var run: EvolveRun
var _plate: Control
var _row: Control
var _icons := {}                 # ability or core -> its icon
var _flares := {}                # and until when it flares, in milliseconds
var _track: Track
var _title: Label
var _tween: Tween
var _edge: Edge
var _stage: Control              # the panel a new thing is shown on
var _waiting: Array = []
var _asleep := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge = Edge.new()
	add_child(_edge)
	_plate = Look.box(Glass.frost(52.0))
	add_child(_plate)
	_row = Look.box()
	add_child(_row)
	_track = Track.new()
	_track.add_child(Glass.frost(60.0))
	_track.pad = 24.0
	_track.director = run.director
	add_child(_track)
	_title = Look.label("", 92)
	_title.modulate.a = 0.0
	_title.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.16, 0.85))
	_title.add_theme_constant_override("outline_size", 16)
	add_child(_title)
	# The dots say how far a run has come, so the level needs no number.
	var hud := get_parent().get_node("Hud") as Hud
	hud.plain(true)
	ScreenLayout.changed.connect(_layout)
	_layout()

func _layout() -> void:
	var b := Hud.button_rect()
	var safe: Rect2 = ScreenLayout.safe
	ScreenLayout.place(_row, Rect2(safe.position.x + 60.0, b.end.y + 32.0, 660.0, ICON))
	ScreenLayout.place(_track, Rect2(b.position.x - 20.0 - 330.0, b.position.y, 330.0, b.size.y))
	var pane: Rect2 = ScreenLayout.info if ScreenLayout.is_inner else ScreenLayout.column
	var top := maxf(b.end.y + 160.0, pane.position.y + 40.0)
	ScreenLayout.place(_title, Rect2(pane.position.x, top, pane.size.x, 116.0))
	if _stage != null:
		_place_stage()

## Draw the build again: abilities, then cores. A fusion shows both its halves.
func refresh() -> void:
	for c in _row.get_children():
		c.queue_free()
	_icons.clear()
	var x := 0.0
	for id in run.build.slots():
		var fused: bool = Kit.FUSIONS.has(id)
		var parts: Array = Kit.FUSIONS[id].of if fused else [id]
		for k in parts.size():
			_icon(parts[k], x + k * 44.0, Kit.info(id).color, 0 if fused else run.build.level(id))
		x += ICON + GAP + (44.0 if fused else 0.0)
	x += 10.0
	for id in run.build.cores():
		_icon(id, x, Look.INK, 0)
		x += ICON * 0.8 + 6.0
	_plate.visible = x > 20.0
	ScreenLayout.place(_plate, Rect2(_row.position - Vector2(26.0, 12.0), Vector2(x + 26.0, ICON + 40.0)))

func _icon(id: String, x: float, color: Color, level: int) -> void:
	var core: bool = Kit.CORES.has(id)
	var s := ICON * (0.72 if core else 1.0)
	var i := Look.icon(Kit.info(id).icon, color.lightened(0.35))
	_row.add_child(i)
	ScreenLayout.place(i, Rect2(x, (ICON - s) * 0.5, s, s))
	i.pivot_offset = Vector2(s, s) * 0.5
	i.set_meta("tint", color)
	_icons[id] = i
	if level > 0:
		i.draw.connect(func():
			for k in Kit.ABILITY_MAX:
				i.draw_line(Vector2(s * 0.5 + (k - 2) * 15.0 - 4.5, s + 9.0), Vector2(s * 0.5 + (k - 2) * 15.0 + 4.5, s + 9.0), Color(1, 1, 1, 1.0 if k < level else 0.28), 7.0, true))

## An icon is bright for a moment each time its ability acts, so the eye finds out
## by itself which is which. One that has just gone up jumps.
func _process(_delta: float) -> void:
	if run.arsenal == null:
		return
	var now := Time.get_ticks_msec()
	for id: String in _icons:
		var i: TextureRect = _icons[id]
		if not is_instance_valid(i) or i.is_queued_for_deletion():
			continue
		var tint: Color = i.get_meta("tint")
		var since: float = run.arsenal._clock - float(run.arsenal.acts.get(id, -9.0))
		var beat := 1.0 - clampf(since / 0.28, 0.0, 1.0)
		if Kit.CORES.has(id):
			beat = 0.6
		var big := 1.0 + 0.10 * beat
		var left := (int(_flares.get(id, 0)) - now) / 1100.0
		if left > 0.0:
			beat = 1.0
			big = 1.0 + 0.9 * left * absf(sin(left * 9.0))
		i.scale = Vector2(big, big)
		i.modulate = tint.lightened(0.45 + 0.5 * beat)
		i.modulate.a = 0.72 + 0.28 * beat

func flare(id: String) -> void:
	for part: String in (Kit.FUSIONS[id].of if Kit.FUSIONS.has(id) else [id]):
		_flares[part] = Time.get_ticks_msec() + 1100

# --- the opening ------------------------------------------------------------------------

## Take everything but the pause button off the screen, until there is something
## for it to show.
func sleep() -> void:
	_asleep = true
	var hud := get_parent().get_node("Hud") as Hud
	for c: CanvasItem in [_plate, _row, _track] + hud.parts():
		c.modulate.a = 0.0

func wake() -> void:
	if not _asleep:
		return
	_asleep = false
	var hud := get_parent().get_node("Hud") as Hud
	var t := create_tween().set_parallel()
	for c: CanvasItem in [_plate, _row, _track] + hud.parts():
		t.tween_property(c, "modulate:a", 1.0, 0.8)

# --- signs ----------------------------------------------------------------------------------

## Light round the edges of the screen, `times` over.
func alarm(times: int, color: Color) -> void:
	_edge.flash(times, color)
	Settings.buzz(60)

## A name, for a fusion that has just been made.
func toast(title: String, color: Color) -> void:
	hush()
	_title.text = title
	_title.add_theme_color_override("font_color", color.lightened(0.35))
	Look.fit(_title, _title.size.x - 40.0, 92)
	_tween = create_tween()
	_tween.tween_property(_title, "modulate:a", 1.0, 0.12)
	_tween.tween_interval(1.5)
	_tween.tween_property(_title, "modulate:a", 0.0, 0.4)

## Take everything away at once, when a menu is about to cover it.
func hush() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	_title.modulate.a = 0.0
	if _stage != null:
		_stage.queue_free()
		_stage = null

## Something has opened: a lock springs open and its scene plays. It waits for the
## cards to be put away.
func present(scene: String, name: String, color: Color) -> void:
	_waiting.append([scene, name, color])
	resume()

func resume() -> void:
	if _waiting.is_empty() or _stage != null or run.cards.visible or not visible:
		return
	var next: Array = _waiting.pop_front()
	var stage := Look.box(Glass.frost(Look.CARD, Glass.lit(next[2])))
	_stage = stage
	add_child(stage)
	var scene := Demo.of(next[0])
	stage.add_child(scene)
	var name := Look.label(next[1], 40)
	stage.add_child(name)
	var lock := Lock.new()
	stage.add_child(lock)
	_place_stage()
	stage.modulate.a = 0.0
	stage.scale = Vector2(0.85, 0.85)
	var t := stage.create_tween()
	t.tween_property(stage, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(stage, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(PRESENT)
	t.tween_property(stage, "modulate:a", 0.0, 0.35)
	t.tween_callback(func():
		stage.queue_free()
		if _stage == stage:
			_stage = null
		resume())

func _place_stage() -> void:
	var pane: Rect2 = ScreenLayout.info if ScreenLayout.split else ScreenLayout.column
	var b := Hud.button_rect()
	var size := Vector2(minf(600.0, pane.size.x - 80.0), 300.0)
	var top := maxf(b.end.y + 160.0, pane.position.y + 40.0)
	ScreenLayout.place(_stage, Rect2(pane.get_center().x - size.x * 0.5, top, size.x, size.y))
	_stage.pivot_offset = size * 0.5
	ScreenLayout.place(_stage.get_child(1), Rect2(20.0, 20.0, size.x - 40.0, size.y - 86.0))
	ScreenLayout.place(_stage.get_child(2), Rect2(20.0, size.y - 62.0, size.x - 40.0, 50.0))
	ScreenLayout.place(_stage.get_child(3), Rect2(20.0, 20.0, size.x - 40.0, size.y - 86.0))

## The six sectors as dots, larger where a boss waits. The one being flown fills
## up round its rim, and light runs along when the next begins.
class Track extends Control:
	var director: Director
	var pad := 0.0
	var _dots := Control.new()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_dots)
		_dots.draw.connect(func(): paint(_dots, director.sector, clampf(director.clock / Director.LENGTH, 0.0, 1.0)))

	func _process(_delta: float) -> void:
		ScreenLayout.place(_dots, Rect2(pad, 0.0, size.x - pad * 2.0, size.y))
		_dots.queue_redraw()

	## `at` is the sector that is being flown and `part` how much of it is done.
	static func paint(on: Control, at: int, part: float) -> void:
		var step := on.size.x / Director.SECTORS
		var beyond := maxi(0, at - Director.SECTORS)
		for k in Director.SECTORS:
			var p := Vector2(step * (k + 0.5), on.size.y * 0.5)
			var boss := (k + 1) % 3 == 0
			var r := step * (0.30 if boss else 0.22)
			if k > 0:
				on.draw_line(p - Vector2(step * 0.62, 0), p - Vector2(step * 0.38, 0), Color(1, 1, 1, 0.5), 4.0, true)
			var done := k + 1 < at
			on.draw_circle(p, r + 5.0, Color(0.02, 0.01, 0.07, 0.6), true, -1.0, true)
			on.draw_circle(p, r, Look.BLUE.lightened(0.45) if done else Color.WHITE if k + 1 == at else Color(0.42, 0.40, 0.60), true, -1.0, true)
			if boss:   # horns, so it is not just a bigger dot
				for side: float in [-1.0, 1.0]:
					on.draw_line(p + Vector2(side * r * 0.55, -r * 0.8), p + Vector2(side * r * 1.1, -r * 1.75), Look.PINK.lightened(0.45), 6.0, true)
				on.draw_arc(p, r, 0.0, TAU, 24, Look.PINK.lightened(0.45), 4.0, true)
			if k + 1 == at:
				on.draw_arc(p, r + 8.0, 0.0, TAU, 28, Color(1, 1, 1, 0.25), 6.0, true)
				on.draw_arc(p, r + 8.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(part, 0.04), 28, Color.WHITE, 5.0, true)
		if beyond > 0:   # past the last boss there is no end, so more and more light
			for k in mini(beyond, 12):
				on.draw_circle(Vector2(on.size.x * (k + 0.5) / 12.0, on.size.y - 10.0), 5.0, Look.AMBER.lightened(0.3), true, -1.0, true)

## A padlock that shakes, springs open and falls away.
class Lock extends Control:
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var gone := smoothstep(0.75, 1.1, _t)
		if gone >= 1.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.0, 0.05, 0.78 * (1.0 - gone)))
		var c := size * 0.5 + Vector2(sin(_t * 50.0) * 5.0 * (1.0 - smoothstep(0.35, 0.45, _t)), 90.0 * gone * gone)
		var up := smoothstep(0.42, 0.55, _t)
		var tone := Color(1, 1, 1, 1.0 - gone)
		draw_rect(Rect2(c + Vector2(-34, -6), Vector2(68, 50)), tone)
		draw_circle(c + Vector2(0, 16), 8.0, Color(0.1, 0.05, 0.2, 1.0 - gone), true, -1.0, true)
		draw_arc(c + Vector2(0, -8.0 - 20.0 * up), 23.0, PI, TAU, 20, tone, 9.0, true)
		draw_line(c + Vector2(-23, -8.0 - 20.0 * up), c + Vector2(-23, -4), tone, 9.0, true)

## A band of light along the edges of the screen.
class Edge extends Control:
	var _t := 9.0
	var _times := 0
	var _color := Color.WHITE

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func flash(times: int, color: Color) -> void:
		_t = 0.0
		_times = times
		_color = color

	func _process(delta: float) -> void:
		if _t < _times * 0.45:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		if _t >= _times * 0.45:
			return
		var a := pow(sin(fmod(_t / 0.45, 1.0) * PI), 1.5) * 0.75
		var clear := Color(_color, 0.0)
		var full := Color(_color, a)
		var w := 150.0
		var o := size
		for q: Array in [[Vector2.ZERO, Vector2(o.x, 0), Vector2(o.x, w), Vector2(0, w)], [Vector2(0, o.y), o, Vector2(o.x, o.y - w), Vector2(0, o.y - w)],
				[Vector2.ZERO, Vector2(0, o.y), Vector2(w, o.y), Vector2(w, 0)], [Vector2(o.x, 0), o, Vector2(o.x - w, o.y), Vector2(o.x - w, 0)]]:
			draw_polygon(PackedVector2Array(q), PackedColorArray([full, full, clear, clear]))
