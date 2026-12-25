class_name Wheel
extends Control
## The abilities that have been opened, in a ring that grows to twelve. Neighbours
## fuse, so once fusions are open there is a line between two that can, and it
## lights up when their fusion has been found. Tap one to read about it; the ones
## that have been mastered can start a run. A lock stands for all that is still
## to come, and picks "".

signal picked(id: String)

var chosen := "fan"
var _nodes := {}
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shut := Evolve.shut()
	for id: String in Kit.ABILITIES:
		if shut.has(id):
			if not _nodes.has(""):
				var lock := Look.button(Glass.solid(200.0, Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.3)), func(): picked.emit(""))
				lock.set_meta("round", true)
				var art := Look.icon("lock", Color(Look.SOFT, 0.7))
				lock.add_child(art)
				Look.fill(art, 26.0)
				add_child(lock)
				_nodes[""] = lock
			continue
		var open: bool = id in Evolve.starters
		var c: Color = Kit.ABILITIES[id].color
		var v := Look.vivid(c)
		var back := Glass.solid(200.0, Color(v.darkened(0.30), 0.96), Color(v.darkened(0.80), 0.96), v.lightened(0.3), 0.55, 0.3) if open \
			else Glass.solid(200.0, Color(v.darkened(0.80), 0.80), Color(v.darkened(0.92), 0.80), Color(v, 0.45))
		var b := Look.button(back, func(): picked.emit(id))
		b.set_meta("round", true)
		b.tooltip_text = Kit.ABILITIES[id].name
		var i := Look.icon(Kit.ABILITIES[id].icon, Color(c.lightened(0.7), 1.0) if open else Color(c, 0.55))
		b.add_child(i)
		Look.fill(i, 10.0)
		add_child(b)
		_nodes[id] = b
	resized.connect(_layout)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _spot(k: int) -> Vector2:
	var r := minf(size.x, size.y) * 0.5
	return size * 0.5 + Vector2.from_angle(-PI * 0.5 + TAU * k / _nodes.size()) * (r - _node() * 0.5 - 8.0)

func _node() -> float:
	return minf(size.x, size.y) * 0.185

func _layout() -> void:
	var s := _node()
	var k := 0
	for id: String in _nodes:
		ScreenLayout.place(_nodes[id], Rect2(_spot(k) - Vector2(s, s) * 0.5, Vector2(s, s)))
		k += 1

func _draw() -> void:
	var ids := _nodes.keys()
	var s := _node()
	for k in (ids.size() if Evolve.can_fuse() else 0):
		var a := _spot(k)
		var b := _spot((k + 1) % ids.size())
		var f := Kit.fusion_of(ids[k], ids[(k + 1) % ids.size()])
		if f == "":
			continue
		var way := (b - a).normalized()
		a += way * s * 0.5
		b -= way * s * 0.5
		if f in Evolve.found:
			var c: Color = Kit.FUSIONS[f].color
			draw_line(a, b, Color(c, 0.35), 14.0, true)
			draw_line(a, b, c.lightened(0.4), 5.0, true)
		else:
			draw_line(a, b, Color(1, 1, 1, 0.18), 3.0, true)
	var at := ids.find(chosen)
	draw_arc(_spot(at), s * 0.5 + 9.0, 0.0, TAU, 48, Color(Look.INK, 0.65 + 0.3 * sin(_t * 4.0)), 4.0, true)
	if Evolve.starter != chosen:
		draw_arc(_spot(ids.find(Evolve.starter)), s * 0.5 + 9.0, 0.0, TAU, 48, Color(Look.PINK, 0.8), 4.0, true)
