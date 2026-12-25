class_name Director
extends "res://scripts/EnemySpawner.gd"
## Runs the enemies of an Evolve run. It borrows the pods and places of the
## Arcade spawner and brings its own plan.
##
## A run is six sectors of about a minute. Each opens with a breather, builds,
## sends a golden enemy that carries a prize, and ends in a surge. Every sector
## adds one thing to fear, the third ends with the Warden and the sixth with the
## Loom. Clearing the sixth opens the next Depth; after it the run goes on, with
## no ceiling, for as long as the ship lasts.

signal sector_started(sector: int)
signal sector_cleared(sector: int, boss: bool)
signal warned(boss: bool)
signal prize_dropped(at: Vector2, what: String)

const SECTORS := 6
const LENGTH := 56.0
const BREATHER := 6.0
const SURGE := 42.0
const GOLD_AT := 24.0
const BOSS_AT := 38.0
## The most enemies on the field, whatever happens.
const CROWD := 150

const GEODE := preload("res://scenes/evolve/Geode.tscn")
const SOWER := preload("res://scenes/evolve/Sower.tscn")
const LOOM := preload("res://scenes/evolve/Loom.tscn")

## How full of trouble each sector is, before the Depth and the moment count.
const HEAT := [0.20, 0.36, 0.50, 0.63, 0.76, 0.90]
## How much more an enemy can take, sector by sector.
const TOUGH := [1.0, 1.25, 1.7, 2.3, 3.1, 4.2]
## What is new in each sector, and what may come in it. Later in the list means
## later in the sector.
const PLAN := [
	{"pieces": ["swarm", "swarm", "row"]},
	{"pieces": ["swarm", "pack", "row", "pack"]},
	{"pieces": ["geodes", "swarm", "row", "pack"]},
	{"pieces": ["sowers", "swarm", "geodes", "cross"]},
	{"pieces": ["noose", "sowers", "swarm", "pack", "geodes"]},
	{"pieces": ["noose", "cross", "geodes", "sowers", "swarm", "pack"]},
]

var sector := 1
var depth := 1
## Nothing comes and no time passes, while the opening is being played.
var hold := false
## How new the player is, from 1 for a first run to 0. It makes the first sectors
## emptier and slower.
var tender := 0.0
## What a golden enemy would raise: it wears the picture of it.
var gift := Callable()
var more := 1.0                  # Beacon: how many more enemies come
var clock := 0.0                 # seconds into the sector
var _piece_due := 3.0
var _loose_due := 0.3
var _piece := 0
var _golden := false
var _surged := false
var _bosses: Array[Node] = []
var _boss_sent := false

func begin(at_depth: int) -> void:
	depth = at_depth
	get_parent().child_entered_tree.connect(_toughen)
	sector_started.emit.call_deferred(1)

func is_boss_sector() -> bool:
	return sector % 3 == 0

func fighting_boss() -> bool:
	_bosses = _bosses.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	return not _bosses.is_empty()

## How hard things are right now: 0 is a stroll, 1 is a full sixth sector. It
## goes on past 1 in later Depths and after the sixth sector.
func pressure() -> float:
	var base: float = HEAT[mini(sector, SECTORS) - 1] + maxi(0, sector - SECTORS) * 0.10 + (depth - 1) * 0.05
	var rest := BREATHER * (0.6 if depth >= 6 else 1.0)
	var beat := lerpf(0.8, 1.1, clampf((clock - rest) / (SURGE - rest), 0.0, 1.0))
	if clock < rest:
		beat = 0.4
	elif fighting_boss():
		beat = 0.6
	elif clock > SURGE:
		beat = 1.45
	return base * beat

## A run opens with room to look at the ship, and a new player's builds up slowly.
func _calm() -> float:
	if sector > 3:
		return 1.0
	var t := clampf(clock / LENGTH, 0.0, 1.0)
	var first := lerpf(0.16, 0.42, t) if sector == 1 else lerpf(0.42, 0.72, t) if sector == 2 else lerpf(0.72, 1.0, t)
	var usual := clampf(0.25 + clock / 16.0, 0.0, 1.0) if sector == 1 else 1.0
	return lerpf(usual, first, tender)

func toughness() -> float:
	return TOUGH[mini(sector, SECTORS) - 1] * pow(1.35, maxi(0, sector - SECTORS)) * (1.0 + 0.25 * (depth - 1))

func quickness() -> float:
	return lerpf(0.72, 1.0, _calm()) * (1.0 + 0.02 * (sector - 1)) * (1.0 + 0.015 * (depth - 1) + (0.07 if depth >= 4 else 0.0))

func _physics_process(delta: float) -> void:
	if not GameSession.is_running or hold:
		return
	clock += delta
	_elapsed += delta
	var hot := pressure()
	var alive := get_tree().get_node_count_in_group("enemies")
	# A ship that clears the field gets the next lot sooner, so a strong build
	# meets more, and a struggling one is left room to recover.
	var calm := _calm()
	var want := lerpf(24.0, 92.0, minf(hot, 1.6)) * more * calm
	var hurry := 1.0 + 3.5 * clampf(1.0 - alive / want, 0.0, 1.0)
	var room := alive < mini(roundi(want * 1.9) + 10, CROWD)
	_loose_due -= delta * hurry
	if _loose_due <= 0.0:
		_loose_due = lerpf(0.50, 0.13, clampf(hot, 0.0, 1.3)) / more / calm * randf_range(0.8, 1.2)
		if room:
			_loose()
	_piece_due -= delta * hurry
	if _piece_due <= 0.0:
		_piece_due = lerpf(6.0, 2.6, clampf(hot, 0.0, 1.3)) / more / maxf(calm, 0.45) * randf_range(0.85, 1.15)
		if room and clock > BREATHER * (0.5 if sector > 1 else 1.0 + 2.0 * tender):
			_set_piece()
	if not _golden and clock > GOLD_AT:
		_golden = true
		for i in (2 if depth >= 3 or sector > SECTORS else 1):
			_send_gold()
	if not _surged and clock > SURGE and not is_boss_sector():
		_surged = true
		warned.emit(false)
	if is_boss_sector() and not _boss_sent and clock > BOSS_AT:
		_boss_sent = true
		_send_boss()
	if clock >= LENGTH and not fighting_boss() and (_boss_sent or not is_boss_sector()):
		_next_sector()

func _next_sector() -> void:
	var done := sector
	var boss := is_boss_sector()
	sector += 1
	clock = 0.0
	_golden = false
	_surged = false
	_boss_sent = false
	_piece = 0
	_piece_due = 5.0
	sector_cleared.emit(done, boss)
	sector_started.emit(sector)

## Pods open and send enemies at the pace of the moment. The very first ones give
## longer notice.
func _pod(scene: PackedScene, at: Vector2, way: Vector2, count: int) -> Emitter:
	var pod := super(scene, at, way, count)
	pod.warn_time = lerpf(0.62, 0.4, clampf(_elapsed / 45.0, 0.0, 1.0))
	pod.haste = quickness()
	return pod

# --- who comes -----------------------------------------------------------------

func _loose() -> void:
	var r := randf()
	var scene := enemy_scene
	if sector >= 4 and r < 0.05 or depth >= 5 and r < 0.04:
		scene = SOWER
	elif sector >= 3 and r < 0.12:
		scene = GEODE
	elif sector >= 2 and r < 0.24:
		scene = enemy_smart_scene
	elif r < 0.40 and _elapsed > 8.0 + 30.0 * tender:
		scene = enemy_wave_scene
	for i in (2 if randf() < pressure() * 0.6 * _calm() else 1):
		add_sibling(_pod(scene, _open_spot(), _any_side(), 1))

func _set_piece() -> void:
	var pieces: Array = PLAN[mini(sector, SECTORS) - 1].pieces
	# The new thing opens the sector; after that they come in any order.
	var calm := _calm()
	var kind: String = pieces[0] if _piece == 0 else pieces.pick_random()
	_piece += 1
	var hot := minf(pressure(), 1.4)
	match kind:
		"swarm": _swarm(1 + int(hot * 2.4 * calm), maxi(3, roundi(lerpf(7.0, 14.0, hot) * calm)))
		"row": _row(randf() < 0.5, minf(1.0, lerpf(0.5, 1.0, hot) * maxf(calm, 0.4)))
		"pack": _pack(1 if hot < 0.9 else 2, roundi(lerpf(2.0, 7.0, hot)))
		"geodes": _few(GEODE, 1 + roundi(pressure() * 2.6))
		"sowers": _few(SOWER, 1 + roundi(pressure() * 2.4))
		"cross":
			_row(true, 0.6)
			_row(false, 0.7)
		"noose": _ring(roundi(lerpf(12.0, 20.0, hot)))

func _few(scene: PackedScene, count: int) -> void:
	for i in mini(count, 6):
		add_sibling(_pod(scene, _open_spot(), Vector2.DOWN, 1))

func _send_gold() -> void:
	var scene: PackedScene = [enemy_scene, enemy_scene, enemy_smart_scene, GEODE].pick_random() if sector > 2 else enemy_scene
	var at := _open_spot()
	var ring := _pod(scene, at, Vector2.DOWN, 0)
	ring.tint = Color(2.4, 1.6, 0.5)
	ring.warn_time = 0.8
	add_sibling(ring)
	create_tween().tween_callback(_land_gold.bind(scene, at)).set_delay(0.8)

func _land_gold(scene: PackedScene, at: Vector2) -> void:
	var e := scene.instantiate() as Area2D
	e.position = at
	e.monitorable = false
	e.set_meta("ready_made", true)
	e.set("max_health", 620.0 * toughness())
	e.set("points", 80)
	e.scale = Vector2(1.55, 1.55)
	e.set_meta("r", 66.0)
	e.set("haste", quickness() * 0.72)
	var gild := Gild.new()
	var what: String = gift.call() if gift.is_valid() else ""
	gild.what = what
	e.add_child(gild)
	e.tree_exiting.connect(func():
		if float(e.get("_health")) <= 0.0:
			prize_dropped.emit(e.global_position, what))
	add_sibling(e)
	e.create_tween().tween_callback(func(): e.monitorable = true).set_delay(0.3)

func _send_boss() -> void:
	var loom := sector % 6 == 0
	for i in (2 if depth >= 7 and not loom else 1):
		var boss := (LOOM if loom else boss_scene).instantiate() as Node2D
		boss.set_meta("ready_made", true)
		boss.set("max_health", (5200.0 if loom else 4200.0) * toughness() / (2 if depth >= 7 and not loom else 1))
		var side := -signf(_ship().x + 0.01) * (1 if i == 0 else -1)
		boss.position = Vector2(side * Arena.half.x * 0.9, randf_range(-0.4, 0.4) * Arena.half.y)
		if not loom:
			boss.set_meta("r", 105.0)
			boss.add_to_group("bosses")
		_bosses.append(boss)
		add_sibling(boss)
	warned.emit(true)

## Every enemy that joins the field takes on the strength of the moment, before
## it wakes up.
func _toughen(e: Node) -> void:
	if not e is Area2D or not "max_health" in e or e.has_meta("ready_made"):
		return
	e.set("max_health", float(e.get("max_health")) * toughness())

## The turning golden ring round an enemy that carries a prize, and the picture of
## what it carries.
class Gild extends Node2D:
	var what := ""
	var _turn := 0.0
	var _badge: Gift

	func _ready() -> void:
		if what != "":
			_badge = Gift.of(what)
			_badge.position = Vector2(0, -100)
			add_child(_badge)

	func _process(delta: float) -> void:
		_turn += delta * 2.2
		if _badge:   # upright, whatever the enemy does
			_badge.global_rotation = 0.0
			_badge.global_position = global_position + Vector2(0, -168)
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 56.0, Color(0.9, 0.6, 0.15, 0.10), true, -1.0, true)
		for k in 4:
			var from := _turn + TAU * k / 4.0
			draw_arc(Vector2.ZERO, 58.0, from, from + 1.05, 12, Color(1.4, 1.0, 0.35), 5.0, true)
			draw_circle(Vector2.from_angle(from + 1.31) * 58.0, 5.0, Color(1.5, 1.2, 0.6), true, -1.0, true)
