class_name Foe
extends Area2D
## What the Evolve mode's own enemies share: health, the flash when hit, and the
## way they go out.

@export var max_health: float = 40.0
@export var points: int = 10
## How much one is worth towards the next level.
@export var lesson: int = 1
@export var art := "enemy"
@export var art_size: float = 0.62
@export var art_spin: float = 0.0
@export var tint := Color(1.8, 1.0, 0.5)
@export var bits: int = 1

var haste: float = 1.0   # set by the pod
var _health: float
var _vel := Vector2.ZERO

func spawn_launch(vel: Vector2, _index: int, _count: int, _eject_dir: Vector2) -> void:
	_vel = vel

func _ready() -> void:
	_health = max_health
	add_to_group("enemies")
	add_to_group("herd")
	var sprite := $Sprite as AnimatedSprite2D
	Look.sprite(sprite, art, art_size, art_spin)
	sprite.play("default")

## Come round to `heading` and move at `speed`, keeping clear of the others.
func _steer(heading: Vector2, speed: float, turning: float, delta: float) -> void:
	_vel = _vel.lerp((heading + Herd.push(self) * 0.9) * speed * haste, 1.0 - exp(-turning * delta))
	global_position = Arena.keep_in(global_position + _vel * delta)

func take_damage(amount: float) -> void:
	if _health <= 0.0:
		return
	_health -= amount
	modulate = Color(1.6, 1.6, 1.6)
	if _health <= 0.0:
		_die()
	else:
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.12)

func _die() -> void:
	GameSession.add_points(points, lesson)
	var grid := get_tree().get_first_node_in_group("spring_grid")
	if grid != null:
		grid.disturb(global_position, 1100.0)
	Main.spawn_death_vfx(global_position, tint, true)
	Main.spawn_score_popup(global_position, points * GameSession.multiplier, tint)
	Main.spawn_mult_bits(global_position, bits, bits + 1)
	Settings.buzz(25)
	queue_free()
