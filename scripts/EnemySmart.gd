extends Area2D
## Smart enemy: comes at the ship quickly on a weaving line and slips sideways
## out of the way of shots. It needs a moment between dodges and has nowhere to
## go against a wall, so steady fire and corners both beat it.

@export var chase_speed: float = 540.0
@export var dodge_speed: float = 1150.0
## It sees shots this far ahead, and this far to either side of their path.
@export var sight: float = 520.0
@export var lane: float = 78.0
@export var dodge_time: float = 0.11
@export var dodge_rest: float = 0.28
@export var max_health: float = 80.0
@export var points: int = 20

var haste: float = 1.0   # set by the pod
var _health: float
var _vel: Vector2 = Vector2.ZERO
var _phase: float = 0.0
var _dodge: Vector2 = Vector2.ZERO
var _dodging: float = 0.0
var _rest: float = 0.0

func spawn_launch(vel: Vector2, _index: int, _count: int, _eject_dir: Vector2) -> void:
	_vel = vel

func _ready() -> void:
	_health = max_health
	_phase = randf_range(0.0, TAU)
	add_to_group("enemies")
	add_to_group("herd")
	var sprite := $Sprite as AnimatedSprite2D
	# Own art: cyan ring / pink-core "smart" enemy (static).
	Look.sprite(sprite, "smart", 0.60)
	sprite.play("default")

func _physics_process(delta: float) -> void:
	var player := Player.instance
	if player == null:
		return
	_phase += delta * 6.0
	_dodging -= delta
	_rest -= delta
	if _rest <= 0.0:
		_watch_shots()
	if _dodging > 0.0:
		_vel = _vel.lerp(_dodge * dodge_speed, 1.0 - exp(-32.0 * delta))
	else:
		var ahead := (player.global_position - global_position).normalized()
		var heading := (ahead + ahead.orthogonal() * sin(_phase) * 0.55).normalized() + Herd.push(self) * 0.8
		_vel = _vel.lerp(heading * chase_speed * haste, 1.0 - exp(-8.0 * delta))
	global_position = Arena.keep_in(global_position + _vel * delta)

## Step off the path of the nearest shot that would hit.
func _watch_shots() -> void:
	var nearest := sight
	for shot: Node2D in get_tree().get_nodes_in_group("shots"):
		var from := global_position - shot.global_position
		var along: float = from.dot(shot.dir)
		if along <= 0.0 or along >= nearest:
			continue
		var side: Vector2 = from - shot.dir * along
		if side.length() < lane:
			nearest = along
			_dodge = side.normalized() if side.length() > 4.0 else shot.dir.orthogonal()
			_dodging = dodge_time
			_rest = dodge_time + dodge_rest

func take_damage(amount: float) -> void:
	_health -= amount
	modulate = Color(2.5, 2.5, 2.5)
	if _health <= 0.0:
		_die()
	else:
		var t := create_tween()
		t.tween_property(self, "modulate", Color.WHITE, 0.12)

func _die() -> void:
	GameSession.add_points(points)
	var grid := get_tree().get_first_node_in_group("spring_grid")
	if grid != null and grid.has_method("disturb"):
		grid.disturb(global_position, 1200.0)
	Main.spawn_death_vfx(global_position, Color(0.5, 1.6, 2.2), true)
	Main.spawn_score_popup(global_position, points * GameSession.multiplier, Color(0.6, 1.4, 2.4))
	Main.spawn_mult_bits(global_position, 2, 3)
	Settings.buzz(30)
	queue_free()
