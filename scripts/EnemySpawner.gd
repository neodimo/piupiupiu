extends Node2D
## Fills the arena the way an arcade arena shooter does: a steady trickle that
## appears anywhere on the field, and on top of it set pieces that grow over the
## first minute and a half.
##
## * Swarms: basic enemies pour out of one corner, later two, then all four.
## * Rows:   wave enemies race out from a stretch of wall, later the whole wall.
## * Packs:  smart enemies come out of a corner in a tight cluster.
##
## Nothing appears close to the ship, and every arrival glows first. The better
## the player shoots, the faster they come: a thin field speeds every stream up.

@export var emitter_scene: PackedScene
@export var enemy_scene: PackedScene
@export var enemy_wave_scene: PackedScene
@export var enemy_smart_scene: PackedScene
@export var boss_scene: PackedScene

## Seconds until the flow is at its fullest.
const RAMP := 90.0
## However long a run lasts, new arrivals wait while this many are on the field.
const MOST_ALIVE := 130
## Closest to the ship that anything may appear.
const CLEARANCE := 520.0
const CORNER_CLEARANCE := 640.0

## Each stream of arrivals: when it starts, then seconds between at the start of
## the run and at full flow.
const TRICKLE := {"first": 0.2, "slow": 0.52, "fast": 0.24}
const SWARM := {"first": 4.5, "slow": 8.0, "fast": 3.6}
const ROW := {"first": 10.0, "slow": 9.0, "fast": 4.5}
const PACK := {"first": 22.0, "slow": 11.0, "fast": 5.5}

var _elapsed: float = 0.0
var _next_trickle: float = TRICKLE.first
var _next_swarm: float = SWARM.first
var _next_row: float = ROW.first
var _next_pack: float = PACK.first
var _next_boss_time: float = 150.0

func _physics_process(delta: float) -> void:
	if not GameSession.is_running:
		return
	_elapsed += delta
	if Settings.enemy_boss_enabled and boss_scene != null and _elapsed >= _next_boss_time:
		_spawn_boss()
		_next_boss_time += 150.0
	var alive := get_tree().get_node_count_in_group("enemies")
	# Clear the field and it fills again faster; let it fill up and it waits.
	var want := lerpf(12.0, 55.0, flow())
	var hurry := delta * 1.3 * clampf(1.0 - alive / want, 0.0, 1.0)
	_next_trickle -= hurry
	_next_swarm -= hurry
	_next_row -= hurry
	_next_pack -= hurry
	var room := alive < mini(roundi(lerpf(32.0, 120.0, flow())), MOST_ALIVE)
	if _elapsed >= _next_trickle:
		_next_trickle = _elapsed + _wait(TRICKLE)
		if room:
			_trickle()
	if _elapsed >= _next_swarm:
		_next_swarm = _elapsed + _wait(SWARM)
		if room and Settings.enemy_basic_enabled:
			_swarm()
	if _elapsed >= _next_row:
		_next_row = _elapsed + _wait(ROW)
		if room and Settings.enemy_wave_enabled:
			_row()
	if _elapsed >= _next_pack:
		_next_pack = _elapsed + _wait(PACK)
		if room and Settings.enemy_smart_enabled:
			_pack()

## How far the run has built up: 1 after a minute and a half, then still growing
## for another 45 seconds.
func flow() -> float:
	return clampf(_elapsed / RAMP, 0.0, 1.5)

func _wait(beat: Dictionary) -> float:
	return lerpf(beat.slow, beat.fast, flow()) * randf_range(0.8, 1.2)

## One or two loose enemies somewhere on the field. Mostly basic ones; the
## others join in once their set piece has shown what they do.
func _trickle() -> void:
	for i in (2 if randf() < 0.15 + 0.35 * flow() else 1):
		var r := randf()
		if _elapsed > PACK.first and r < 0.05 + 0.07 * flow() and Settings.enemy_smart_enabled:
			add_sibling(_pod(enemy_smart_scene, _open_spot(), Vector2.DOWN, 1))
		elif _elapsed > 4.0 and r < 0.24 and Settings.enemy_wave_enabled:
			var way: Vector2 = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT].pick_random()
			add_sibling(_pod(enemy_wave_scene, _open_spot(), way, 1))
		elif Settings.enemy_basic_enabled:
			add_sibling(_pod(enemy_scene, _open_spot(), Vector2.DOWN, 1))

func _swarm() -> void:
	var corners := _corners()
	corners.resize(mini(corners.size(), 1 if _elapsed < 30.0 else 2 if _elapsed < 60.0 else 4))
	var each := roundi(lerpf(7.0, 16.0, flow()))
	for corner: Vector2 in corners:
		var pod := _pod(enemy_scene, corner, -corner.normalized(), each)
		pod.stream = 0.06
		pod.fan = 0.75
		pod.eject_speed = 1100.0
		add_sibling(pod)

func _pack() -> void:
	var corner: Vector2 = _corners()[0]
	var pod := _pod(enemy_smart_scene, corner, -corner.normalized(), roundi(lerpf(2.0, 7.0, flow())))
	pod.stream = 0.05
	pod.fan = 0.35
	pod.eject_speed = 1000.0
	add_sibling(pod)

## A comb of wave enemies along the wall furthest from the ship: about half of it
## at first, all of it once the flow is full.
func _row() -> void:
	const GAP := 128.0
	const PER_POD := 4
	var ship := _ship()
	var sideways := randf() < 0.5
	var inner := Arena.inner()
	var along := inner.y if sideways else inner.x
	var way := Vector2.LEFT if sideways else Vector2.UP
	if (ship.x > 0.0) if sideways else (ship.y > 0.0):
		way = -way
	var length := along * 2.0 * minf(1.0, lerpf(0.5, 1.0, flow()))
	var pods := maxi(1, floori(minf(length / GAP, 14.0) / PER_POD))
	var middle := randf_range(-1.0, 1.0) * maxf(0.0, along - pods * PER_POD * GAP * 0.5)
	for i in pods:
		var off := middle + (i - (pods - 1) * 0.5) * PER_POD * GAP
		var at := -way * inner + Vector2(0.0, off) if sideways else -way * inner + Vector2(off, 0.0)
		var pod := _pod(enemy_wave_scene, at, way, PER_POD)
		pod.elongated = true
		pod.spread = GAP
		pod.warn_time = 0.55
		add_sibling(pod)

func _spawn_boss() -> void:
	var boss := boss_scene.instantiate() as Node2D
	boss.position = Vector2(-signf(_ship().x + 0.01) * Arena.half.x, randf_range(-0.45, 0.45) * Arena.half.y)
	add_sibling(boss)

## A pod, not yet in the tree: the caller may still change it.
func _pod(scene: PackedScene, at: Vector2, way: Vector2, count: int) -> Emitter:
	var pod := emitter_scene.instantiate() as Emitter
	pod.position = at
	pod.enemy_scene = scene
	pod.eject_dir = way
	pod.count = count
	pod.eject_speed = 0.0
	pod.warn_time = 0.4
	pod.tint = {enemy_wave_scene: Color(1.8, 0.9, 2.0), enemy_smart_scene: Color(1.0, 1.6, 2.4)}.get(scene, Color(1.4, 1.9, 1.2))
	return pod

func _ship() -> Vector2:
	return Player.instance.global_position if Player.instance else Vector2.ZERO

## Anywhere on the field that is not close to the ship.
func _open_spot() -> Vector2:
	var inner := Arena.inner()
	var best := Vector2.ZERO
	for i in 6:
		var at := Vector2(randf_range(-inner.x, inner.x), randf_range(-inner.y, inner.y))
		if at.distance_to(_ship()) > best.distance_to(_ship()) or i == 0:
			best = at
		if best.distance_to(_ship()) >= CLEARANCE:
			break
	return best

## The corners, shuffled, without any the ship is sitting in.
func _corners() -> Array:
	var inner := Arena.inner() - Vector2(24.0, 24.0)
	var all := [inner, -inner, Vector2(inner.x, -inner.y), Vector2(-inner.x, inner.y)]
	all.shuffle()
	return all.filter(func(c: Vector2): return c.distance_to(_ship()) >= CORNER_CLEARANCE)
