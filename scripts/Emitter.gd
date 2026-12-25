extends Node2D
class_name Emitter
## Spawn pod — mirrors the Unity EnemySpawner "tile" that enemies are ejected
## from. Appears in a corner, along a wall or out on the field, telegraphs with a
## pulsing glow (so the player sees where the enemies are coming from), then lets
## them out in a row or a stream and fades away. Uses the original waveSpawner
## pill art.

## How long a new arrival is harmless.
const ARM_TIME := 0.25

@export var enemy_scene: PackedScene
@export var count: int = 1
@export var warn_time: float = 0.7
@export var eject_dir: Vector2 = Vector2.DOWN
@export var eject_speed: float = 520.0
@export var spread: float = 120.0          # perpendicular spacing between ejected enemies
## Seconds between enemies. 0 sends them out side by side in one row; otherwise
## they pour out one after another, each up to `fan` radians off the middle.
@export var stream: float = 0.0
@export var fan: float = 0.0
## Multiplies the enemies' own speed.
@export var haste: float = 1.0
@export var tint: Color = Color(1.6, 1.2, 2.4)
## Only rows of wave enemies use the long (elongated) emitter; everything else
## uses a ring.
@export var elongated: bool = false

var _sprite: Node2D

func _ready() -> void:
	# A row's pod lies along the wall, long axis across the way out. Everything
	# else comes out of a ring.
	var base_scale := Vector2(1.0, 1.0)
	if elongated:
		var pill := Sprite2D.new()
		pill.texture = load("res://art/emitter.png")
		pill.rotation = eject_dir.angle() + PI * 0.5
		base_scale = Vector2(0.5, 0.42)
		_sprite = pill
	else:
		_sprite = Ring.new()
	_sprite.modulate = tint
	_sprite.scale = base_scale * 0.24
	add_child(_sprite)

	var grid := get_tree().get_first_node_in_group("spring_grid")
	if grid != null and grid.has_method("disturb"):
		grid.disturb(global_position, 340.0, 220.0)

	# telegraph: pop in, pulse, then eject
	var t := create_tween()
	t.tween_property(_sprite, "scale", base_scale, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_sprite, "modulate:a", 0.55, 0.08)
	t.tween_property(_sprite, "modulate:a", 1.0, 0.08)
	t.tween_interval(maxf(0.0, warn_time - 0.28))
	t.tween_callback(_open)
	if stream > 0.0:
		for i in count:
			t.tween_callback(_launch.bind(i))
			t.tween_interval(stream)
	else:
		t.tween_callback(func():
			for i in count:
				_launch(i))
	t.tween_property(_sprite, "scale", base_scale * 1.24, 0.08)
	t.parallel().tween_property(_sprite, "modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)

func _launch(i: int) -> void:
	var e := enemy_scene.instantiate() as Area2D
	e.monitorable = false
	e.haste = haste
	get_parent().add_child(e)
	var way := eject_dir
	if stream > 0.0:
		way = eject_dir.rotated(randf_range(-fan, fan))
		e.global_position = global_position
	else:
		e.global_position = global_position + eject_dir.orthogonal() * (i - (count - 1) * 0.5) * spread
	e.spawn_launch(way * eject_speed, i, count, way)
	# It fades in and can neither hurt nor be hurt until it has, in case the ship
	# has flown onto the pod in the meantime.
	e.modulate.a = 0.25
	var t := e.create_tween()
	t.tween_property(e, "modulate:a", 1.0, ARM_TIME)
	t.tween_callback(_arm.bind(e, 0))

## Make a new arrival dangerous, but give a ship that is right on top of it up to
## half a second more to get clear.
static func _arm(e: Area2D, waited: int) -> void:
	var ship := Player.instance
	if waited < 10 and ship != null and ship.global_position.distance_to(e.global_position) < 170.0:
		e.create_tween().tween_callback(_arm.bind(e, waited + 1)).set_delay(0.05)
		return
	e.monitorable = true

func _open() -> void:
	# kick the grid as the enemies come out
	var grid := get_tree().get_first_node_in_group("spring_grid")
	if grid != null and grid.has_method("disturb"):
		grid.disturb(global_position, 620.0, 260.0)
	Settings.buzz(10)

## The round pod: two broken rings turning against each other.
class Ring extends Node2D:
	var _turn := 0.0

	func _process(delta: float) -> void:
		_turn += delta * 9.0
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 50.0, Color(1, 1, 1, 0.03), true, -1.0, true)
		for i in 3:
			draw_arc(Vector2.ZERO, 58.0, _turn + TAU * i / 3.0, _turn + TAU * i / 3.0 + 1.5, 16, Color(1, 1, 1, 0.9), 5.0, true)
			draw_arc(Vector2.ZERO, 38.0, -_turn * 1.4 + TAU * i / 3.0, -_turn * 1.4 + TAU * i / 3.0 + 1.2, 12, Color(1, 1, 1, 0.6), 4.0, true)
