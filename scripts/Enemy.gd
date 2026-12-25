extends Area2D
## Basic enemy: heads straight for the ship. Slow alone, it arrives in crowds
## that flow after the ship together, and the longer one is left unharmed the
## faster it hunts.

@export var speed_start: float = 430.0
@export var speed_full: float = 760.0
## Seconds before it starts to hurry, and seconds it takes to reach full speed.
@export var patience: float = 3.0
@export var hurry_time: float = 7.0
## How quickly it comes round to a new heading, per second.
@export var turning: float = 6.5
@export var max_health: float = 40.0
@export var points: int = 5

var haste: float = 1.0   # set by the pod
var _health: float
var _age: float = 0.0
var _pace: float = 1.0
var _vel: Vector2 = Vector2.ZERO

func spawn_launch(vel: Vector2, _index: int, _count: int, _eject_dir: Vector2) -> void:
	_vel = vel

func _ready() -> void:
	_health = max_health
	_pace = randf_range(0.9, 1.1)
	add_to_group("enemies")
	add_to_group("herd")
	var sprite := $Sprite as AnimatedSprite2D
	Look.sprite(sprite, "enemy", 0.62, 3.2)
	sprite.play("default")

func _physics_process(delta: float) -> void:
	var player := Player.instance
	if player == null:
		return
	_age += delta
	var speed := lerpf(speed_start, speed_full, clampf((_age - patience) / hurry_time, 0.0, 1.0)) * _pace * haste
	var heading := (player.global_position - global_position).normalized() + Herd.push(self) * 0.9
	_vel = _vel.lerp(heading * speed, 1.0 - exp(-turning * delta))
	global_position = Arena.keep_in(global_position + _vel * delta)

func take_damage(amount: float) -> void:
	_health -= amount
	modulate = Color(1.6, 1.6, 1.6)  # flash
	if _health <= 0.0:
		_die()
	else:
		var t := create_tween()
		t.tween_property(self, "modulate", Color.WHITE, 0.12)

func _die() -> void:
	GameSession.add_points(points)
	var grid := get_tree().get_first_node_in_group("spring_grid")
	if grid != null and grid.has_method("disturb"):
		grid.disturb(global_position, 900.0)
	Main.spawn_death_vfx(global_position, Color(0.4, 1.8, 0.7))
	Main.spawn_score_popup(global_position, points * GameSession.multiplier)
	Main.spawn_mult_bits(global_position, 1, 1)
	Settings.buzz(18)
	queue_free()
