class_name Opening
extends Node2D
## The first half minute of the first run, played and never told. Nothing can hurt
## the ship and no time passes until it is over; each step waits for the player.
##
##   1. An empty field and a trail of bits. A ghost finger shows the drag, only
##      while nobody is steering.
##   2. One sleeping enemy, so the gun is seen doing its work; then two; then five
##      side by side, which is what more than one shot is good for.
##   3. That fills the bar, and the first two cards come up.
##   4. The new ability works alone on a few slow enemies, before the gun joins in.

signal over

const FAR := 470.0
const BITS := 7
const REST := 0.9                # seconds of peace between one lot and the next

var run: EvolveRun
var _ship: Player
var _step := 0
var _t := 0.0                    # seconds into the step
var _idle := 0.0
var _flown := 0.0
var _waits := false
var _was := Vector2.ZERO
var _finger: Finger
var _bits: Array[Node] = []
var _sleepers: Array[Node] = []
var _healths: Array[float] = []
var _chose := false

func _ready() -> void:
	_ship = run.arsenal.ship
	_was = _ship.global_position
	run.director.hold = true
	run.arsenal.quiet = true
	run.arsenal.safe_for = 1e9
	run.cards.chosen.connect(func(_id: String): _chose = true)
	_finger = Finger.new()
	_finger.opening = self
	run.hud.add_child(_finger)
	run.cards.visibility_changed.connect(_finger.lift)
	get_parent().child_entered_tree.connect(_name_it)
	_lay_bits.call_deferred()

func ship_at() -> Vector2:
	return _ship.global_position

## 0 while the player steers, up to 1 while the ship has been left alone.
func lost() -> float:
	return smoothstep(0.7 if _step == 0 and _flown < 40.0 else 3.5, 4.5 if _step > 0 or _flown > 40.0 else 1.3, _idle) if _step < 3 and not run.cards.visible else 0.0

func _next() -> void:
	_step += 1
	_t = 0.0
	_waits = _step in [2, 3]

## True once, after a moment of peace.
func _due() -> bool:
	if not _waits or _t < REST:
		return false
	_waits = false
	return true

func _physics_process(delta: float) -> void:
	_t += delta
	var moved := _ship.global_position.distance_to(_was)
	_was = _ship.global_position
	_flown += moved
	_idle = 0.0 if moved > 1.0 else _idle + delta
	_bits = _bits.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	_sleepers = _sleepers.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion())
	match _step:
		0:   # find out how to fly, with something to fly to
			if _bits.is_empty() or _flown > 1500.0:
				_next()
				_put(1, 1300.0, 0.0)
		1:   # look at it first, then shoot
			if _t > 0.9:
				run.arsenal.quiet = false
				run.hud.wake()
			if _t > 1.2 and _sleepers.is_empty():
				_next()
		2:
			if _due():
				_put(2, 600.0, 0.0)
			elif _t > REST + 1.0 and _sleepers.is_empty():
				_next()
		3:   # the last of them fills the bar, which deals the cards
			if _due():
				_put(5, 260.0, 0.14)
			elif _chose:
				_next()
				run.arsenal.quiet = true
				run.arsenal.show_off(run.build.slots()[-1], 60.0)
				run.arsenal.lull = 0.0
			elif _t > REST + 1.0 and _sleepers.is_empty() and not run.cards.visible:
				run.first_cards()
		4:
			if _t > 0.6 and _sleepers.is_empty() and not has_meta("sent"):
				set_meta("sent", true)
				_ring_of(6)
			elif _t > 1.6 and has_meta("sent") and (_sleepers.is_empty() or _t > 9.0):
				_finish()

func _finish() -> void:
	run.arsenal.quiet = false
	run.arsenal.solo_for = 0.0
	run.arsenal.safe_for = 2.0
	_finger.queue_free()
	over.emit()
	queue_free()

## A line of bits that starts beside the ship and leads round it.
func _lay_bits() -> void:
	for k in BITS:
		var b := MultBit.new()
		b.lifetime = 1e9
		b.pickup_range = 130.0
		b.position = _ship.global_position + Vector2.from_angle(-PI * 0.5 + k * 0.42) * (210.0 + 26.0 * k)
		b.position = Arena.keep_in(b.position)
		b.launch(Vector2(0.01, 0.0))
		get_parent().add_child(b)
		_bits.append(b)

## `count` enemies side by side, ahead of the ship and towards the open field.
## They sleep: they stay where they are, or drift at `pace` of their speed.
func _put(count: int, health: float, pace: float) -> void:
	var here := _ship.global_position
	var way := Vector2.UP
	for turn in 8:   # where there is most room for them
		var w := Vector2.UP.rotated(TAU * turn / 8.0)
		if Arena.keep_in(here + w * (FAR + 90.0)).distance_to(here + w * (FAR + 90.0)) < 1.0:
			way = w
			break
	for k in count:
		var off := (k - (count - 1) * 0.5)
		var at := here + way.rotated(off * (0.95 if count == 2 else 0.21)) * FAR
		_wake_up(Arena.keep_in(at), health, pace)

func _ring_of(count: int) -> void:
	for k in count:
		_wake_up(Arena.keep_in(_ship.global_position + Vector2.from_angle(TAU * k / count + 0.3) * 430.0), 40.0, 0.55)

func _wake_up(at: Vector2, health: float, pace: float) -> void:
	var pod: Emitter = run.director._pod(run.director.enemy_scene, at, Vector2.UP, 1)
	pod.warn_time = 0.45
	pod.haste = pace
	pod.position = at
	_sleepers.append(pod)   # until its enemy is out, the pod stands for it
	get_parent().add_child(pod)
	_healths.append(health)

## The next enemies to come out are the ones that were just put there.
func _name_it(n: Node) -> void:
	if n is Area2D and "max_health" in n and not _healths.is_empty():
		n.set("max_health", _healths.pop_front())
		_sleepers.append(n)

## A fingertip that presses, drags and lets go, low on the screen where a thumb
## would be, while a faint copy of the ship does what the ship would do.
class Finger extends Control:
	const LOOP := 2.2
	var opening: Opening
	var _t := 0.0
	var _a := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	## The game stands still while the cards are out, and this with it.
	func lift() -> void:
		_a = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, LOOP)
		if is_instance_valid(opening):
			_a = move_toward(_a, opening.lost(), delta * 4.0)
		queue_redraw()

	func _draw() -> void:
		if _a <= 0.01 or not is_instance_valid(opening):
			return
		var pane: Rect2 = ScreenLayout.actions if ScreenLayout.split else ScreenLayout.column
		var from := Vector2(pane.get_center().x - 90.0, pane.end.y - pane.size.y * (0.30 if not ScreenLayout.split else 0.42))
		var press := smoothstep(0.05, 0.3, _t) * (1.0 - smoothstep(1.75, 2.0, _t))
		var go := ease(clampf((_t - 0.4) / 1.1, 0.0, 1.0), -2.0)
		var bend := func(s: float) -> Vector2: return Vector2(200.0 * s, -150.0 * s + 40.0 * sin(s * PI))
		var tip: Vector2 = from + bend.call(go)
		var a := _a * press
		# where it was put down, and the way it went
		draw_arc(from, 58.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35 * a), 4.0, true)
		var line := PackedVector2Array()
		for k in 13:
			line.append(from + bend.call(go * k / 12.0))
		if go > 0.03:
			draw_polyline(line, Color(1, 1, 1, 0.4 * a), 10.0, true)
		# a fingertip: a soft round pad with a nail's curve
		draw_circle(tip, 46.0, Color(1, 1, 1, 0.22 * a), true, -1.0, true)
		draw_circle(tip, 32.0, Color(1, 1, 1, 0.92 * a), true, -1.0, true)
		draw_arc(tip, 21.0, PI * 1.15, PI * 1.85, 16, Color(0.35, 0.25, 0.6, 0.6 * a), 4.0, true)
		# the ship that would follow
		var to_screen := get_viewport().canvas_transform
		var ship: Vector2 = to_screen * opening.ship_at()
		var ghost: Vector2 = ship + (bend.call(go) as Vector2) * 1.25
		var art: Texture2D = Demo._SHIP
		for k in 4:
			var p: Vector2 = ship + (bend.call(go * (1.0 - k * 0.12)) as Vector2) * 1.25
			draw_texture_rect(art, Rect2(p - Vector2(62, 62), Vector2(124, 124)), false, Color(1, 1, 1, a * (0.6 if k == 0 else 0.12) * smoothstep(0.02, 0.2, go)))
