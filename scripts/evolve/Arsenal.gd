class_name Arsenal
extends Node2D
## Everything the ship can do in an Evolve run. One node owns every shot, dart,
## wave, well and spark of lightning and draws them in a few batches, because
## hundreds of small nodes would cost far more than the fight itself.
##
## This node draws wide, soft things under the enemies. `Front` draws thin,
## bright things and anything that can hurt the ship on top of them, so a crowd
## stays readable however much is going on.
##
## It runs after the enemies have moved, so it can slow them, freeze them and
## drag them about without any enemy having to know.

signal hull_changed(hull: int, most: int)
signal downed

const SHIP := 30.0               # the ship's own hit circle
const FOE := 42.0                # an ordinary enemy's
const CELL := 170.0
## What each shot of a wider fan keeps of its bite: more shots, not a free win.
const FAN_SHARE := [1.0, 0.80, 0.70, 0.62, 0.56, 0.52]
const TICK := 0.1                # steady damage is dealt in ticks, not every frame

class Shot:
	var at: Vector2
	var dir: Vector2
	var speed := 2600.0
	var damage := 50.0
	var pierce := 0
	var life := 1.1
	var long := 22.0
	var tint := Color(0.75, 1.5, 2.2)
	var splits := false
	var gone := false
	var seen := {}

class Dart:
	var at: Vector2
	var vel: Vector2
	var prey: Node2D
	var damage := 45.0
	var stitches := 0
	var life := 2.4
	var seen := {}

## Neighbouring shots of one volley, joined by lightning.
class Wall:
	var shots: Array[Shot] = []
	var seen := {}

class Wave:
	var at: Vector2
	var r := 40.0
	var reach := 300.0
	var damage := 45.0
	var tint: Color
	var seen := {}

class Pit:
	var at: Vector2
	var r := 300.0
	var life := 1.8
	var age := 0.0
	var damage := 45.0

class Bolt:
	var points: PackedVector2Array
	var tint: Color
	var life := 0.13

## A slow, round shot from an enemy.
class Seed:
	var at: Vector2
	var vel: Vector2
	var life := 6.0

var build: Build
var ship: Player
var grid: Node2D
var twin: EchoTwin
## Shared multipliers: the build's cores times the Hangar's upgrades.
var power := 1.0
var reach := 1.0
var ready_rate := 1.0            # how fast abilities recharge
var fire_period := 0.14
var hull := 3
var hull_most := 3
var second_wind := false
## A new ability's own moment: for this long it works alone, and everything that
## moves is held back, so it can be seen what it does.
var solo := ""
var solo_for := 0.0
var lull := 0.0
var quiet := false               # the gun holds its fire
## When each ability last did something, for the display.
var acts := {}
var safe_for := 0.0              # seconds left in which nothing can hurt the ship
var seeds: Array[Seed] = []
## Damage dealt by each ability, for balance runs.
var tally := {}

var _foes: Array[Node2D] = []
var _at := PackedVector2Array()
var _r := PackedFloat32Array()
var _id := PackedInt64Array()
var _gone := PackedByteArray()
var _cells := {}
var _was := {}                   # enemy id -> where it was last step
var _ice := {}                   # enemy id -> seconds of frost left
var _cut := {}                   # enemy id -> when blades may cut it again
var _clock := 0.0
var _tick := 0.0

var _shots: Array[Shot] = []
var _darts: Array[Dart] = []
var _walls: Array[Wall] = []
var _waves: Array[Wave] = []
var _pits: Array[Pit] = []
var _bolts: Array[Bolt] = []
var _bursts: Array[Dictionary] = []
var _decoys: Array[Node2D] = []

var _spin := 0.0
var _volley := 0
var _arc_rest := 0.0
var _dart_rest := 1.0
var _drone_rest: Array[float] = [0.1, 0.2, 0.3, 0.4, 0.5]
var _hive_rest := 0.0
var _nova_rest := 1.5
var _pit_rest := 2.0
var _heat := 0.0                 # how close Comet is to catching fire, 0 to 1
var _lit := 0.0                  # seconds of fire left
var _blade_grow := 1.0
var _drone_grow := 0.0
var _front: Front

class Decoy extends Node2D:
	var dir := Vector2.UP

func _ready() -> void:
	process_physics_priority = 20
	_front = Front.new()
	_front.arsenal = self
	_front.z_index = 8
	add_child(_front)
	refresh()

## Work out the shared numbers again after the build has changed.
func refresh() -> void:
	power = (1.0 + 0.18 * build.level("amplify")) * (1.0 + 0.05 * Evolve.has("guns")) * (1.45 if build.level("glass") else 1.0)
	reach = (1.0 + 0.15 * build.level("reach")) * (1.0 + 0.04 * Evolve.has("reach"))
	ready_rate = (1.0 + 0.16 * build.level("haste")) * (1.0 + 0.04 * Evolve.has("haste"))
	fire_period = 0.14 / (1.0 + 0.18 * build.level("overcharge"))
	var wake := build.level("wake")
	if grid != null:
		grid.paint_sheet = 0.20 if wake > 0 else 0.06
	ship.soften(1.0 if wake > 0 else 0.4)
	if wake > 0 and grid != null:
		grid.paint_time = 1.0 + 0.22 * wake
		if build.has("black_ice"):
			grid.paint_colors = PackedColorArray([Color(0.60, 0.85, 1.15), Color(0.62, 1.05, 1.60), Color(0.50, 1.10, 1.70), Color(0.45, 0.85, 1.75), Color(0.75, 1.30, 1.75)])
		else:
			grid.paint_colors = PackedColorArray([Color(1.00, 0.36, 0.14), Color(1.35, 0.42, 0.18), Color(1.40, 0.32, 0.42), Color(1.05, 0.40, 1.20), Color(0.62, 1.25, 1.70)])

## Show a new ability by itself.
func show_off(id: String, seconds: float) -> void:
	solo = id
	solo_for = seconds
	lull = maxf(lull, seconds)
	safe_for = maxf(safe_for, seconds + 0.5)
	_dart_rest = 0.25
	_nova_rest = 0.3
	_pit_rest = 0.2
	for k in _drone_rest.size():
		_drone_rest[k] = 0.15 + 0.1 * k

## Whether an ability may work right now, or another one has the stage.
func _may(id: String) -> bool:
	return solo_for <= 0.0 or solo == id

func _act(id: String) -> void:
	acts[id] = _clock

## Without Wake the ship's colour stays a thin glow, or it would hide the shots.
func paint_width() -> float:
	var wake := build.level("wake")
	return 0.62 if wake == 0 else (1.0 + 0.06 * wake) * sqrt(reach) * (1.55 if burning() and build.has("sunstreak") else 1.0)

func burning() -> bool:
	return _lit > 0.0

func _physics_process(delta: float) -> void:
	_clock += delta
	var was_safe := safe_for > 0.0 or burning()
	safe_for = maxf(0.0, safe_for - delta)
	solo_for = maxf(0.0, solo_for - delta)
	lull = maxf(0.0, lull - delta)
	_gather()
	if ship.is_alive():
		_move_foes(delta)
		_comet(delta)
		_halo(delta)
		_drones(delta)
		_launch_darts(delta)
		_nova(delta)
		_well(delta)
		_tick += delta
		if _tick >= TICK:
			_tick -= TICK
			_steady()
	if was_safe and safe_for <= 0.0 and not burning() and ship.is_alive():
		# Anything still touching the ship when its safety runs out gets its hit.
		for a in ship.get_overlapping_areas():
			if a.is_in_group("enemies"):
				ship.hit()
				break
	_fly_shots(delta)
	_fly_walls()
	_fly_darts(delta)
	_grow_waves(delta)
	_pull(delta)
	_fly_seeds(delta)
	_go_off()
	_fade(delta)
	_remember()
	queue_redraw()
	_front.queue_redraw()

# --- enemies ---------------------------------------------------------------

## Look at every enemy once a step. New arrivals can neither hurt nor be hurt.
func _gather() -> void:
	_foes.clear()
	_at.clear()
	_r.clear()
	_id.clear()
	_cells.clear()
	for e: Node2D in get_tree().get_nodes_in_group("enemies"):
		if e.is_queued_for_deletion() or not e.monitorable:
			continue
		var i := _foes.size()
		var p := e.global_position
		_foes.append(e)
		_at.append(p)
		_r.append(e.get_meta("r", FOE))
		_id.append(e.get_instance_id())
		var c := Vector2i((p / CELL).floor())
		if _cells.has(c):
			_cells[c].append(i)
		else:
			_cells[c] = [i]
	_gone.resize(_foes.size())
	_gone.fill(0)

## Indices of the living enemies within `r` of a point, their size included.
func _near(p: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var wide := r + 100.0
	var a := Vector2i(((p - Vector2(wide, wide)) / CELL).floor())
	var b := Vector2i(((p + Vector2(wide, wide)) / CELL).floor())
	if (b.x - a.x + 1) * (b.y - a.y + 1) > _cells.size():
		for i in _foes.size():
			if _gone[i] == 0 and p.distance_to(_at[i]) < r + _r[i]:
				out.append(i)
		return out
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var there: Variant = _cells.get(Vector2i(x, y))
			if there != null:
				for i: int in there:
					if _gone[i] == 0 and p.distance_to(_at[i]) < r + _r[i]:
						out.append(i)
	return out

func _nearest(p: Vector2, within: float, except := {}) -> int:
	var best := -1
	var best_d := within * within
	for i in _foes.size():
		if _gone[i] == 0:
			var d := p.distance_squared_to(_at[i])
			if d < best_d and not except.has(_id[i]):
				best_d = d
				best = i
	return best

func _is_boss(i: int) -> bool:
	return _foes[i].is_in_group("bosses")

func hurt(i: int, damage: float, by: String) -> void:
	if _gone[i] != 0:
		return
	var e := _foes[i]
	if not is_instance_valid(e) or e.is_queued_for_deletion():
		_gone[i] = 1
		return
	damage *= power
	var cold := build.level("frost")
	if cold > 0 and _at[i].distance_to(ship.global_position) < _frost_r():
		damage *= 1.0 + 0.08 * cold
	tally[by] = tally.get(by, 0.0) + damage
	if by in ["halo", "frost", "wake", "comet"]:
		_act(by)
	e.take_damage(damage)
	if e.is_queued_for_deletion():
		_gone[i] = 1
		if _ice.has(_id[i]):
			_burst(_at[i], 170.0 * reach, 55.0, Color(0.55, 1.25, 1.8), "shatter")

## A blast that goes off next, so that one blast setting off another never runs
## away with itself inside a single step.
func _burst(at: Vector2, r: float, damage: float, tint: Color, by: String) -> void:
	if _bursts.size() < 40:
		_bursts.append({"at": at, "r": r, "damage": damage, "tint": tint, "by": by})

func _go_off() -> void:
	var now := _bursts
	_bursts = []
	for b in now:
		var w := Wave.new()
		w.at = b.at
		w.r = b.r * 0.55
		w.reach = b.r
		w.tint = b.tint
		w.damage = 0.0
		if _waves.size() < 26:
			_waves.append(w)
		if b.r > 200.0:
			grid.disturb(b.at, 2600.0, b.r)
		for i in _near(b.at, b.r):
			hurt(i, b.damage, b.by)
		_clear_seeds(b.at, b.r)

func _freeze(i: int, seconds: float) -> void:
	if _is_boss(i):
		return
	_ice[_id[i]] = maxf(_ice.get(_id[i], 0.0), seconds)

func _frost_r() -> float:
	return (230.0 + 42.0 * build.level("frost")) * reach

## Hold back whatever is cold or frozen: each enemy has just moved itself, and
## gets to keep only part of that step.
func _move_foes(delta: float) -> void:
	for id: int in _ice.keys():
		_ice[id] -= delta
		if _ice[id] <= 0.0:
			_ice.erase(id)
	var cold := build.level("frost")
	if cold == 0 and _ice.is_empty() and lull <= 0.0:
		return
	# The hold lets go smoothly.
	var held := lerpf(1.0, 0.22, smoothstep(0.0, 0.7, lull))
	var keep := 1.0 - (0.28 + 0.08 * cold) if cold > 0 else 1.0
	var r := _frost_r()
	for i in _foes.size():
		var part := 1.0
		if _ice.has(_id[i]):
			part = 0.05
		elif cold > 0 and _at[i].distance_to(ship.global_position) < r:
			part = maxf(keep, 0.7) if _is_boss(i) else keep
		part *= held
		if part < 1.0 and _was.has(_id[i]):
			_place(i, (_was[_id[i]] as Vector2).lerp(_at[i], part))

func _place(i: int, p: Vector2) -> void:
	_at[i] = Arena.keep_in(p)
	_foes[i].global_position = _at[i]

func _remember() -> void:
	_was.clear()
	for i in _foes.size():
		if _gone[i] == 0:
			_was[_id[i]] = _at[i]

# --- shots -----------------------------------------------------------------

## One volley at the enemy nearest to `from`. The twin fires these too, so the
## whole gun build counts double with it.
func volley(from: Vector2, share := 1.0) -> void:
	var mirrored := twin != null and twin.is_up() and from.distance_to(twin.at()) < 1.0
	if quiet or not (_may("fan") or _may("lance") or _may("arc") or solo == "twin" and mirrored):
		return
	var prey := ship._nearest_enemy_to(from)
	if prey == null:   # nothing to shoot at, so it is plain what the shots are for
		return
	_act("twin" if mirrored else "fan")
	if not mirrored:
		_act("lance")
	var ahead := (prey.global_position - from).normalized() if prey != null else Vector2.UP
	var count := 1 + build.level("fan")
	var lance := build.level("lance")
	var mine: Array[Shot] = []
	for i in count:
		var s := Shot.new()
		s.at = from
		s.dir = ahead.rotated((i - (count - 1) * 0.5) * 0.13)
		s.damage = 50.0 * share * (1.0 + 0.10 * lance) * FAN_SHARE[count - 1]
		s.pierce = maxi([0, 1, 2, 3, 4, 5][lance], 2 if build.has("stormfront") else 0)
		s.long = 24.0 + 11.0 * lance
		if lance > 0:
			s.speed = 3000.0
			s.tint = Color(0.55, 1.65, 1.75)
		if build.has("prism"):
			s.splits = true
			s.tint = Color.from_hsv(0.5 + 0.42 * i / maxf(count - 1, 1.0), 0.55, 1.9)
		mine.append(s)
	_shots.append_array(mine)
	_volley += 1
	if build.has("stormfront") and _volley % 2 == 0 and count > 1:
		var w := Wall.new()
		w.shots = mine
		_walls.append(w)
	# Dodging enemies watch for shots. One stand-in for the volley is enough.
	var d := Decoy.new()
	d.dir = ahead
	d.global_position = from
	d.add_to_group("shots")
	get_parent().add_child(d)
	_decoys.append(d)

func _fly_shots(delta: float) -> void:
	var edge := Arena.half + Vector2(30.0, 30.0)
	var fresh: Array[Shot] = []
	for d: Node2D in _decoys.duplicate():
		d.global_position += (d as Decoy).dir * 2600.0 * delta
		if absf(d.global_position.x) > edge.x or absf(d.global_position.y) > edge.y:
			_decoys.erase(d)
			d.queue_free()
	var n := 0
	for s in _shots:
		n += 1
		var step := s.speed * delta
		s.life -= delta
		s.at += s.dir * step
		if s.life <= 0.0 or absf(s.at.x) > edge.x or absf(s.at.y) > edge.y:
			s.gone = true
			continue
		if (Engine.get_physics_frames() + n) % 5 == 0:
			grid.disturb(s.at, 92.0, 115.0)
		var home := Vector2i((s.at / CELL).floor())
		for y in range(home.y - 1, home.y + 2):
			for x in range(home.x - 1, home.x + 2):
				var there: Variant = _cells.get(Vector2i(x, y))
				if there == null or s.gone:
					continue
				for i: int in there:
					if _gone[i] != 0 or s.at.distance_to(_at[i]) > _r[i] + 10.0 + step * 0.4 or s.seen.has(_id[i]):
						continue
					_strike(s, i, fresh)
					if s.gone:
						break
	_shots = _shots.filter(func(s: Shot): return not s.gone)
	if _shots.size() < 340:
		_shots.append_array(fresh)

func _strike(s: Shot, i: int, fresh: Array[Shot]) -> void:
	s.seen[_id[i]] = true
	grid.disturb(_at[i], 420.0, 165.0)
	hurt(i, s.damage, "gun")
	if build.level("arc") > 0 and _arc_rest <= 0.0:
		_arc_rest = 0.05
		_chain(i)
	if s.splits:
		s.splits = false
		for k in 3:
			var c := Shot.new()
			c.at = s.at
			c.dir = s.dir.rotated((k - 1) * 0.62 + randf_range(-0.1, 0.1))
			c.damage = s.damage * 0.5
			c.life = 0.32
			c.long = 13.0
			c.tint = Color.from_hsv([0.92, 0.12, 0.47][k], 0.6, 1.8)
			c.seen = {_id[i]: true}
			fresh.append(c)
	if s.pierce <= 0:
		s.gone = true
	else:
		s.pierce -= 1

func _chain(from: int) -> void:
	_act("arc")
	var lv := build.level("arc")
	var seen := {_id[from]: true}
	var p := _at[from]
	var pts := PackedVector2Array([p])
	for j in [0, 1, 2, 3, 4, 5][lv]:
		var i := _nearest(p, 300.0 * reach, seen)
		if i < 0:
			break
		seen[_id[i]] = true
		_jag(pts, p, _at[i])
		p = _at[i]
		hurt(i, 16.0 + 6.0 * lv, "arc")
	if pts.size() > 1:
		_bolt(pts, Color(0.75, 1.15, 2.3))

func _jag(pts: PackedVector2Array, a: Vector2, b: Vector2) -> void:
	var side := (b - a).orthogonal() * 0.14
	for k in 3:
		pts.append(a.lerp(b, (k + 1) / 4.0) + side * randf_range(-1.0, 1.0))
	pts.append(b)

func _bolt(pts: PackedVector2Array, tint: Color, life := 0.13) -> void:
	if _bolts.size() < 40:
		var b := Bolt.new()
		b.points = pts
		b.tint = tint
		b.life = life
		_bolts.append(b)

## Stormfront: whatever a link between two shots sweeps over is struck once.
func _fly_walls() -> void:
	for w in _walls:
		for k in w.shots.size() - 1:
			var a := w.shots[k]
			var b := w.shots[k + 1]
			if a.gone or b.gone or a.at.distance_squared_to(b.at) > 330.0 * 330.0:
				continue
			for i in _near((a.at + b.at) * 0.5, a.at.distance_to(b.at) * 0.5 + 24.0):
				if w.seen.has(_id[i]):
					continue
				if Geometry2D.get_closest_point_to_segment(_at[i], a.at, b.at).distance_to(_at[i]) < _r[i] + 24.0:
					w.seen[_id[i]] = true
					hurt(i, 46.0, "stormfront")
	_walls = _walls.filter(func(w: Wall): return w.shots.any(func(s: Shot): return not s.gone))

# --- darts -----------------------------------------------------------------

func _launch_darts(delta: float) -> void:
	var lv := build.level("seekers")
	if lv == 0 or not _may("seekers"):
		return
	_dart_rest -= delta * ready_rate
	if _dart_rest <= 0.0:
		_act("seekers")
		_dart_rest = 1.25 if build.has("threader") else 1.6
		var back := -ship.heading()
		var count: int = [0, 2, 3, 4, 6, 8][lv]
		for k in count:
			_dart(ship.global_position, back.rotated((k - (count - 1) * 0.5) * 0.42), 46.0 + 7.0 * lv)
	if build.has("hive"):
		_hive_rest -= delta * ready_rate
		if _hive_rest <= 0.0 and not _foes.is_empty():
			_hive_rest = 0.17
			var k := randi() % maxi(1, build.level("drones"))
			var p := drone_at(k)
			_dart(p, (p - ship.global_position).normalized(), 40.0)

func _dart(at: Vector2, way: Vector2, damage: float) -> void:
	if _darts.size() > 70:
		return
	var d := Dart.new()
	d.at = at
	d.vel = way * randf_range(850.0, 1100.0)
	d.damage = damage
	d.stitches = 4 if build.has("threader") else 0
	_darts.append(d)

func _fly_darts(delta: float) -> void:
	for d in _darts:
		d.life -= delta
		if not is_instance_valid(d.prey) or d.prey.is_queued_for_deletion():
			d.prey = null
			var i := _nearest(d.at + d.vel * 0.12, 1500.0, d.seen)
			if i >= 0:
				d.prey = _foes[i]
		if d.prey != null:
			var want := (d.prey.global_position - d.at).normalized() * 1550.0
			d.vel = d.vel.lerp(want, 1.0 - exp(-7.5 * delta))
		d.at += d.vel * delta
		for i in _near(d.at, 16.0):
			if d.seen.has(_id[i]):
				continue
			d.seen[_id[i]] = true
			d.prey = null
			hurt(i, d.damage, "darts")
			grid.disturb(d.at, 300.0, 140.0)
			if d.stitches <= 0:
				d.life = 0.0
				break
			d.stitches -= 1
			d.life = maxf(d.life, 0.8)
	_darts = _darts.filter(func(d: Dart): return d.life > 0.0)

# --- round the ship ----------------------------------------------------------

## Comet: a second or so at full speed sets the ship alight. While it burns
## nothing can hurt it, and it goes out with a blast.
func _comet(delta: float) -> void:
	var lv := build.level("comet")
	if lv == 0 or not _may("comet"):
		return
	if _lit > 0.0:
		_lit -= delta
		for i in _near(ship.global_position, 74.0):
			if _clock >= _cut.get(-_id[i], 0.0):
				_cut[-_id[i]] = _clock + 0.18
				hurt(i, 190.0 + 45.0 * lv, "comet")
		grid.disturb(ship.global_position, 420.0, 210.0)
		if _lit <= 0.0:
			safe_for = maxf(safe_for, 0.25)
			_heat = 0.0
			_burst(ship.global_position, (260.0 + 28.0 * lv) * reach, 110.0 + 50.0 * lv, Color(2.0, 1.0, 0.35), "comet")
		return
	var full := ship.pace() > 0.86
	var need: float = [0.0, 1.4, 1.4, 1.2, 1.2, 1.0][lv] * (0.8 if build.has("pinwheel") else 1.0)
	_heat = clampf(_heat + (delta * ready_rate / need if full else -delta * 1.6), 0.0, 1.0)
	if _heat >= 1.0:
		_lit = [0.0, 0.8, 1.0, 1.0, 1.25, 1.25][lv]
		grid.disturb(ship.global_position, 2400.0, 340.0)
		Settings.buzz(35)

func blade_count() -> int:
	return build.level("halo") + 1 if build.level("halo") > 0 else 0

func blade_ring() -> float:
	return (128.0 + 13.0 * build.level("halo")) * reach * _blade_grow

func _halo(delta: float) -> void:
	_spin += delta * 5.6
	var wild := burning() and build.has("pinwheel")
	_blade_grow = move_toward(_blade_grow, 2.05 if wild else 1.0, delta * 5.0)
	var count := blade_count()
	if count == 0 or not _may("halo"):
		return
	var ring := blade_ring()
	var bite := (30.0 + 2.0 * build.level("halo")) * sqrt(reach) * (1.5 if wild else 1.0)
	var damage := (62.0 + 24.0 * build.level("halo")) * (1.8 if wild else 1.0)
	_blades(ship.global_position, ring, count, _spin, bite, damage, "halo", 0.24)

func _blades(centre: Vector2, ring: float, count: int, turn: float, bite: float, damage: float, by: String, rest: float) -> void:
	for i in _near(centre, ring + bite):
		if _at[i].distance_to(centre) < ring - bite - _r[i] - 40.0 or _clock < _cut.get(_id[i], 0.0):
			continue
		for k in count:
			if (centre + Vector2.from_angle(turn + TAU * k / count) * ring).distance_to(_at[i]) < bite + _r[i]:
				_cut[_id[i]] = _clock + rest
				hurt(i, damage, by)
				break
	for k in count:
		var tip := centre + Vector2.from_angle(turn + TAU * k / count) * ring
		_clear_seeds(tip, bite + 6.0)

func drone_ring() -> float:
	return 112.0 + _drone_grow

func drone_at(k: int) -> Vector2:
	return ship.global_position + Vector2.from_angle(-_spin * 0.45 + TAU * k / maxi(1, build.level("drones"))) * drone_ring()

func _drones(delta: float) -> void:
	var count := build.level("drones")
	if count == 0:
		return
	var saws := build.has("sawmoons")
	if saws:
		_drone_grow = (130.0 + 120.0 * sin(_clock * 1.9)) * reach
	for k in count:
		_drone_rest[k] -= delta
		if _drone_rest[k] <= 0.0:
			_drone_rest[k] = fire_period * 3.0
			var from := drone_at(k)
			var i := _nearest(from, 1500.0) if _may("drones") and (not quiet or solo_for > 0.0) else -1
			if i >= 0:
				_act("drones")
				var s := Shot.new()
				s.at = from
				s.dir = (_at[i] - from).normalized()
				s.damage = 36.0
				s.pierce = 1 if build.level("lance") >= 3 else 0
				s.tint = Color(1.5, 0.75, 2.2)
				_shots.append(s)
		if saws:
			_blades(drone_at(k), 46.0, 1, _spin * 3.0, 46.0 * sqrt(reach), 150.0, "sawmoons", 0.2)

# --- waves and wells ---------------------------------------------------------

func _nova(delta: float) -> void:
	var lv := build.level("nova")
	if lv == 0 or not _may("nova"):
		return
	_nova_rest -= delta * ready_rate
	if _nova_rest > 0.0:
		return
	_nova_rest = [0.0, 3.1, 3.1, 2.7, 2.7, 2.3][lv]
	_act("nova")
	_wave(ship.global_position, lv)
	if build.has("duet") and twin != null and twin.is_up():
		_wave(twin.at(), lv)
		var again := create_tween()
		again.tween_interval(0.3)
		again.tween_callback(func(): if twin.is_up(): _wave(twin.at(), lv))

func _wave(at: Vector2, lv: int) -> void:
	var w := Wave.new()
	w.at = at
	w.reach = ([0.0, 330.0, 390.0, 390.0, 460.0, 480.0][lv] as float) * reach
	w.damage = [0.0, 60.0, 95.0, 100.0, 150.0, 170.0][lv]
	w.tint = Color(1.35, 0.85, 2.1)
	_waves.append(w)
	grid.disturb(at, 3000.0, w.reach * 0.8)
	Settings.buzz(20)

func _grow_waves(delta: float) -> void:
	for w in _waves:
		w.r += maxf(500.0, (w.reach - w.r) * 5.5 + 420.0) * delta
		if w.damage <= 0.0:
			continue
		for i in _near(w.at, w.r):
			if w.seen.has(_id[i]):
				continue
			w.seen[_id[i]] = true
			if not _is_boss(i):
				_place(i, _at[i] + (_at[i] - w.at).normalized() * 95.0)
			hurt(i, w.damage, "nova")
		_clear_seeds(w.at, w.r)
	_waves = _waves.filter(func(w: Wave): return w.r < w.reach)

func _well(delta: float) -> void:
	var lv := build.level("well")
	if lv == 0 or not _may("well"):
		return
	_pit_rest -= delta * ready_rate
	if _pit_rest > 0.0 or _foes.is_empty():
		return
	_act("well")
	_pit_rest = [0.0, 5.2, 5.2, 4.2, 4.2, 4.0][lv]
	for n in (2 if lv >= 5 else 1):
		var p := Pit.new()
		p.at = _thickest(n)
		p.r = ([0.0, 270.0, 320.0, 320.0, 370.0, 380.0][lv] as float) * reach
		p.life = 1.9 + 0.12 * lv
		p.damage = [0.0, 70.0, 105.0, 110.0, 155.0, 165.0][lv]
		_pits.append(p)

## Where the crowd is thickest, away from the ship and from other wells.
func _thickest(skip: int) -> Vector2:
	var best := _at[0]
	var most := -1.0
	for n in 14:
		var i := randi() % _foes.size()
		var from_ship := _at[i].distance_to(ship.global_position)
		if from_ship < 230.0:
			continue
		var score := float(_near(_at[i], 220.0).size()) - from_ship * 0.002
		for p in _pits:
			if p.at.distance_to(_at[i]) < p.r:
				score *= 0.2
		if score > most:
			most = score
			best = _at[i]
	return best

func _pull(delta: float) -> void:
	for p in _pits:
		p.age += delta
		if Engine.get_physics_frames() % 3 == 0:
			grid.disturb(p.at, -520.0, p.r * 0.9)
		var full := smoothstep(0.0, 0.25, p.age)
		for i in _near(p.at, p.r):
			if _is_boss(i):
				continue
			var to := p.at - _at[i]
			var d := to.length()
			if d > 8.0:
				_place(i, _at[i] + to / d * minf(d, (260.0 + 760.0 * (1.0 - d / (p.r + 60.0))) * full * delta))
			if build.has("cold_star") and d < p.r * 0.55:
				_freeze(i, 0.5)
		if p.age >= p.life:
			if build.has("collapse"):
				_burst(p.at, 430.0 * reach, 210.0, Color(1.7, 0.95, 2.4), "collapse")
				Settings.buzz(40)
			elif build.has("cold_star"):
				_burst(p.at, 300.0 * reach, 130.0, Color(0.55, 1.25, 1.8), "cold_star")
	_pits = _pits.filter(func(p: Pit): return p.age < p.life)

# --- steady damage -----------------------------------------------------------

func _steady() -> void:
	for p in _pits:
		for i in _near(p.at, p.r * 0.6):
			hurt(i, p.damage * TICK, "well")
	var cold := build.level("frost")
	if cold > 0:
		for i in _near(ship.global_position, _frost_r() - FOE):
			hurt(i, (12.0 + 13.0 * cold) * TICK, "frost")
	var wake := build.level("wake")
	if wake > 0:
		var burn := (85.0 + 40.0 * wake) * TICK
		if build.has("sunstreak"):
			burn *= 1.7
		for i in _foes.size():
			if _gone[i] != 0:
				continue
			var heat: float = grid.heat_at(_at[i])
			if heat > 0.1:
				if build.has("black_ice"):
					_freeze(i, 0.35)
				hurt(i, burn * (0.45 + 0.55 * heat), "wake")
	if build.has("tether") and twin != null and twin.is_up():
		var a := ship.global_position
		var b := twin.at()
		for i in _near((a + b) * 0.5, a.distance_to(b) * 0.5):
			if Geometry2D.get_closest_point_to_segment(_at[i], a, b).distance_to(_at[i]) < _r[i] + 30.0:
				hurt(i, 80.0, "tether")
		grid.disturb(a.lerp(b, randf()), 320.0, 150.0)

# --- the hull ----------------------------------------------------------------

## Something has reached the ship. True if the ship takes it and flies on.
func soak() -> bool:
	if safe_for > 0.0 or burning():
		return true
	hull -= 1
	hull_changed.emit(hull, hull_most)
	if hull <= 0:
		if not second_wind:
			downed.emit()
			return false
		second_wind = false
		hull = hull_most
		hull_changed.emit(hull, hull_most)
	safe_for = 1.5
	Settings.buzz(90)
	shove(430.0, 260.0)
	var w := Wave.new()
	w.at = ship.global_position
	w.reach = 430.0
	w.damage = 0.0
	w.tint = Color(2.1, 0.7, 1.1)
	_waves.append(w)
	grid.disturb(w.at, 4200.0, 460.0)
	return true

func repair(amount := 1) -> bool:
	if hull >= hull_most:
		return false
	hull = mini(hull_most, hull + amount)
	hull_changed.emit(hull, hull_most)
	return true

func grow_hull() -> void:
	hull_most += 1
	hull += 1
	hull_changed.emit(hull, hull_most)

## Clear a space round the ship.
func shove(r: float, by: float) -> void:
	for i in _foes.size():
		if not is_instance_valid(_foes[i]) or _is_boss(i):
			continue
		var off := _at[i] - ship.global_position
		if off.length() < r:
			_place(i, _at[i] + off.normalized() * by)
	_clear_seeds(ship.global_position, r)

# --- enemy shots ---------------------------------------------------------------

func sow(at: Vector2, vel: Vector2) -> void:
	if seeds.size() < 60:
		var s := Seed.new()
		s.at = at
		s.vel = vel
		seeds.append(s)

func _clear_seeds(at: Vector2, r: float) -> void:
	if not seeds.is_empty():
		seeds = seeds.filter(func(s: Seed): return s.at.distance_to(at) > r)

func _fly_seeds(delta: float) -> void:
	if seeds.is_empty():
		return
	var cold := build.level("frost")
	var edge := Arena.half
	for s in seeds:
		s.life -= delta
		var slow := 1.0
		if cold > 0 and s.at.distance_to(ship.global_position) < _frost_r():
			slow = 1.0 - (0.28 + 0.08 * cold)
		s.at += s.vel * slow * delta
		if absf(s.at.x) > edge.x or absf(s.at.y) > edge.y:
			s.life = 0.0
		elif ship.is_alive() and s.at.distance_to(ship.global_position) < SHIP + 12.0:
			s.life = 0.0
			ship.hit()
	seeds = seeds.filter(func(s: Seed): return s.life > 0.0)

# --- drawing -------------------------------------------------------------------

func _fade(delta: float) -> void:
	_arc_rest -= delta
	for b in _bolts:
		b.life -= delta
	_bolts = _bolts.filter(func(b: Bolt): return b.life > 0.0)
	if _cut.size() > 400:
		_cut.clear()

func _draw() -> void:
	var at := ship.global_position
	var cold := build.level("frost")
	if cold > 0 and ship.is_alive():
		var r := _frost_r()
		draw_circle(at, r, Color(0.35, 0.75, 1.1, 0.075), true, -1.0, true)
		draw_circle(at, r * 0.62, Color(0.35, 0.75, 1.1, 0.06), true, -1.0, true)
		for k in 6:
			var a := _clock * 0.35 + TAU * k / 6.0
			draw_arc(at, r, a, a + 0.62, 12, Color(0.7, 1.3, 1.7, 0.55), 4.0, true)
	for p in _pits:
		var grown := smoothstep(0.0, 0.25, p.age) * smoothstep(0.0, 0.2, p.life - p.age)
		draw_circle(p.at, p.r * grown, Color(0.18, 0.08, 0.5, 0.20), true, -1.0, true)
		draw_circle(p.at, 34.0 * grown, Color(0.02, 0.0, 0.08, 0.95), true, -1.0, true)
		var rim := Color(0.65, 1.2, 1.8, 0.6 * grown) if build.has("cold_star") else Color(1.0, 0.75, 2.0, 0.6 * grown)
		for k in 3:
			var pts := PackedVector2Array()
			for q in 15:
				var t := q / 14.0
				pts.append(p.at + Vector2.from_angle(p.age * -7.0 + TAU * k / 3.0 + t * 3.4) * lerpf(36.0, p.r * 0.95, t) * grown)
			draw_polyline(pts, Color(rim, rim.a * 0.75), 5.0, true)
		draw_arc(p.at, 38.0 * grown, 0.0, TAU, 24, rim, 5.0, true)
	for w in _waves:
		var t := clampf(w.r / w.reach, 0.0, 1.0)
		var a := 1.0 - t * t
		draw_arc(w.at, w.r, 0.0, TAU, 44, Color(w.tint, a * 0.22), 34.0)
		draw_arc(w.at, w.r, 0.0, TAU, 56, Color(w.tint, a * 0.9), 3.0 + 6.0 * a, true)
	if burning():
		var back := -ship.heading()
		for k in 5:
			var t := k / 5.0
			draw_circle(at + back * 34.0 * k, 78.0 * (1.0 - t * 0.7), Color(1.7, 0.75 - 0.4 * t, 0.22, 0.20), true, -1.0, true)

## Thin and bright things, over the enemies.
class Front extends Node2D:
	var arsenal: Arsenal

	func _draw() -> void:
		var a := arsenal
		var ship := a.ship
		var pts := PackedVector2Array()
		var tones := PackedColorArray()
		for s in a._shots:
			pts.append(s.at - s.dir * s.long)
			pts.append(s.at + s.dir * s.long)
			tones.append(s.tint)
		for d in a._darts:
			var way := d.vel.normalized()
			pts.append(d.at - way * 26.0)
			pts.append(d.at + way * 9.0)
			tones.append(Color(2.0, 0.85, 1.6))
		# A dark edge, the colour, and a white core: a shot has to stand out from
		# the net, the sparks and everything else that is lit.
		if not pts.is_empty():
			draw_multiline(pts, Color(0.0, 0.0, 0.03, 0.62), 21.0)
			draw_multiline_colors(pts, tones, 12.0, true)
			draw_multiline(pts, Color(2.6, 2.6, 2.6), 4.5, true)
		pts = PackedVector2Array()
		tones = PackedColorArray()
		for w in a._walls:
			for k in w.shots.size() - 1:
				var p := w.shots[k]
				var q := w.shots[k + 1]
				var gap := p.at.distance_to(q.at)
				if p.gone or q.gone or gap > 330.0:
					continue
				var mid := (p.at + q.at) * 0.5 + p.dir * randf_range(-0.16, 0.16) * gap
				var tone := Color(0.8, 1.2, 2.2, lerpf(1.0, 0.45, gap / 330.0))
				pts.append_array([p.at, mid, mid, q.at])
				tones.append_array([tone, tone])
		for b in a._bolts:
			var tone := Color(b.tint, clampf(b.life / 0.13, 0.0, 1.0))
			for k in b.points.size() - 1:
				pts.append(b.points[k])
				pts.append(b.points[k + 1])
				tones.append(tone)
		if not pts.is_empty():
			draw_multiline_colors(pts, tones, 4.0, true)
		for id: int in a._ice:
			var e := instance_from_id(id) as Node2D
			if e != null:
				draw_arc(e.global_position, 47.0, 0.4, 0.4 + TAU, 7, Color(0.8, 1.4, 1.9, 0.8), 5.0, true)
		if ship.is_alive():
			_around(ship.global_position)
		# What can hurt the ship comes last, over everything.
		for s in a.seeds:
			var beat := 1.0 + 0.12 * sin(s.life * 12.0)
			draw_circle(s.at, 30.0 * beat, Color(0.12, 0.0, 0.05, 0.55), true, -1.0, true)
			draw_circle(s.at, 20.0, Color(1.75, 0.16, 0.22), true, -1.0, true)
			draw_circle(s.at, 8.0, Color(2.2, 1.7, 1.4), true, -1.0, true)
			draw_arc(s.at, 27.0 * beat, 0.0, TAU, 20, Color(2.0, 0.5, 0.45), 3.0, true)

	func _around(at: Vector2) -> void:
		var a := arsenal
		if a.build.has("tether") and a.twin != null and a.twin.is_up():
			for strand in 2:
				var wire := PackedVector2Array([at])
				var end := a.twin.at()
				var side := (end - at).normalized().orthogonal()
				for k in range(1, 12):
					wire.append(at.lerp(end, k / 12.0) + side * randf_range(-17.0, 17.0))
				wire.append(end)
				draw_polyline(wire, Color(1.9, 0.8, 1.9, 0.95 if strand == 0 else 0.5), 6.0 if strand == 0 else 3.0, true)
		for k in a.build.level("drones"):
			var p := a.drone_at(k)
			if a.build.has("sawmoons"):
				_saw(p, 60.0 * sqrt(a.reach), a._spin * 3.0, Color(2.0, 0.6, 1.8))
			draw_circle(p, 23.0, Color(0.5, 0.15, 0.8, 0.5), true, -1.0, true)
			draw_circle(p, 11.0, Color(1.7, 0.65, 2.3), true, -1.0, true)
			draw_arc(p, 23.0, a._spin, a._spin + PI * 1.4, 20, Color(0.7, 1.4, 2.2), 3.5, true)
		var count := a.blade_count()
		var ring := a.blade_ring()
		for k in count:
			_blade(at, ring, a._spin + TAU * k / count)
		if a._heat > 0.05 and not a.burning():
			draw_arc(at, 74.0, -PI * 0.5, -PI * 0.5 + TAU * a._heat, 40, Color(2.0, 1.1, 0.35, 0.35 + 0.6 * a._heat), 5.0, true)
		if a.burning():
			draw_circle(at, 54.0, Color(2.2, 1.3, 0.5, 0.55), true, -1.0, true)
		# The hull, as pieces of a ring round the ship.
		var part := TAU / a.hull_most
		var shine := 1.0 if a.safe_for <= 0.0 else 0.45 + 0.55 * absf(sin(a._clock * 14.0))
		for k in a.hull_most:
			var from := -PI * 0.5 + part * k + 0.12
			var tone := Color(0.75, 1.7, 1.25, 0.9 * shine) if k < a.hull else Color(1.0, 1.0, 1.0, 0.10)
			if a.hull == 1 and k == 0:
				tone = Color(2.2, 0.5, 0.6, 0.55 + 0.45 * absf(sin(a._clock * 6.0)))
			draw_arc(at, 60.0, from, from + part - 0.24, 14, tone, 5.0, true)

	## One curved blade, following the ring.
	func _blade(centre: Vector2, ring: float, turn: float) -> void:
		var out := PackedVector2Array()
		var inner := PackedVector2Array()
		var arc := 62.0 / ring
		for q in 9:
			var t := q / 8.0
			var way := Vector2.from_angle(turn - arc + arc * 1.7 * t)
			var thick := 22.0 * sin(t * PI) * (0.5 + 0.5 * t)
			out.append(centre + way * (ring + thick))
			inner.append(centre + way * (ring - thick * 0.6))
		inner.reverse()
		out.append_array(inner)
		draw_colored_polygon(out, Color(1.5, 0.45, 1.15, 0.55))
		out.append(out[0])
		draw_polyline(out, Color(2.1, 0.9, 1.7), 3.0, true)

	func _saw(at: Vector2, r: float, turn: float, tone: Color) -> void:
		var pts := PackedVector2Array()
		for q in 13:
			pts.append(at + Vector2.from_angle(turn + TAU * q / 12.0) * (r if q % 2 == 0 else r * 0.62))
		draw_polyline(pts, tone, 4.0, true)
