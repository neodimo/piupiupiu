class_name EvolveRun
extends Node
## One Evolve run: joins the build, the ship, the enemies, the cards and the
## screens, and puts away what lasts as soon as it is earned.

const REPAIR_SPARKS := 6
const FIRST_CARDS := 7.0         # seconds into the very first run

var build := Build.new()
var arsenal: Arsenal
var director: Director
var cards: CardMenu
var hud: EvolveHud
var result: EvolveResult

var swaps := 1
var earned := 0
var cleared := 0
var news: Array[String] = []     # what this run brought that lasts, for the result
var opened: Array[String] = []   # and what may come up from now on
var _picks := 0                  # cards still to be chosen
var _kills := 0
var _main: Main
var _ship: Player
var _twin: EchoTwin
var _over := false

func start(main: Main, twin: EchoTwin) -> void:
	_main = main
	_twin = twin
	_ship = main.get_node("Player")
	var spawner := main.get_node("Spawner")
	spawner.set_physics_process(false)
	Evolve.runs += 1

	arsenal = Arsenal.new()
	arsenal.build = build
	arsenal.ship = _ship
	arsenal.grid = main.get_node("SpringGrid")
	arsenal.twin = twin
	arsenal.hull_most = 3 + Evolve.has("hull")
	arsenal.hull = arsenal.hull_most
	arsenal.second_wind = Evolve.has("wind") > 0
	_ship.arsenal = arsenal
	main.add_child(arsenal)
	main.move_child(arsenal, main.get_node("SpringGrid").get_index() + 1)

	director = Director.new()
	for part: String in ["emitter_scene", "enemy_scene", "enemy_wave_scene", "enemy_smart_scene", "boss_scene"]:
		director.set(part, spawner.get(part))
	main.add_child(director)
	director.sector_started.connect(_on_sector)
	director.sector_cleared.connect(_on_cleared)
	director.announced.connect(func(a: String, b: String): hud.toast(a, b, Look.AMBER))
	director.explains = Evolve.runs <= 2
	director.prize_dropped.connect(_on_prize)

	hud = EvolveHud.new()
	hud.run = self
	main.get_node("HUD").add_child(hud)
	arsenal.hull_changed.connect(func(_a: int, _b: int): hud.refresh())
	cards = CardMenu.new()
	main.add_child(cards)
	cards.chosen.connect(_on_chosen)
	cards.swapped.connect(_on_swap)
	result = EvolveResult.new()
	main.add_child(result)

	swaps = 1 + Evolve.has("look") if Evolve.can_swap() else 0
	_unlock()
	# What the last run opened comes up first thing in this one.
	if Evolve.opened > 0 and not Evolve.all_open():
		build.fresh_first = _pick_of(Evolve.opened - 1)
	GameSession.leveled_up.connect(_on_level)
	GameSession.scored.connect(_on_kill)
	_gain(Evolve.starter)
	director.begin(Evolve.depth)
	_picks = Evolve.has("start")
	if _picks > 0:
		_deal.call_deferred()

# --- opening up ---------------------------------------------------------------------

func _unlock() -> void:
	build.shut = Evolve.shut()
	build.fuses = Evolve.can_fuse()
	build.pays = Evolve.shop

func _pick_of(step: int) -> String:
	var ids: Array = Kit.OPENS[step].ids
	return ids.pick_random() if not ids.is_empty() else ""

## One new thing at a time: say what it is, and put it on the next cards.
func _open_next() -> void:
	var step := Evolve.open_next() if opened.size() < Kit.OPENS_A_RUN else -1
	if step < 0:
		return
	_unlock()
	if step + 1 == Kit.SWAP_STEP:
		swaps = 1 + Evolve.has("look")
	build.fresh_first = _pick_of(step)
	var o := Kit.opening(step)
	opened.append(o.name)
	hud.tell("New: %s" % o.name, o.line, o.get("color", Look.VIOLET))

# --- levelling up ----------------------------------------------------------------

func _on_kill() -> void:
	_kills += 1

func _on_level(_level: int) -> void:
	_picks += 1
	if _picks > 1:
		return
	# The very first cards wait until it has been said how to steer.
	var wait := FIRST_CARDS - director.clock if Evolve.runs == 1 and director.sector == 1 else 0.0
	if wait > 0.0:
		get_tree().create_timer(wait, false).timeout.connect(_deal)
	else:
		_deal()

func _deal() -> void:
	if _over or not _ship.is_alive():
		return
	hud.hush()
	var hurt := arsenal.hull < arsenal.hull_most and build.level("glass") == 0
	# Two cards until the first sector is behind the player.
	var offers := build.offers(2 if Evolve.opened == 0 else 4 if Evolve.has("choice") else 3, hurt)
	if offers.all(func(id: String): return id in ["repair", "sparks"]):
		# A ship with nothing left to learn is not stopped for small change.
		_picks = 0
		arsenal.repair(1 if hurt else 0)
		_earn(REPAIR_SPARKS)
		return
	cards.present(offers, build, swaps)

func _on_swap() -> void:
	if swaps > 0:
		swaps -= 1
		_deal()

func _on_chosen(id: String) -> void:
	_picks -= 1
	match id:
		"repair": arsenal.repair()
		"sparks": _earn(REPAIR_SPARKS)
		_: _gain(id)
	if _picks > 0:
		_deal()
		return
	cards.done()
	hud.resume()
	# A moment to find the ship again after reading.
	arsenal.safe_for = maxf(arsenal.safe_for, 1.0)

## Add something to the ship, and to what lasts if it is a first.
func _gain(id: String) -> void:
	build.take(id)
	if id == "plating":
		arsenal.grow_hull()
	if Kit.FUSIONS.has(id):
		_celebrate(id)
	_twin_strength()
	arsenal.refresh()
	GameSession.exp_rate = (1.0 + 0.06 * Evolve.has("learn")) * (1.0 + 0.10 * build.level("magnet")) * (1.35 if build.level("beacon") else 1.0)
	MultBit.pull = (1.0 + 0.35 * build.level("magnet")) * (1.0 + 0.20 * Evolve.has("magnet"))
	director.more = 1.22 if build.level("beacon") else 1.0
	for part: String in build.levels:
		if Kit.ABILITIES.has(part) and build.level(part) >= Kit.ABILITY_MAX and not part in Evolve.starters:
			Evolve.starters.append(part)
			Evolve.save()
			news.append("You can now start a run with %s" % Kit.ABILITIES[part].name)
	hud.refresh()

func _twin_strength() -> void:
	var lv := build.level("twin")
	if lv > 0:
		_twin.set_strength([0.0, 0.75, 0.95, 0.95, 1.2, 1.2][lv], [6.0, 6.0, 6.0, 4.0, 4.0, 2.5][lv])

func _celebrate(fusion: String) -> void:
	var color: Color = Kit.FUSIONS[fusion].color
	hud.toast(Kit.FUSIONS[fusion].name, "%s and %s are now one" % [Kit.info(Kit.FUSIONS[fusion].of[0]).name, Kit.info(Kit.FUSIONS[fusion].of[1]).name], color)
	for i in 3:
		var w := Arsenal.Wave.new()
		w.at = _ship.global_position
		w.reach = 420.0 + 260.0 * i
		w.damage = 70.0 if i == 0 else 0.0
		w.tint = Color(color.r * 1.7, color.g * 1.7, color.b * 1.7)
		arsenal._waves.append(w)
	arsenal.grid.disturb(_ship.global_position, 5200.0, 700.0)
	Settings.buzz(80)
	if not fusion in Evolve.found:
		Evolve.found.append(fusion)
		news.append("New fusion: %s" % Kit.FUSIONS[fusion].name)
		_earn(12)

func _on_prize(at: Vector2) -> void:
	var p := Prize.new()
	p.position = at
	p.taken.connect(_on_prize_taken)
	_main.add_child.call_deferred(p)

func _on_prize_taken() -> void:
	_earn(3)
	Settings.buzz(45)
	Main.spawn_death_vfx(_ship.global_position, Color(2.2, 1.5, 0.5), true)
	var id := build.raisable()
	if id == "":
		arsenal.repair()
		hud.toast("Repaired", "Your ship already has every upgrade", Look.AMBER)
		return
	_gain(id)
	hud.toast("Free upgrade: %s" % Kit.info(id).name, Kit.says(id, build.level(id)), Kit.info(id).color)

# --- sectors -----------------------------------------------------------------------

func _on_sector(sector: int) -> void:
	hud.refresh()
	if sector == 1 and Evolve.runs == 1:
		hud.toast("Drag to steer", "Your ship aims and shoots by itself", Look.BLUE)
		hud.tell("Sector 1", director.news(), Look.BLUE)
	elif sector == 1 and Evolve.depth_open > 1:
		hud.toast("Sector 1", "Difficulty %d. %s" % [Evolve.depth, Kit.depth_line(Evolve.depth)], Look.BLUE)
	else:
		hud.toast("Sector %d" % sector, director.news(), Look.BLUE)

func _on_cleared(sector: int, boss: bool) -> void:
	cleared = sector
	var pay := 6 + 4 * mini(sector, 8) + (0 if not boss else 15 if sector == 3 else 40)
	_earn(roundi(pay * (1.0 + 0.35 * (Evolve.depth - 1))))
	if build.level("glass") == 0 and (Evolve.depth < 8 or boss):
		arsenal.repair()
	_open_next()
	if sector == Director.SECTORS:
		var next := mini(Evolve.depth + 1, Kit.DEEPEST)
		if next > Evolve.depth_open:
			Evolve.depth_open = next
			news.push_front("Difficulty %d is open" % next)
			Evolve.save()

func _earn(amount: int) -> void:
	earned += amount
	Evolve.earn(amount)

# --- the end ------------------------------------------------------------------------

func finish() -> void:
	if _over:
		return
	_settle()
	var score := GameSession.current_score
	var record := score > Evolve.best_score
	Evolve.best_score = maxi(Evolve.best_score, score)
	if Evolve.depth * 100 + director.sector > Evolve.best_depth * 100 + Evolve.best_sector:
		Evolve.best_depth = Evolve.depth
		Evolve.best_sector = director.sector
	# Nobody flies a run for nothing: without a sector cleared, one step opens now.
	if cleared == 0:
		_open_next()
	if not Evolve.shop and Evolve.sparks >= Evolve.price("guns"):
		Evolve.shop = true
		news.push_front("Sparks buy upgrades that last. See the Hangar")
	Evolve.save()
	hud.hush()
	hud.visible = false
	result.show_run(self, score, record)

## Kills count for a few Sparks too, so even a short run brings something home.
func _settle() -> void:
	_over = true
	_earn(2 + _kills / 40)

func _exit_tree() -> void:
	if not _over:
		_settle()
	GameSession.exp_rate = 1.0
	MultBit.pull = 1.0
