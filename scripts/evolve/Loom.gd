extends Area2D
## The Loom: five knots circle a core and threads run between them. The threads
## dim, glow as a warning, then burn, and the ring breathes in and out, so the
## way through keeps moving. The core shrugs off nearly everything until the
## knots are cut; then it speeds up and throws seeds all round.

const KNOT := preload("res://scenes/evolve/Knot.tscn")
const COUNT := 5
const CYCLE := 4.2
const WARN := 1.5
const LIVE := 2.2

@export var max_health: float = 9000.0
@export var points: int = 900
@export var lesson: int = 12

var knots: Array[Node2D] = []
var _health: float
var _age := 0.0
var _turn := 0.0
var _next := 2.5

func _ready() -> void:
	_health = max_health
	add_to_group("enemies")
	add_to_group("bosses")
	set_meta("r", 78.0)
	for i in COUNT:
		var k := KNOT.instantiate() as Node2D
		k.position = position
		k.set("max_health", max_health * 0.085)
		get_parent().add_child.call_deferred(k)
		knots.append(k)

func _ring() -> float:
	return minf(_age * 260.0, 330.0 + 120.0 * sin(_age * 0.75))

func _standing() -> Array[Node2D]:
	return knots.filter(func(k): return is_instance_valid(k) and not k.is_queued_for_deletion())

func bare() -> bool:
	return _age > 0.5 and _standing().is_empty()

## 0 while the threads are dim, up to 1 while they warn, 2 while they burn.
func _threads() -> float:
	var t := fmod(_age, CYCLE)
	return 0.0 if t < CYCLE - WARN - LIVE else (t - (CYCLE - WARN - LIVE)) / WARN if t < CYCLE - LIVE else 2.0

func _physics_process(delta: float) -> void:
	var ship := Player.instance
	if ship == null:
		return
	_age += delta
	_turn += delta * 0.62
	var pace := 330.0 if bare() else 120.0
	global_position = Arena.keep_in(global_position.move_toward(ship.global_position, pace * delta))
	var up := _standing()
	for i in knots.size():
		if is_instance_valid(knots[i]):
			knots[i].global_position = Arena.keep_in(global_position + Vector2.from_angle(_turn + TAU * i / COUNT) * _ring())
	if up.size() > 1 and _threads() >= 2.0:
		for i in up.size():
			var a := up[i].global_position
			var b := up[(i + 1) % up.size()].global_position
			if Geometry2D.get_closest_point_to_segment(ship.global_position, a, b).distance_to(ship.global_position) < 34.0:
				ship.hit()
				break
	_next -= delta
	if _next <= 0.0:
		_next = 1.9 if bare() else 3.4
		if ship.arsenal != null:
			var many := 14 if bare() else 6
			for k in many:
				ship.arsenal.sow(global_position, Vector2.from_angle(_turn * 2.0 + TAU * k / many) * 380.0)
	queue_redraw()

func take_damage(amount: float) -> void:
	if _health <= 0.0:
		return
	_health -= amount if bare() else amount * 0.08
	if _health <= 0.0:
		for k in _standing():
			k.take_damage(1.0e9)
		GameSession.add_points(points, lesson)
		var grid := get_tree().get_first_node_in_group("spring_grid")
		if grid != null:
			grid.disturb(global_position, 7000.0, 800.0)
		Main.spawn_death_vfx(global_position, Color(2.2, 1.2, 0.5), true)
		Main.spawn_score_popup(global_position, points * GameSession.multiplier, Color(2.4, 1.5, 0.7))
		Main.spawn_mult_bits(global_position, 14, 20)
		Settings.buzz(150)
		queue_free()

func _draw() -> void:
	var up := _standing()
	var state := _threads()
	for i in up.size():
		if up.size() < 2:
			break
		var a := to_local(up[i].global_position)
		var b := to_local(up[(i + 1) % up.size()].global_position)
		if state >= 2.0:
			draw_line(a, b, Color(1.9, 0.35, 0.35, 0.35), 34.0, true)
			draw_line(a, b, Color(2.3, 1.3, 1.1), 7.0, true)
		else:
			draw_line(a, b, Color(1.6, 0.6, 0.5, 0.22 + 0.4 * state * absf(sin(_age * 16.0))), 4.0, true)
	for k in up:
		draw_line(Vector2.ZERO, to_local(k.global_position), Color(1.4, 0.9, 0.5, 0.16), 3.0, true)
	var open := bare()
	draw_circle(Vector2.ZERO, 78.0, Color(0.22, 0.08, 0.10, 0.92), true, -1.0, true)
	for k in 3:
		var from := _turn * (3.0 if k % 2 else -2.2) + TAU * k / 3.0
		draw_arc(Vector2.ZERO, 82.0 - k * 17.0, from, from + PI * 1.3, 32, Color(2.0, 1.05, 0.5) if not open else Color(2.3, 0.55, 0.5), 6.0, true)
	draw_circle(Vector2.ZERO, 22.0 + 5.0 * sin(_age * 7.0), Color(2.2, 1.6, 1.0), true, -1.0, true)
	# health, above it
	draw_line(Vector2(-96, -124), Vector2(96, -124), Color(0.10, 0.06, 0.26, 0.85), 16.0, true)
	draw_line(Vector2(-92, -124), Vector2(-92.0 + 184.0 * clampf(_health / max_health, 0.0, 1.0), -124), Color(2.0, 0.9, 0.45), 8.0, true)
