extends Foe
## Chip: a splinter of a Geode. It flies out, then turns and hunts.

@export var speed: float = 640.0
var _age := 0.0

func _physics_process(delta: float) -> void:
	_age += delta
	var ship := Player.instance
	if ship == null:
		return
	if _age < 0.28:
		_vel = _vel.move_toward(Vector2.ZERO, 2600.0 * delta)
		global_position = Arena.keep_in(global_position + _vel * delta)
	else:
		_steer((ship.global_position - global_position).normalized(), speed, 5.5, delta)
	$Sprite.rotation = _vel.angle() + PI * 0.5
