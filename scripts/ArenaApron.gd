extends Node2D
class_name ArenaApron
## A still, fading continuation of the vector grid just outside the arena walls.
## Only the strips under the iPhone's camera column and home indicator ever see
## it, so those edges stay filled instead of going black.

const REACH := 14          # cells beyond the wall
const SPACING := 35.0      # matches SpringGrid
const COLOR := Color(0.12, 0.28, 0.75, 0.45)
const WALL := Color(0.35, 0.75, 1.6, 0.55)

## The spring grid's own outer edge, so the two meet without a gap.
@export var grid_half: Vector2 = Vector2(962.5, 1750.0)

func _draw() -> void:
	for i in range(1, REACH + 1):
		var c := COLOR
		c.a *= 1.0 - float(i) / (REACH + 1)
		var h := grid_half + Vector2(i, i) * SPACING
		draw_rect(Rect2(-h, h * 2.0), c, false, 0.9)
		var inner := grid_half + Vector2(i - 1, i - 1) * SPACING
		var pts := PackedVector2Array()
		for col in int(grid_half.x * 2.0 / SPACING) + 1:
			var x := -grid_half.x + col * SPACING
			pts.append_array([Vector2(x, -inner.y), Vector2(x, -h.y), Vector2(x, inner.y), Vector2(x, h.y)])
		for row in int(grid_half.y * 2.0 / SPACING) + 1:
			var y := -grid_half.y + row * SPACING
			pts.append_array([Vector2(-inner.x, y), Vector2(-h.x, y), Vector2(inner.x, y), Vector2(h.x, y)])
		draw_multiline(pts, c, 0.9)
	draw_rect(Rect2(-grid_half, grid_half * 2.0), WALL, false, 3.0)
