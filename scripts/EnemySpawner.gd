extends Node2D
## Plays a run's Ramp: waves that build up, peak in one or more set pieces, and
## give a breather. All the numbers are in Ramp.gd.
##
## * SWARM   basic enemies pour out of one corner. PINCER: two opposite corners.
##           CORNERS: all four.
## * ROW     wave enemies race out of a stretch of wall. CROSS: from two walls at
##           right angles. COMB: a whole wall.
## * PACK    a tight cluster of dodgers from a corner. HUNT: from two corners.
## * RING    basic enemies close in from all round the ship, with one way out.
##
## Nothing appears close to the ship, and every arrival glows first.

## A peak begins, with the number of the wave. For banners, music and tests.
signal peaked(wave: int)

@export var emitter_scene: PackedScene
@export var enemy_scene: PackedScene
@export var enemy_wave_scene: PackedScene
@export var enemy_smart_scene: PackedScene
@export var boss_scene: PackedScene
@export var ramp: Ramp = Ramp.new()

## Closest to the ship that anything may appear.
const CLEARANCE := 520.0
const CORNER_CLEARANCE := 640.0
const RING_RADIUS := 600.0

enum Phase { BUILD, PEAK, BREATHER }

var wave: int = 0
var phase: Phase = Phase.BUILD

var _elapsed: float = 0.0
var _phase_time: float = 0.0
var _trickle_due: float = 0.0
var _queue: Array[Ramp.Piece] = []
var _next_piece: float = 0.0
var _last_piece: int = -1
var _shown_wave := false
var _shown_smart := false
var _next_boss: float = -1.0

func _physics_process(delta: float) -> void:
	if not GameSession.is_running:
		return
	_elapsed += delta
	_phase_time += delta
	var alive := get_tree().get_node_count_in_group("enemies")
	match phase:
		Phase.BUILD:
			_trickle(delta, alive)
			var over := _phase_time - Ramp.at(ramp.build, _elapsed)
			if over >= (ramp.mercy if in_trouble(alive) else 0.0):
				_enter(Phase.PEAK)
				_plan_peak()
		Phase.PEAK:
			_trickle(delta, alive)
			_next_piece -= delta
			if _next_piece <= 0.0 and alive < ramp.most_alive:
				if _queue.is_empty():
					_enter(Phase.BREATHER)
				else:
					_play(_queue.pop_front())
					_next_piece = Ramp.at(ramp.stagger, _elapsed)
		Phase.BREATHER:
			var thin := alive <= Ramp.at(ramp.crowd, _elapsed, ramp.crowd_beyond) * ramp.breather_share
			if _phase_time >= Ramp.at(ramp.breather_least if thin else ramp.breather_most, _elapsed):
				_enter(Phase.BUILD)

## True while far more is on the field than the build-up asks for.
func in_trouble(alive: int) -> bool:
	return alive > Ramp.at(ramp.crowd, _elapsed, ramp.crowd_beyond) * ramp.trouble

func _enter(next: Phase) -> void:
	phase = next
	_phase_time = 0.0

## Keep the field at the crowd the ramp asks for, no faster than it allows.
func _trickle(delta: float, alive: int) -> void:
	var most := Ramp.at(ramp.trickle, _elapsed, ramp.trickle_beyond)
	_trickle_due = minf(_trickle_due + most * delta, 2.0)
	if _trickle_due < 1.0 or alive >= mini(roundi(Ramp.at(ramp.crowd, _elapsed, ramp.crowd_beyond)), ramp.most_alive):
		return
	_trickle_due -= 1.0
	var r := randf()
	if _shown_smart and r < ramp.trickle_smart and Settings.enemy_smart_enabled:
		add_sibling(_pod(enemy_smart_scene, _open_spot(), Vector2.DOWN, 1))
	elif _shown_wave and r > 1.0 - ramp.trickle_wave and Settings.enemy_wave_enabled:
		add_sibling(_pod(enemy_wave_scene, _open_spot(), _any_side(), 1))
	elif Settings.enemy_basic_enabled:
		add_sibling(_pod(enemy_scene, _open_spot(), Vector2.DOWN, 1))

func _plan_peak() -> void:
	wave += 1
	_queue.clear()
	_next_piece = 0.0
	peaked.emit(wave)
	if _next_boss < 0.0:
		_next_boss = ramp.boss_every
	if Settings.enemy_boss_enabled and boss_scene != null and _elapsed >= _next_boss:
		_next_boss += ramp.boss_every
		_spawn_boss()
		return
	if wave <= ramp.opening.size():
		_queue.append(ramp.opening[wave - 1])
		return
	for i in roundi(Ramp.at(ramp.pieces, _elapsed, ramp.pieces_beyond)):
		var pool: Array = ramp.allowed_from.keys().filter(func(p: int) -> bool: return ramp.allowed_from[p] <= _elapsed and p != _last_piece)
		_last_piece = pool.pick_random()
		_queue.append(_last_piece)

func _play(piece: Ramp.Piece) -> void:
	var size := Ramp.at(ramp.size, _elapsed, ramp.size_beyond)
	match piece:
		Ramp.Piece.SWARM: _swarm(1, roundi(6.0 * size))
		Ramp.Piece.PINCER: _swarm(2, roundi(4.5 * size))
		Ramp.Piece.CORNERS: _swarm(4, roundi(3.5 * size))
		Ramp.Piece.ROW: _row(randf() < 0.5, minf(1.0, 0.45 * size))
		Ramp.Piece.CROSS:
			_row(true, minf(0.8, 0.32 * size))
			_row(false, minf(0.8, 0.40 * size))
		Ramp.Piece.COMB: _row(randf() < 0.5, 1.0)
		Ramp.Piece.PACK: _pack(1, roundi(2.0 * size))
		Ramp.Piece.HUNT: _pack(2, roundi(1.6 * size))
		Ramp.Piece.RING: _ring(roundi(9.0 * size))

## `count` basic enemies out of each of `corners` corners.
func _swarm(corners: int, count: int) -> void:
	if Settings.enemy_basic_enabled:
		_from_corners(enemy_scene, corners, count, 0.06, 0.75, 1100.0)

func _pack(corners: int, count: int) -> void:
	_shown_smart = true
	if Settings.enemy_smart_enabled:
		_from_corners(enemy_smart_scene, corners, count, 0.05, 0.35, 1000.0)

func _from_corners(scene: PackedScene, corners: int, count: int, gap: float, fan: float, speed: float) -> void:
	for corner: Vector2 in _corners(corners):
		var pod := _pod(scene, corner, -corner.normalized(), count)
		pod.stream = gap
		pod.fan = fan
		pod.eject_speed = speed
		add_sibling(pod)

## Wave enemies along `share` of the wall furthest from the ship.
func _row(sideways: bool, share: float) -> void:
	const GAP := 128.0
	const PER_POD := 4
	_shown_wave = true
	if not Settings.enemy_wave_enabled:
		return
	var ship := _ship()
	var inner := Arena.inner()
	var along := inner.y if sideways else inner.x
	var way := Vector2.LEFT if sideways else Vector2.UP
	if (ship.x > 0.0) if sideways else (ship.y > 0.0):
		way = -way
	var pods := maxi(1, floori(along * 2.0 * share / GAP / PER_POD))
	var middle := randf_range(-1.0, 1.0) * maxf(0.0, along - pods * PER_POD * GAP * 0.5)
	for i in pods:
		var off := middle + (i - (pods - 1) * 0.5) * PER_POD * GAP
		var at := -way * inner + Vector2(0.0, off) if sideways else -way * inner + Vector2(off, 0.0)
		var pod := _pod(enemy_wave_scene, at, way, PER_POD)
		pod.elongated = true
		pod.spread = GAP
		pod.warn_time *= 1.4
		add_sibling(pod)

## Basic enemies all round the ship, but for a quarter of the circle. The way out
## is towards the middle of the field.
func _ring(count: int) -> void:
	if not Settings.enemy_basic_enabled:
		return
	var ship := _ship()
	var out := (-ship).angle() if ship.length() > 50.0 else randf_range(0.0, TAU)
	for i in count:
		var way := Vector2.from_angle(out + TAU * (0.125 + 0.75 * (i + 0.5) / count))
		var at := ship + way * RING_RADIUS
		# Where the field ends first there is no room for one.
		if Arena.keep_in(at).distance_to(at) > 1.0:
			continue
		var pod := _pod(enemy_scene, at, -way, 1)
		pod.warn_time *= 1.5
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
	pod.warn_time = 0.4 * Ramp.at(ramp.warn, _elapsed)
	pod.haste = Ramp.at(ramp.haste, _elapsed, ramp.haste_beyond)
	pod.tint = {enemy_wave_scene: Color(1.8, 0.9, 2.0), enemy_smart_scene: Color(1.0, 1.6, 2.4)}.get(scene, Color(1.4, 1.9, 1.2))
	return pod

func _ship() -> Vector2:
	return Player.instance.global_position if Player.instance else Vector2.ZERO

func _any_side() -> Vector2:
	return [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT].pick_random()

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

## Up to `count` corners, without any the ship is sitting in. Two are opposite
## each other when they can be.
func _corners(count: int) -> Array[Vector2]:
	var inner := Arena.inner() - Vector2(24.0, 24.0)
	var all: Array[Vector2] = [inner, -inner, Vector2(inner.x, -inner.y), Vector2(-inner.x, inner.y)]
	if randf() < 0.5:
		all = [all[2], all[3], all[0], all[1]]
	if randf() < 0.5:
		all = [all[1], all[0], all[3], all[2]]
	var free := all.filter(func(c: Vector2) -> bool: return c.distance_to(_ship()) >= CORNER_CLEARANCE)
	return free.slice(0, count)
