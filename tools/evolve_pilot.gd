extends Node
## The pilot behind evolve_sim.gd.

const LAG := 12                 # steps between seeing and steering

var _want: Array = []
var _run: Node
var _ship: Node2D
var _seen := {}
var _past: Array[Vector2] = []
var _t := 0.0
var _hits := 0
var _slow: Array[float] = []
var _busiest := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_go.call_deferred()

func _env(key: String, fallback: String) -> String:
	return OS.get_environment(key) if OS.has_environment(key) else fallback

func _go() -> void:
	var evolve := get_node("/root/" + "Evolve")
	var arcade := _env("PIU_ARCADE", "") != ""
	_want = Array(_env("PIU_WANT", "").split(",", false))
	get_node("/root/" + "ScreenLayout").simulate(_env("PIU_SCREEN", "iphone"), 1.0)
	get_node("/root/" + "Settings").god_mode = false
	await get_tree().process_frame
	for n in int(_env("PIU_RUNS", "3")):
		seed(int(_env("PIU_SEED", "1")) + n * 7919)
		if _env("PIU_NEW", "") != "":
			# Someone new: one profile from its first run on, nothing given.
			if n == 0:
				evolve._blank()
			_want = ["fan"]
		else:
			evolve.taught = true
			evolve.opened = Kit.OPENS.size()
			evolve.shop = true
			evolve.owned = {}
		for pair in _env("PIU_OWNED", "").split(",", false):
			evolve.owned[pair.get_slice(":", 0)] = int(pair.get_slice(":", 1))
		evolve.depth = int(_env("PIU_DEPTH", "1"))
		evolve.depth_open = evolve.depth
		evolve.starter = _want[0] if not _want.is_empty() and Kit.ABILITIES.has(_want[0]) else Kit.FIRST[n % 3]
		evolve.on = not arcade
		Main.demo_mode = false
		if get_tree().current_scene != null:
			get_tree().current_scene.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame
		var game: Node = load("res://scenes/Main.tscn").instantiate()
		if _env("PIU_TRUE", "") == "":   # set it to time the real game
			game.get_node("SpringGrid").set_script(load("res://tools/sim_grid.gd"))
		get_tree().root.add_child(game)
		get_tree().current_scene = game
		if _env("PIU_TRUE", "") == "":
			Main.instance = null   # no sparks, numbers or bits: only for the eye
			game.visible = false
			game.get_node("HUD").visible = false
		await get_tree().process_frame
		await get_tree().process_frame
		_run = get_tree().current_scene.evolve
		_ship = get_tree().current_scene.get_node("Player")
		if _run != null:
			_run.build.rng.seed = randi()
			for id in _env("PIU_GIVE", "").split(",", false):
				_run._gain(id)
			_run.director.sector = int(_env("PIU_SECTOR", "1"))
			_run.director.clock = float(_env("PIU_CLOCK", "0"))
		await _fly(float(_env("PIU_LIMIT", "600")))
	evolve.on = false
	get_tree().quit()

func _fly(limit: float) -> void:
	_t = 0.0
	_hits = 0
	_busiest = 0
	_slow.clear()
	_past.clear()
	var steps := 0
	var hull := 0
	var trace := _env("PIU_TRACE", "") != ""
	var session := get_node("/root/" + "GameSession")
	var crowd := 0.0
	var clock := 0
	while _t < limit and _ship.is_alive():
		await get_tree().physics_frame
		if _run != null and _run.cards.visible:
			_choose()
			continue
		_t += 1.0 / 60.0
		steps += 1
		var foes := get_tree().get_nodes_in_group("enemies")
		crowd += foes.size()
		_busiest = maxi(_busiest, foes.size())
		var now := Time.get_ticks_usec()
		if steps > 60:
			_slow.append((now - clock) / 1000.0)
		clock = now
		if _run != null:
			if _run.arsenal.hull < hull:
				_hits += 1
			hull = _run.arsenal.hull
		if steps % 5 == 0:
			_steer(foes)
		if trace and steps % 300 == 0:
			print("  %4.0fs s%d lv%d foes %d hull %d kills %d shots %d" % [_t, _run.director.sector if _run else 0, session.level, foes.size(), hull, _run._kills if _run else 0, _run.arsenal._shots.size() if _run else 0])
	_slow.sort()
	_slow.append(0.0)
	var ms := "%.1f/%.1f ms" % [_slow[_slow.size() / 2], _slow[int(_slow.size() * 0.99)]]
	if _run == null:
		print("ARCADE %s %5.1fs  level %d  score %d  crowd %.0f most %d  %s" % ["died" if not _ship.is_alive() else "lived", _t, session.level, session.current_score, crowd / steps, _busiest, ms])
		return
	var most := ""
	var tally: Dictionary = _run.arsenal.tally
	var total := 0.0
	for k in tally:
		total += tally[k]
	var names := tally.keys()
	names.sort_custom(func(a, b): return tally[a] > tally[b])
	for k in names.slice(0, 6):
		most += "%s %d%% " % [k, roundi(100.0 * tally[k] / total)]
	if _env("PIU_NEW", "") != "":
		print("new player, run %d: opened %d, sparks %d, upgrades %s, brought %s %s" % [evolve_now().runs, evolve_now().opened, evolve_now().sparks, evolve_now().shop, _run.opened, _run.news])
	print("%s %5.1fs  sector %d  level %d  hits %d  kills %d  sparks %d  score %d  crowd %.0f most %d  %s | %s | %s | %s" % [
		"died " if not _ship.is_alive() else "lived", _t, _run.director.sector, session.level, _hits, _run._kills, _run.earned, session.current_score, crowd / steps, _busiest, ms,
		", ".join(_run.build.fused), str(_run.build.levels).replace('"', ""), most])

func evolve_now() -> Node:
	return get_node("/root/" + "Evolve")

## Fusions first, then what was asked for, then whatever is already on board.
func _choose() -> void:
	var ids: Array = _run.cards._cards.map(func(c): return c.get_meta("id"))
	var pick: String = ""
	for id: String in ids:
		if Kit.FUSIONS.has(id):
			pick = id
	for id: String in _want:
		if pick == "" and id in ids:
			pick = id
	if pick == "" and _run.arsenal.hull <= 1 and "repair" in ids:
		pick = "repair"
	if pick == "" and not _want.is_empty() and _run.swaps > 0:
		_run.cards.swapped.emit()
		return
	if pick == "":
		var had := ids.filter(func(id): return _run.build.level(id) > 0)
		pick = had.pick_random() if not had.is_empty() else ids.pick_random()
	_run.cards.chosen.emit(pick)

## Look at where everything will be in a moment and take the calmest way out,
## with a pull towards the middle, loose bits and prizes.
func _steer(foes: Array) -> void:
	var here := _ship.global_position
	var near: Array = []
	var now := {}
	for e: Node2D in foes:
		var p := e.global_position
		now[e.get_instance_id()] = p
		if p.distance_to(here) < 900.0:
			var v: Vector2 = (p - _seen[e.get_instance_id()]) * 12.0 if _seen.has(e.get_instance_id()) else Vector2.ZERO
			near.append([p + v * 0.08, v.limit_length(900.0), e.get_meta("r", 42.0)])
	_seen = now
	if _run != null:
		for s in _run.arsenal.seeds:
			near.append([s.at, s.vel, 14.0])
	var goal := Vector2.ZERO
	var pull := 0.0002
	for n in get_tree().current_scene.get_children():
		if n is Prize:
			goal = n.global_position
			pull = 0.0016
	if pull < 0.001:
		var best := 520.0
		for n in get_tree().current_scene.get_children():
			if n is MultBit and n.global_position.distance_to(here) < best:
				best = n.global_position.distance_to(here)
				goal = n.global_position
				pull = 0.0007
	# A ship that catches fire by flying flat out is flown in long curves.
	var sweep := 0.35 if _run != null and _run.build.level("comet") > 0 else 0.05
	var last := _past[-1] if not _past.is_empty() else Vector2.ZERO
	# One with blades, frost or fire lets things come closer.
	var bold := 0.0 if _run == null else minf(1.0, (_run.build.level("halo") + _run.build.level("frost") + _run.build.level("comet")) / 4.0)
	var way := Vector2.ZERO
	var least := INF
	for k in 17:
		var d := Vector2.ZERO if k == 16 else Vector2.from_angle(TAU * k / 16.0)
		var cost := 0.0
		for t: float in [0.12, 0.25, 0.42]:
			var at := Arena.keep_in(here + d * 1250.0 * t)
			for f: Array in near:
				var gap: float = at.distance_to(f[0] + f[1] * t) - f[2] - 30.0
				cost += 6.0 if gap < 0.0 else exp(-(gap + 45.0 * bold) / (85.0 - 25.0 * bold))
			cost += at.distance_to(goal) * pull
			var edge: Vector2 = Arena.inner() - at.abs()
			cost += 0.5 * exp(-minf(edge.x, edge.y) / 90.0)
		cost += (1.0 - d.dot(last)) * sweep
		if cost < least:
			least = cost
			way = d
	if randf() < 0.05:
		way = Vector2.from_angle(randf() * TAU)
	_past.append(way)
	_ship._joy_vec = _past[maxi(0, _past.size() - 1 - LAG / 5)]
