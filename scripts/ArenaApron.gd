extends Node2D
class_name ArenaApron
## The arena's wall: a rounded neon line just outside the grid. Past it, under
## the iPhone's camera column and home indicator, the backdrop carries on.

func _draw() -> void:
	var wall := StyleBoxFlat.new()
	wall.draw_center = false
	wall.set_corner_radius_all(70)
	wall.corner_detail = 24
	for w: Array in [[26, Color(0.7, 0.4, 1.0, 0.13)], [6, Color(1.10, 0.72, 1.75, 0.95)]]:
		wall.set_border_width_all(w[0])
		wall.border_color = w[1]
		draw_style_box(wall, Rect2(-Arena.half, Arena.half * 2.0).grow(8.0 + w[0] * 0.5))
