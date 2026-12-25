class_name Build
extends RefCounted
## The ship as it stands in one Evolve run: what it has, and what it may be
## offered next.

var levels := {}                 # ability or core -> level
var fused: Array[String] = []    # fusions, in the order they were made
var rng := RandomNumberGenerator.new()
## What a new player has not met yet, see Kit.OPENS. Nothing is held back unless
## the run says so.
var shut := {}                   # abilities and cores that may not come up
var fuses := true
var pays := true                 # whether Sparks may stand in for a card
var fresh_first := ""            # something just opened: on the next cards for sure
var _passed := {}                # what was on the last set of cards

func _init() -> void:
	rng.randomize()

func level(id: String) -> int:
	return levels.get(id, 0)

func has(fusion: String) -> bool:
	return fusion in fused

func most(id: String) -> int:
	return Kit.ABILITY_MAX if Kit.ABILITIES.has(id) else Kit.CORES[id].max

## The fusion an ability has gone into, or "".
func fusion_with(id: String) -> String:
	for f in fused:
		if id in Kit.FUSIONS[f].of:
			return f
	return ""

## What fills the ability slots: single abilities, and fusions, which take one
## slot for two.
func slots() -> Array[String]:
	var out: Array[String] = fused.duplicate()
	for id: String in levels:
		if Kit.ABILITIES.has(id) and fusion_with(id) == "":
			out.append(id)
	return out

func cores() -> Array[String]:
	var out: Array[String] = []
	for id: String in levels:
		if Kit.CORES.has(id):
			out.append(id)
	return out

## Fusions that could be made right now.
func ready_fusions() -> Array[String]:
	var out: Array[String] = []
	if not fuses:
		return out
	for f: String in Kit.FUSIONS:
		var a: String = Kit.FUSIONS[f].of[0]
		var b: String = Kit.FUSIONS[f].of[1]
		if level(a) >= Kit.FUSE_AT and level(b) >= Kit.FUSE_AT and fusion_with(a) == "" and fusion_with(b) == "":
			out.append(f)
	return out

## Up to `count` different things to choose from. A fusion that is ready always
## comes up. Otherwise the draw leans towards what the ship has and what would
## fuse with it, away from what was just passed over, and always leaves room for
## something new while there is a slot for it.
func offers(count: int, hurt := false) -> Array[String]:
	var out: Array[String] = ready_fusions().slice(0, 2)
	var have := {}
	var fresh := {}
	var room := slots().size() < Kit.ABILITY_SLOTS
	var core_room := cores().size() < Kit.CORE_SLOTS
	for id: String in Kit.ABILITIES:
		if level(id) > 0:
			if level(id) < Kit.ABILITY_MAX:
				have[id] = 3.0 + (1.5 if _partner(id) else 0.0)
		elif room and not shut.has(id):
			fresh[id] = 2.6 if _partner(id) else 1.0
	for id: String in Kit.CORES:
		if level(id) > 0:
			if level(id) < Kit.CORES[id].max:
				have[id] = 2.0
		elif core_room and not shut.has(id):
			fresh[id] = 0.9
	if hurt:
		fresh["repair"] = 1.6
	var pool := have.merged(fresh)
	for id: String in _passed:
		if pool.has(id):
			pool[id] *= 0.3
	if out.size() < count and fresh.has(fresh_first):
		out.append(fresh_first)
		pool.erase(fresh_first)
		fresh.clear()
	fresh_first = ""
	if out.size() < count and not have.is_empty():
		_draw(have, pool, out)
	if out.size() < count and not fresh.is_empty():
		_draw(fresh, pool, out)
	while out.size() < count and not pool.is_empty():
		_draw(pool, pool, out)
	for spare: String in ["repair", "sparks"]:
		if out.size() < mini(count, 3) and not spare in out and (hurt if spare == "repair" else pays):
			out.append(spare)
	_passed.clear()
	for id in out:
		_passed[id] = true
	return out

## Whether an ability has a neighbour on the ship that it could still fuse with.
func _partner(id: String) -> bool:
	if not fuses or fusion_with(id) != "":
		return false
	return Kit.neighbours(id).any(func(n: String): return level(n) > 0 and fusion_with(n) == "")

func _draw(from: Dictionary, pool: Dictionary, out: Array[String]) -> void:
	var total := 0.0
	for id: String in from:
		total += pool.get(id, 0.0)
	var at := rng.randf() * total
	for id: String in from.keys():
		at -= pool.get(id, 0.0)
		if at <= 0.0 and pool.has(id):
			out.append(id)
			pool.erase(id)
			return

## Take a card. Repairs and Sparks are the run's business, not the build's.
func take(id: String) -> void:
	if Kit.FUSIONS.has(id):
		fused.append(id)
		for part: String in Kit.FUSIONS[id].of:
			levels[part] = Kit.ABILITY_MAX
	elif Kit.ABILITIES.has(id) or Kit.CORES.has(id):
		levels[id] = mini(level(id) + 1, most(id))

## Something the ship already has and could raise, or "". For golden prizes.
func raisable() -> String:
	var all := levels.keys().filter(func(id: String): return level(id) < most(id))
	return all[rng.randi() % all.size()] if not all.is_empty() else ""
