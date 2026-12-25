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
const FIRST_STARTERS: Array[String] = ["fan", "drones", "wake"]

## True from the Launch button until the run is left.
var on := false

var sparks := 0
var owned := {}                 # Hangar upgrade -> level
var depth := 1                  # chosen for the next run
var depth_open := 1             # deepest one that may be chosen
var starter := "fan"
var starters: Array[String] = FIRST_STARTERS.duplicate()
var found: Array[String] = []   # fusions made at least once
var best_score := 0
var best_sector := 0            # furthest sector at the deepest Depth cleared or tried
var best_depth := 1
var runs := 0

func _ready() -> void:
	load_all()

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
	cfg.set_value("evolve", "version", 1)
	for key: String in ["sparks", "owned", "depth", "depth_open", "starter", "starters", "found", "best_score", "best_sector", "best_depth", "runs"]:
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
	starters = FIRST_STARTERS.duplicate()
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
