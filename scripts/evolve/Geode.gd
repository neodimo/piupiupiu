extends Foe
## Geode: a slow, heavy crystal that breaks into three quick chips. Blades and
## waves clean the chips up; a single stream of shots has to turn on each one.

const CHIP := preload("res://scenes/evolve/Chip.tscn")

@export var speed: float = 270.0

func _physics_process(delta: float) -> void:
	var ship := Player.instance
	if ship != null:
		_steer((ship.global_position - global_position).normalized(), speed, 3.0, delta)

func _die() -> void:
	var home := get_parent()
	var turn := randf() * TAU
	for i in 3:
		var chip := CHIP.instantiate() as Node2D
		chip.position = position
		chip.set("haste", haste)
		chip.spawn_launch(Vector2.from_angle(turn + TAU * i / 3.0) * 1150.0, i, 3, Vector2.ZERO)
		home.add_child.call_deferred(chip)
	super()
