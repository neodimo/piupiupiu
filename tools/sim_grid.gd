extends "res://scripts/SpringGrid.gd"
## The net without its springs, for runs that nobody watches: it only remembers
## the ship's colour, because the Wake ability burns with it.

var _beat := 0

func disturb(_world_pos: Vector2, _strength: float, _radius: float = 260.0) -> void:
	pass

func _physics_process(delta: float) -> void:
	_beat += 1
	if _beat % 6 == 0:
		var cool := delta * 6.0 / paint_time
		for i in _paint.size():
			if _paint[i] > 0.0:
				_paint[i] = maxf(0.0, _paint[i] - cool)

func _draw() -> void:
	pass
