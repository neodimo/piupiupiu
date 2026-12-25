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
		_saving()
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

# --- whole runs ----------------------------------------------------------------------

func _runs() -> void:
	var tree := get_tree()
	GameSession.high_score = 777
	GameSession._save_high_score()
	Settings.save_settings()
	var kept := FileAccess.get_file_as_bytes("user://hs.dat")
	var kept_settings := FileAccess.get_file_as_bytes("user://settings.cfg")
	Evolve.sparks = 100
	Evolve.owned = {"hull": 1, "start": 1, "look": 1}
	Evolve.starter = "halo"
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
