class_name Gift
extends Node2D
## The picture of something the ship already has, with an arrow that says it goes
## up: over a golden enemy, and on what it leaves behind.

var _icon := Sprite2D.new()
var _t := 0.0

static func of(id: String, size := 88.0) -> Gift:
	var g := Gift.new()
	g._icon.texture = load("res://art/neon/icon_%s.png" % Kit.info(id).icon)
	g._icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	g._icon.scale = Vector2.ONE * size / g._icon.texture.get_width()
	g._icon.modulate = Color(1.0, 0.97, 0.88)
	g.add_child(g._icon)
	return g

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 58.0, Color(0.02, 0.01, 0.04, 0.88), true, -1.0, true)
	draw_arc(Vector2.ZERO, 58.0, 0.0, TAU, 36, Color(1.0, 0.72, 0.22), 5.0, true)
	var lift := fmod(_t, 0.9) / 0.9
	var tip := Vector2(84, 14.0 - 30.0 * lift)
	draw_polyline(PackedVector2Array([tip + Vector2(-15, 15), tip, tip + Vector2(15, 15)]), Color(1.2, 1.1, 0.8, sin(lift * PI)), 9.0, true)
