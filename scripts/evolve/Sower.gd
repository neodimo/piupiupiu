extends Foe
## Sower: keeps its distance and throws slow, bright seeds. Blades and frost
## cannot reach it, so a ship built for close work has to go and get it.

@export var speed: float = 400.0
@export var distance: float = 680.0
@export var rest: float = 2.6
@export var seed_speed: float = 430.0

var _turn := 1.0
var _next := 1.6
var _wind := 0.0

func _ready() -> void:
	super()
	_turn = 1.0 if randf() < 0.5 else -1.0
	_next = randf_range(1.2, 2.4)

func _physics_process(delta: float) -> void:
	var ship := Player.instance
	if ship == null:
		return
	var to := ship.global_position - global_position
	var way := to.normalized()
	var gap := clampf((to.length() - distance) / 160.0, -1.0, 1.0)
	_steer((way * gap + way.orthogonal() * _turn * 0.6).limit_length(1.0), speed, 4.0, delta)
	if Arena.inner().x - absf(global_position.x) < 4.0 or Arena.inner().y - absf(global_position.y) < 4.0:
		_turn = -_turn if randf() < delta * 2.0 else _turn
	_next -= delta
	# It swells before it throws, so there is always something to see first.
	if _next < 0.45:
		_wind = minf(1.0, _wind + delta / 0.45)
	$Sprite.scale = Vector2.ONE * art_size * (1.0 + 0.28 * _wind)
	if _next <= 0.0:
		_next = rest * randf_range(0.85, 1.15)
		_wind = 0.0
		if ship.arsenal != null and monitorable:
			for k in 3:
				ship.arsenal.sow(global_position, way.rotated((k - 1) * 0.30) * seed_speed)
