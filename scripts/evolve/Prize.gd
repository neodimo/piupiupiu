class_name Prize
extends Node2D
## What a golden enemy leaves behind: fly to it and something the ship already
## has goes up a level, there and then, without stopping the game.

signal taken

var what := ""
var _age := 0.0

func _ready() -> void:
	if what != "":
		add_child(Gift.of(what, 70.0))

func _physics_process(delta: float) -> void:
	_age += delta
	var ship := Player.instance
	if ship != null and ship.is_alive():
		var d := global_position.distance_to(ship.global_position)
		if d < 70.0:
			taken.emit()
			queue_free()
		elif d < 330.0 and _age > 0.3:
			global_position = global_position.move_toward(ship.global_position, 1500.0 * delta)
	queue_redraw()

func _draw() -> void:
	var beat := 1.0 + 0.12 * sin(_age * 6.0)
	draw_circle(Vector2.ZERO, 62.0 * beat, Color(1.8, 1.1, 0.25, 0.16), true, -1.0, true)
	var pts := PackedVector2Array()
	for k in 9:
		pts.append(Vector2.from_angle(_age * 1.4 + TAU * k / 8.0) * (40.0 if k % 2 == 0 else 15.0) * beat)
	if what == "":
		draw_polyline(pts, Color(2.4, 1.7, 0.6), 6.0, true)
	if what == "":
		draw_circle(Vector2.ZERO, 7.0, Color(2.5, 2.2, 1.5), true, -1.0, true)
