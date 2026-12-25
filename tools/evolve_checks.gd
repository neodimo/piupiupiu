extends Node
## The checks behind evolve_check.gd.

var _bad := 0
var _done := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_environment("PIU_RELAUNCH"):
		_after_relaunch()
	else:
		_offers()
		_opening()
		_saving()
		_trading()
		await _runs()
	print("%d checks, %d problems" % [_done, _bad])
	get_tree().quit(1 if _bad else 0)

func _is(ok: bool, what: String) -> void:
	_done += 1
	if not ok:
		_bad += 1
		printerr("PROBLEM  " + what)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

# --- the cards -----------------------------------------------------------------

func _offers() -> void:
	var ring := Kit.ABILITIES.keys()
	for i in ring.size():
		_is(Kit.fusion_of(ring[i], ring[(i + 1) % ring.size()]) != "", "%s and the next ability have no fusion" % ring[i])
	_is(Kit.FUSIONS.size() == 12, "there should be twelve fusions")
	var same := 0
	var sets := 0
	var fused := {}
	for n in 400:
		var b := Build.new()
		b.rng.seed = n
		b.take(ring[n % 12])
		var before := []
		for lv in 45:
			var ready := b.ready_fusions()
			var o := b.offers(4 if n % 2 else 3, n % 5 == 0)
			_is(o.size() >= 1, "an empty set of cards")
			for k in o.size():
				_is(o.find(o[k]) == k, "%s twice on one set of cards" % o[k])
				if Kit.ABILITIES.has(o[k]):
					_is(b.level(o[k]) < Kit.ABILITY_MAX, "%s offered past its last level" % o[k])
					_is(b.level(o[k]) > 0 or b.slots().size() < Kit.ABILITY_SLOTS, "a new ability offered with no slot free")
				elif Kit.CORES.has(o[k]):
					_is(b.level(o[k]) < Kit.CORES[o[k]].max, "%s offered past its last level" % o[k])
			if not ready.is_empty():
				_is(o.any(func(id): return id in ready), "a fusion was ready and not offered")
			var sorted := o.duplicate()
			sorted.sort()
			sets += 1 if lv < 22 else 0
			if sorted == before and lv < 22:
				same += 1
			before = sorted
			b.take(o[b.rng.randi() % o.size()])
			_is(b.slots().size() <= Kit.ABILITY_SLOTS and b.cores().size() <= Kit.CORE_SLOTS, "more than fits in the slots")
		for f in b.fused:
			fused[f] = true
	_is(fused.size() == 12, "only %d fusions ever came up" % fused.size())
	print("the same cards twice running: %d of %d sets" % [same, sets])

# --- opening one by one -------------------------------------------------------------

func _opening() -> void:
	# The list holds everything exactly once.
	var all: Array = Kit.FIRST.duplicate()
	for o in Kit.OPENS:
		all.append_array(o.ids)
		_is(o.has("name") or o.ids.size() == 1, "an opening has no name")
	_is(all.size() == Kit.ABILITIES.size() + Kit.CORES.size(), "something never opens, or opens twice")
	for id: String in Kit.ABILITIES.keys() + Kit.CORES.keys():
		_is(id in all, "%s never opens" % id)
	_is(Kit.opening(Kit.FUSE_STEP - 1).name == "Fusions" and Kit.opening(Kit.SWAP_STEP - 1).name == "Other cards", "fusions or other cards open at the wrong step")
	for u: String in Kit.HANGAR:
		_is(Kit.HANGAR[u].at <= Kit.OPENS.size(), "%s never goes on the shelf" % u)
	Evolve._blank()
	for step in Kit.OPENS.size() + 1:
		var shut := Evolve.shut()
		for n in 60:
			var b := Build.new()
			b.rng.seed = n + step * 100
			b.shut = shut
			b.fuses = Evolve.can_fuse()
			b.pays = false
			b.take("fan")
			if step > 0 and not Kit.OPENS[step - 1].ids.is_empty():
				b.fresh_first = Kit.OPENS[step - 1].ids[0]
				_is(b.fresh_first in b.offers(3), "what just opened is not on the next cards")
			for lv in 40:
				var o := b.offers(2 if step == 0 else 3, false)
				if o.is_empty():
					break
				for id in o:
					_is(not shut.has(id), "%s came up before it was opened" % id)
					_is(Evolve.can_fuse() or not Kit.FUSIONS.has(id), "a fusion came up before fusions were opened")
					_is(id != "sparks", "Sparks came up before the shop was open")
					_is(o.count(id) == 1, "%s twice on one set of cards" % id)
				b.take(o[b.rng.randi() % o.size()])
		_is(Evolve.open_next() == (step if step < Kit.OPENS.size() else -1), "the steps do not open in order")
	_is(Evolve.all_open() and Evolve.shut().is_empty(), "something is still shut at the end")
	Evolve._blank()

## Two sets of progress that change places, and what someone who played before gets.
func _trading() -> void:
	var f := FileAccess.open(Evolve.PATH, FileAccess.WRITE)
	f.store_string("[evolve]\nversion=1\nsparks=77\nowned={\"hull\":1}\ndepth=2\ndepth_open=2\nstarter=\"wake\"\nstarters=[\"fan\",\"drones\",\"wake\",\"arc\"]\nfound=[\"prism\"]\nbest_score=5000\nbest_sector=4\nruns=6\n")
	f.close()
	Evolve.load_all()
	var whole := func() -> bool: return Evolve.sparks == 77 and Evolve.has("hull") == 1 and Evolve.depth_open == 2 and Evolve.starter == "wake" and "arc" in Evolve.starters and Evolve.found == ["prism"] and Evolve.best_score == 5000 and Evolve.runs == 6 and Evolve.all_open() and Evolve.shop
	_is(whole.call() and Evolve.ask, "an older save lost something")
	Evolve.save()
	Evolve.load_all()
	_is(whole.call() and Evolve.ask, "saving an older save lost something")
	_is(Evolve.trade() and Evolve.has_other() and Evolve.runs == 0 and Evolve.opened == 0 and Evolve.sparks == 0 and Evolve.starters == ["fan"] and not Evolve.ask, "the new start is not a new start")
	_is(Evolve.other().runs == 6 and Evolve.other().best_score == 5000, "what was put aside reads wrong")
	Evolve.sparks = 9
	Evolve.runs = 2
	Evolve.open_next()
	Evolve.load_all()
	_is(Evolve.sparks == 9 and Evolve.opened == 1, "the new start was not saved")
	_is(Evolve.trade() and whole.call() and not Evolve.ask, "the old progress did not come back whole")
	_is(Evolve.trade() and Evolve.sparks == 9 and Evolve.opened == 1 and Evolve.runs == 2, "the new start did not come back whole")
	# Cut off half way: before the set in use was put aside, and after.
	var dir := DirAccess.open("user://")
	dir.copy(Evolve.OTHER, Evolve.OTHER + ".in")
	Evolve._mend_trade()
	Evolve.load_all()
	_is(Evolve.sparks == 9 and Evolve.other().runs == 6, "a trade cut off early lost something")
	dir.copy(Evolve.OTHER, Evolve.OTHER + ".in")
	dir.copy(Evolve.PATH, Evolve.OTHER)
	Evolve._mend_trade()
	Evolve.load_all()
	_is(whole.call() and Evolve.other().runs == 2, "a trade cut off late lost something")
	_is(not FileAccess.file_exists(Evolve.OTHER + ".in"), "a trade left its spare file behind")
	# A file from before, with nothing in it yet, is simply a new player's.
	Evolve._blank()
	f = FileAccess.open(Evolve.PATH, FileAccess.WRITE)
	f.store_string("[evolve]\nversion=1\nsparks=0\nruns=0\n")
	f.close()
	Evolve.load_all()
	_is(Evolve.opened == 0 and not Evolve.ask and Evolve.starters == ["fan"], "someone who never played was taken for a veteran")

# --- the save file ----------------------------------------------------------------

func _saving() -> void:
	Evolve.sparks = 50
	_is(not Evolve.buy("wind"), "bought something it could not pay for")
	_is(Evolve.buy("guns") and Evolve.sparks == 20 and Evolve.has("guns") == 1, "a purchase went wrong")
	Evolve.refund()
	_is(Evolve.sparks == 50 and Evolve.has("guns") == 0, "a refund went wrong")
	Evolve.buy("guns")
	Evolve.save()
	# A file cut short falls back to the one before it.
	var f := FileAccess.open(Evolve.PATH, FileAccess.WRITE)
	f.store_string("[evol")
	f.close()
	Evolve.sparks = 0
	Evolve.owned = {}
	Evolve.load_all()
	_is(Evolve.sparks == 20 and Evolve.has("guns") == 1, "a damaged file lost the progress")
	# Nonsense in it is held within limits.
	f = FileAccess.open(Evolve.PATH, FileAccess.WRITE)
	f.store_string("[evolve]\nsparks=-9\nowned={\"guns\":99,\"nonsense\":3}\ndepth=77\ndepth_open=\"x\"\nstarter=\"nope\"\nstarters=[\"halo\",5]\nfound=7\n")
	f.close()
	Evolve.load_all()
	_is(Evolve.sparks == 0 and Evolve.has("guns") == 5 and Evolve.has("nonsense") == 0 and Evolve.depth == 1 and Evolve.starter == "fan" and "halo" in Evolve.starters, "nonsense in the file got through")

## The first run of all, as a new player gets it.
func _first_run() -> void:
	var tree := get_tree()
	Evolve._blank()
	Evolve.save()
	tree.change_scene_to_file("res://scenes/TitleScreen.tscn")
	await _wait(0.4)
	tree.current_scene._evolve()
	await _wait(0.5)
	var run: EvolveRun = tree.current_scene.evolve
	_is(run != null and run.build.level("fan") == 1 and run.swaps == 0, "the first run does not start at once")
	await _teaching(run)
	_is(run.cards.visible and run.cards._cards.size() == 2 and not run.cards._swap.visible, "the first cards are not two, without a swap")
	_is(run.cards._cards.map(func(c): return c.get_meta("id")) == ["drones", "halo"], "the first cards are not the two they should be")
	run.cards.chosen.emit("halo")
	await _wait(0.4)
	_is(run.arsenal.quiet and run.arsenal.solo == "halo" and run.arsenal.solo_for > 0.0 and run.director.hold, "the new ability is not alone")
	(_child(run, "Opening") as Opening)._finish()
	await _wait(0.2)
	_is(Evolve.taught and not run.director.hold and not run.arsenal.quiet and run.arsenal.safe_for < 3.0, "the opening left something held back")
	_is(FileAccess.get_file_as_string(Evolve.PATH).contains("taught=true"), "it was not saved that the opening was played")
	run.director.clock = Director.LENGTH + 1.0
	await _wait(0.2)
	_is(run.director.sector == 2 and Evolve.opened == 1, "clearing a sector opened nothing")
	# The ship may have levelled up by itself by now, and then the cards are out.
	if not run.cards.visible:
		_is(run.build.fresh_first == "seekers", "what opened does not wait for the next cards")
		GameSession.add_points(10, 80)
	_is(run.cards.visible and run.cards._cards.size() == 3 and run.cards._cards.any(func(c): return c.get_meta("id") == "seekers"), "what opened is not on the next cards")
	run.cards.chosen.emit("seekers")
	for k in 2:
		run._on_cleared(2 + k, false)
	run.finish()
	_is(run.result.visible and Evolve.opened == Kit.OPENS_A_RUN, "a run opened more or less than it may")
	Evolve._blank()
	Evolve.sparks = 28
	run.result._again()
	await _wait(0.5)
	run = tree.current_scene.evolve
	run.finish()
	_is(Evolve.opened == 1 and Evolve.shop and run.result._buttons[1].visible, "a short run opened nothing, or the shop stayed shut")
	Evolve.on = false
	Evolve._blank()
	Evolve.taught = true
	Evolve.opened = Kit.OPENS.size()
	Evolve.shop = true

## The opening of the first run, up to its cards.
func _teaching(run: EvolveRun) -> void:
	var o := _child(run, "Opening") as Opening
	var ship := run.arsenal.ship
	_is(o != null and run.director.hold and run.lesson and get_tree().get_nodes_in_group("enemies").is_empty(), "the opening did not start on an empty field")
	_is(run.hud._row.modulate.a == 0.0, "the display is up before there is something to show")
	await _wait(1.4)
	_is(o.lost() > 0.9, "nobody shows a ship that is left alone how to fly")
	o._flown = 9999.0
	for count: int in [1, 2, 5]:
		await _wait(0.8)
		_is(get_tree().get_nodes_in_group("enemies").size() == count, "the opening set out %d enemies and not %d" % [get_tree().get_nodes_in_group("enemies").size(), count])
		if count == 1:
			_is(run.arsenal._shots.is_empty(), "the gun fired before its target could be seen")
			ship.hit()
			_is(run.arsenal.hull == run.arsenal.hull_most, "the ship was hurt in the opening")
			await _wait(0.8)
			_is(not run.arsenal._shots.is_empty() or o._sleepers.is_empty(), "the gun does not fire at the first target")
		for e in get_tree().get_nodes_in_group("enemies"):
			e.take_damage(9999)
		await _wait(0.1)
		run.arsenal.quiet = true   # or it would have shot the next ones before they are counted
		run.arsenal._shots.clear()
		if count < 5:
			await _wait(0.5)
	await _wait(0.3)

func _child(run: EvolveRun, type: String) -> Node:
	for n in run.arsenal.ship.get_parent().get_children():
		if n.get_script() != null and n.get_script().get_global_name() == type and not n.is_queued_for_deletion():
			return n
	return null

# --- whole runs ----------------------------------------------------------------------

func _runs() -> void:
	var tree := get_tree()
	GameSession.high_score = 777
	GameSession._save_high_score()
	Settings.save_settings()
	var kept := FileAccess.get_file_as_bytes("user://hs.dat")
	var kept_settings := FileAccess.get_file_as_bytes("user://settings.cfg")
	await _first_run()
	Evolve.runs = 3
	Evolve.sparks = 100
	Evolve.owned = {"hull": 1, "start": 1, "look": 1}
	Evolve.starter = "halo"
	Evolve.starters.append("halo")
	tree.change_scene_to_file("res://scenes/Hangar.tscn")
	await _wait(0.4)
	_is(tree.current_scene._go != null and not Evolve.on, "the Hangar did not open")
	tree.current_scene._go.pressed.emit()
	await _wait(0.6)
	var run: EvolveRun = tree.current_scene.evolve
	var ship: Player = tree.current_scene.get_node("Player")
	_is(run != null and run.arsenal.hull == 4 and run.build.level("halo") == 1, "the run did not start as it was set up")
	_is(run.cards.visible and tree.paused, "Head start did not deal its cards")
	var had := run.swaps
	run.cards.swapped.emit()
	_is(run.swaps == had - 1 and run.cards.visible, "swapping the cards went wrong")
	run.cards.chosen.emit(run.cards._cards[0].get_meta("id"))
	await _wait(0.1)
	_is(not run.cards.visible and not tree.paused, "the game did not go on after a card")
	# two levels at once deal two sets of cards
	GameSession.add_points(10, 60)
	GameSession.add_points(10, 60)
	_is(run.cards.visible, "a level brought no cards")
	var sets := 0
	while run.cards.visible and sets < 9:
		sets += 1
		run.cards.chosen.emit(run.cards._cards[0].get_meta("id"))
	_is(sets == 2, "two levels dealt %d sets of cards" % sets)
	# pause and go on
	tree.current_scene.get_node("PauseMenu").open_menu()
	var clock := run.director.clock
	await _wait(0.3)
	_is(is_equal_approx(clock, run.director.clock), "the sector clock ran while paused")
	tree.current_scene.get_node("PauseMenu").close_menu()
	# clearing the sixth sector opens the next Depth and is banked at once
	Evolve.depth = 1
	Evolve.depth_open = 1
	run.director.sector = 6
	run.director.clock = Director.LENGTH + 1.0
	await _wait(0.2)
	_is(run.director.sector == 6, "a boss sector ended without its boss")
	for b in run.director._bosses:
		b.queue_free()
	var purse := Evolve.sparks
	await _wait(0.4)
	_is(run.director.sector == 7 and Evolve.depth_open == 2, "the next Depth did not open")
	_is(Evolve.sparks > purse, "clearing a sector paid nothing")
	# hits, then the end
	for k in 9:
		run.arsenal.safe_for = 0.0
		run.arsenal._lit = 0.0
		ship.hit()
	await _wait(0.2)
	_is(not ship.is_alive() and run.result.visible and run.earned > 0, "the run did not end with its result")
	_is(FileAccess.get_file_as_bytes("user://hs.dat") == kept and GameSession.high_score == 777, "Evolve touched the Arcade best")
	_is(FileAccess.get_file_as_bytes("user://settings.cfg") == kept_settings, "Evolve touched the settings")
	run.result._again()
	await _wait(0.5)
	var next: EvolveRun = tree.current_scene.evolve
	_is(next != null and next != run and next.director.sector == 1 and next.arsenal.hull == 4 and GameSession.level == 0, "Fly again did not start clean")
	if next.cards.visible:
		next.cards.chosen.emit(next.cards._cards[0].get_meta("id"))
	# leaving half way keeps what was earned
	purse = Evolve.sparks
	tree.current_scene.get_node("PauseMenu")._exit_to_title()
	await _wait(0.4)
	_is(Evolve.sparks > purse and not Evolve.on, "leaving a run lost its Sparks")
	# Arcade: levels never stop the game, and the gun grows the same way each time
	tree.current_scene._start()
	await _wait(0.4)
	_is(tree.current_scene.evolve == null, "Arcade started an Evolve run")
	var arcade: Player = tree.current_scene.get_node("Player")
	GameSession.add_points(1, 45)
	_is(not tree.paused and arcade._shot_count == 2, "the first Arcade level did not add a second shot")
	arcade.hit()
	_is(FileAccess.get_file_as_bytes("user://hs.dat") == kept, "a low score replaced the best")
	Evolve.sparks = 4321
	Evolve.depth_open = 3
	Evolve.starter = "halo"
	Evolve.save()

func _after_relaunch() -> void:
	_is(Evolve.sparks == 4321 and Evolve.depth_open == 3 and Evolve.starter == "halo" and Evolve.has("hull") == 1, "a relaunch lost the progress")
	_is(GameSession.high_score == 777, "a relaunch lost the Arcade best")
