class_name Gift
extends Node2D
## The picture of something the ship already has, with an arrow that says it goes
## up: over a golden enemy, and on what it leaves behind.

var _icon := Sprite2D.new()
var _t := 0.0

static func of(id: String, size := 74.0) -> Gift:
	var g := Gift.new()
	g._icon.texture = load("res://art/neon/icon_%s.png" % Kit.info(id).icon)
	g._icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	g._icon.scale = Vector2.ONE * size / g._icon.texture.get_width()
	g._icon.modulate = Color(1.8, 1.45, 0.75)
	g.add_child(g._icon)
	return g

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 50.0, Color(0.02, 0.01, 0.04, 0.72), true, -1.0, true)
	draw_arc(Vector2.ZERO, 50.0, 0.0, TAU, 36, Color(1.9, 1.3, 0.45), 4.0, true)
	var lift := fmod(_t, 0.9) / 0.9
	var tip := Vector2(62, 14.0 - 30.0 * lift)
	draw_polyline(PackedVector2Array([tip + Vector2(-15, 15), tip, tip + Vector2(15, 15)]), Color(2.2, 1.9, 1.1, sin(lift * PI)), 7.0, true)
