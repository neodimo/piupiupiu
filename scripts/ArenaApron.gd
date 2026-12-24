extends Node2D
class_name ArenaApron
## The arena's wall: a rounded neon line just outside the grid. Past it, under
## the iPhone's camera column and home indicator, the backdrop carries on.

## The spring grid's own outer edge.
@export var grid_half: Vector2 = Vector2(962.5, 1750.0)

func _draw() -> void:
	var wall := StyleBoxFlat.new()
	wall.draw_center = false
	wall.set_corner_radius_all(110)
	wall.corner_detail = 24
	for w: Array in [[26, Color(0.7, 0.4, 1.0, 0.13)], [5, Color(0.95, 0.75, 1.55, 0.85)]]:
		wall.set_border_width_all(w[0])
		wall.border_color = w[1]
		draw_style_box(wall, Rect2(-grid_half, grid_half * 2.0).grow(8.0 + w[0] * 0.5))
