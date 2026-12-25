extends Node
## Evolve (autoload): whether the current run is an Evolve run, and everything
## that lasts between runs. It keeps its own file, so Arcade's best score and the
## settings are never touched.
##
## The file is written beside the old one and then swapped in, and the last good
## one is kept, so a phone that dies mid-save loses nothing.

const PATH := "user://evolve.cfg"
const BACKUP := "user://evolve.bak"
const _FRESH := "user://evolve.new"
## A second set of progress, put aside while the other one is played.
const OTHER := "user://evolve_other.cfg"
const _KEYS := ["sparks", "owned", "depth", "depth_open", "starter", "starters", "found", "best_score", "best_sector", "best_depth", "runs", "opened", "shop", "taught"]
## Files from before abilities opened one by one have version 1.
const _VERSION := 2
const _OLD_STARTERS: Array[String] = ["fan", "drones", "wake"]

## True from the Launch button until the run is left.
var on := false

var sparks := 0
var owned := {}                 # Hangar upgrade -> level
var depth := 1                  # chosen for the next run
var depth_open := 1             # deepest one that may be chosen
var starter := "fan"
var starters: Array[String] = ["fan"]
var found: Array[String] = []   # fusions made at least once
var best_score := 0
var best_sector := 0            # furthest sector at the deepest Depth cleared or tried
var best_depth := 1
var runs := 0
var opened := 0                 # steps of Kit.OPENS behind the player
var shop := false               # whether Sparks and upgrades have been met
## Whether the opening has been played to its end. It starts by itself until then.
var taught := false
## True for someone who played before abilities opened one by one: they keep
## everything, and the Hangar asks once whether they want to see the new start.
var ask := false

func _ready() -> void:
	_mend_trade()
	load_all()

# --- opening up --------------------------------------------------------------------

func all_open() -> bool:
	return opened >= Kit.OPENS.size()

func can_fuse() -> bool:
	return opened >= Kit.FUSE_STEP

func can_swap() -> bool:
	return opened >= Kit.SWAP_STEP

## Abilities and cores that have not been opened yet.
func shut() -> Dictionary:
	var out := {}
	for step in range(opened, Kit.OPENS.size()):
		for id: String in Kit.OPENS[step].ids:
			out[id] = true
	return out

## Open the next step and say which it was, or -1 when there is none left.
func open_next() -> int:
	if all_open():
		return -1
	opened += 1
	save()
	return opened - 1

## Into a run, from the title or the Hangar.
func launch() -> void:
	on = true
	save()
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _blank() -> void:
	sparks = 0
	owned = {}
	depth = 1
	depth_open = 1
	starter = "fan"
	starters = ["fan"]
	found = []
	best_score = 0
	best_sector = 0
	best_depth = 1
	runs = 0
	opened = 0
	shop = false
	taught = false
	ask = false

# --- two sets of progress ------------------------------------------------------------

func has_other() -> bool:
	return FileAccess.file_exists(OTHER)

## Runs and best score of the set that is put aside.
func other() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(OTHER) != OK:
		return {"runs": 0, "best_score": 0}
	return {"runs": _number(cfg, "runs", 0), "best_score": _number(cfg, "best_score", 0)}

## Put this progress aside and play from the very first run, or, with one put
## aside already, change places with it. Nothing is ever thrown away.
func trade() -> bool:
	ask = false
	if not save():
		return false
	var dir := DirAccess.open("user://")
	var fresh := not has_other()
	if not fresh and dir.copy(OTHER, OTHER + ".in") != OK:
		return false
	if dir.copy(PATH, OTHER + ".out") != OK or dir.rename(OTHER + ".out", OTHER) != OK:
		return false
	if not fresh and dir.rename(OTHER + ".in", PATH) != OK:
		return false
	# The spare copy must not bring the wrong set back.
	dir.remove(BACKUP)
	if fresh:
		_blank()
		save()
		dir.remove(BACKUP)
	else:
		load_all()
	return true

## A phone that died in the middle of a trade: finish it if this set was already
## put aside, or else call it off.
func _mend_trade() -> void:
	if not FileAccess.file_exists(OTHER + ".in"):
		return
	var dir := DirAccess.open("user://")
	if FileAccess.get_file_as_bytes(OTHER) == FileAccess.get_file_as_bytes(PATH):
		dir.rename(OTHER + ".in", PATH)
	else:
		dir.remove(OTHER + ".in")

# --- the Hangar ----------------------------------------------------------------------

func has(upgrade: String) -> int:
	return owned.get(upgrade, 0)

func price(upgrade: String) -> int:
	var cost: Array = Kit.HANGAR[upgrade].cost
	return cost[has(upgrade)] if has(upgrade) < cost.size() else 0

func buy(upgrade: String) -> bool:
	var p := price(upgrade)
	if p <= 0 or sparks < p:
		return false
	sparks -= p
	owned[upgrade] = has(upgrade) + 1
	save()
	return true

## Every Spark back, so trying another way to play costs nothing.
func refund() -> void:
	sparks += spent()
	owned.clear()
	save()

func spent() -> int:
	var sum := 0
	for u: String in owned:
		for i in has(u):
			sum += Kit.HANGAR[u].cost[i]
	return sum

func earn(amount: int) -> void:
	sparks += amount
	save()

func save() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("evolve", "version", _VERSION)
	cfg.set_value("evolve", "ask", ask)
	for key: String in _KEYS:
		cfg.set_value("evolve", key, get(key))
	if cfg.save(_FRESH) != OK:
		return false
	var dir := DirAccess.open("user://")
	if dir.file_exists(PATH):
		dir.rename(PATH, BACKUP)
	return dir.rename(_FRESH, PATH) == OK

func load_all() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK or not cfg.has_section_key("evolve", "sparks"):
		cfg = ConfigFile.new()
		if cfg.load(BACKUP) != OK:
			return
	var old := _number(cfg, "version", 1) < _VERSION
	# Read through limits: a damaged or older file must never stop the game.
	sparks = maxi(0, _number(cfg, "sparks", 0))
	depth_open = clampi(_number(cfg, "depth_open", 1), 1, Kit.DEEPEST)
	depth = clampi(_number(cfg, "depth", 1), 1, depth_open)
	best_score = maxi(0, _number(cfg, "best_score", 0))
	best_sector = maxi(0, _number(cfg, "best_sector", 0))
	best_depth = clampi(_number(cfg, "best_depth", 1), 1, Kit.DEEPEST)
	runs = maxi(0, _number(cfg, "runs", 0))
	owned.clear()
	var saved: Variant = cfg.get_value("evolve", "owned", {})
	if saved is Dictionary:
		for u: Variant in saved:
			if Kit.HANGAR.has(u) and saved[u] is int:
				owned[u] = clampi(saved[u], 0, Kit.HANGAR[u].cost.size())
	# Whoever has played before keeps everything open.
	var veteran := old and (runs > 0 or sparks > 0 or not owned.is_empty())
	opened = Kit.OPENS.size() if veteran else clampi(_number(cfg, "opened", 0), 0, Kit.OPENS.size())
	taught = cfg.get_value("evolve", "taught", false) == true
	shop = veteran or cfg.get_value("evolve", "shop", false) == true
	ask = veteran or cfg.get_value("evolve", "ask", false) == true
	starters.assign(_OLD_STARTERS if veteran else ["fan"])
	for id: Variant in _list(cfg, "starters"):
		if Kit.ABILITIES.has(id) and not id in starters:
			starters.append(id)
	found.clear()
	for id: Variant in _list(cfg, "found"):
		if Kit.FUSIONS.has(id) and not id in found:
			found.append(id)
	var pick: Variant = cfg.get_value("evolve", "starter", "fan")
	starter = pick if pick in starters else "fan"

func _number(cfg: ConfigFile, key: String, fallback: int) -> int:
	var v: Variant = cfg.get_value("evolve", key, fallback)
	return int(v) if v is int or v is float else fallback

func _list(cfg: ConfigFile, key: String) -> Array:
	var v: Variant = cfg.get_value("evolve", key, [])
	return v if v is Array else []
