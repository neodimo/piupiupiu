extends SceneTree
## Layout check for every screen of the game on every simulated phone screen.
##
##   godot --headless --path . -s tools/layout_check.gd
##
## Fails if a button or a line of text leaves the safe area, crosses the iPhone
## Duo's crease or overlaps another, if the view shows past the arena anywhere
## but under the camera column or home indicator, or if changing displays during
## a run loses anything. Set PIU_SHOTS=<folder> (and run without --headless) to
## save a picture of each screen at the phone's real pixel size, and
## PIU_ONLY=<screen name> to check one phone screen.

var _layout: Node
var _failures := 0
var _checked := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_layout = root.get_node("ScreenLayout")
	_check_version()
	var only := OS.get_environment("PIU_ONLY")
	for screen: String in _layout.SIM_SCREENS:
		if only != "" and only != screen:
			continue
		_layout.simulate(screen, 3.0)
		await _frames(3)
		await _check_screen(screen)
	if only == "":
		await _check_live_switch()
	print("%d placements checked, %d problems" % [_checked, _failures])
	quit(1 if _failures > 0 else 0)

## The game shows one version number and TestFlight lists another; they are kept
## in two files and have to agree.
func _check_version() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var listed: String = presets.get_value("preset.0.options", "application/short_version", "")
	var shown: String = ProjectSettings.get_setting("application/config/version")
	_checked += 1
	if listed != shown:
		_fail("version", "the game says %s and the iOS build says %s" % [shown, listed])

func _check_screen(screen: String) -> void:
	await _open("TitleScreen")
	_check_logo(screen)
	await _inspect(screen, "title")
	await _open("Settings")
	await _inspect(screen, "settings")
	var game := await _open_game()
	await create_timer(1.2).timeout
	_check_camera(screen, game)
	await _inspect(screen, "play")
	game.get_node("PauseMenu").open_menu()
	await _inspect(screen, "pause")
	game.get_node("PauseMenu").close_menu()
	root.get_node("GameSession").current_score = 123456
	game._on_game_over()
	await _inspect(screen, "game_over")
	await _check_evolve(screen)

## The logo's letters have to be large, on the screen, and off the camera's corner,
## the crease and the buttons.
func _check_logo(screen: String) -> void:
	var logo: TextureRect = current_scene.get_node("UI/Logo")
	var img := logo.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var s: float = logo.size.x / img.get_width()
	var at: Vector2 = current_scene._logo_rest.position
	var letters := Rect2(at + Vector2(26, 34) * s, Vector2(703, 656) * s)
	_checked += 1
	if not Rect2(Vector2.ZERO, _layout.view).encloses(letters):
		_fail(screen + "/title", "the logo leaves the screen: %s" % letters)
	if letters.size.x < minf(_layout.view.x, _layout.view.y) * 0.5:
		_fail(screen + "/title", "the logo is only %d wide" % letters.size.x)
	var keep_off: Array[Rect2] = [_layout.lens, _crease_rect(), current_scene._settings.get_global_rect()]
	for b: Button in current_scene._modes:
		keep_off.append(b.get_global_rect())
	var corner: Rect2 = Rect2(_layout.safe.end.x, 0, _layout.view.x - _layout.safe.end.x, _layout.low.position.y)
	if _layout.lens.has_area():
		keep_off.append(corner)
	for y in range(0, img.get_height(), 5):
		for x in range(0, img.get_width(), 5):
			if img.get_pixel(x, y).a > 0.5:
				for r in keep_off:
					if r.has_point(at + Vector2(x, y) * s):
						_fail(screen + "/title", "the logo touches %s" % r)
						return

## The Evolve mode's own screens, each with as much on it as there can be.
func _check_evolve(screen: String) -> void:
	var evolve := root.get_node("Evolve")
	var kept := {}
	for key in ["sparks", "owned", "depth", "depth_open", "starter", "starters", "found", "best_score", "best_sector", "best_depth", "runs", "opened", "shop", "ask", "taught"]:
		kept[key] = evolve.get(key)
	# someone new: the Hangar with next to nothing in it, and the first cards
	evolve._blank()
	evolve.runs = 1
	evolve.opened = 1
	await _open("Hangar")
	await _inspect(screen, "hangar_new")
	current_scene._read("")
	await _inspect(screen, "hangar_new_lock")
	evolve.shop = true
	evolve.sparks = 40
	evolve.opened = 5
	evolve.found.assign(["sawmoons"])
	await _open("Hangar")
	current_scene._read("drones")
	await _inspect(screen, "hangar_some")
	current_scene._show_shop(true)
	await _inspect(screen, "upgrades_new")
	evolve.ask = true
	await _open("Hangar")
	await _inspect(screen, "hangar_ask")
	evolve._blank()
	evolve.on = true
	evolve.runs = 1
	var first := await _open_game()
	await create_timer(0.8).timeout
	await _inspect(screen, "evolve_new")
	first.evolve.first_cards()
	await _inspect(screen, "cards_new")
	first.evolve.cards.done()
	first.evolve.hud.wake()
	first.evolve.hud.present("fusions", "Fusions", Color.WHITE)
	await create_timer(0.5).timeout
	await _inspect(screen, "evolve_unlock")
	first.evolve.hud.hush()
	first.evolve.finish()
	await _inspect(screen, "result_new")
	evolve.on = false
	evolve._blank()
	evolve.taught = true
	evolve.opened = Kit.OPENS.size()
	evolve.shop = true
	evolve.starters.assign(["fan", "drones", "wake"])
	evolve.sparks = 12345
	evolve.runs = 6
	evolve.best_score = 1234567
	await _open("Settings")
	current_scene._scroll_a.scroll_vertical = 1400   # down to Evolve's own card on an upright phone
	current_scene._scroll_a.set_deferred("scroll_vertical", 1400)
	await _inspect(screen, "settings_evolve")
	evolve.owned = {"hull": 2, "choice": 1, "look": 3}
	evolve.depth_open = 20
	evolve.depth = 12
	await _open("Hangar")
	await _inspect(screen, "hangar")
	for id: String in ["twin", "comet"]:   # long words, and one that is still locked
		current_scene._read(id)
		await _inspect(screen, "hangar_" + id)
	current_scene._show_shop(true)
	await _inspect(screen, "upgrades")
	evolve.on = true
	var game := await _open_game()
	var run: Node = game.evolve
	for id: String in ["fan", "fan", "lance", "lance", "lance", "prism", "nova", "twin", "wake", "amplify", "reach", "glass"]:
		run._gain(id)
	run.hud.toast("Stormfront", Color.WHITE)
	await create_timer(0.8).timeout
	_check_camera(screen, game)
	await _inspect(screen, "evolve_play")
	var typed: Array[String] = ["duet", "wake", "tether", "glass"]
	run.hud.hush()
	run.cards.present(typed, run.build, 3)
	await _inspect(screen, "cards_four")
	typed = ["halo", "comet", "beacon"]
	run.cards.present(typed, run.build, 1)
	await _inspect(screen, "cards_three")
	run.cards.done()
	run.news.assign(["stormfront"])
	run.opened.assign(["echo", "glass"])
	root.get_node("GameSession").current_score = 98765432
	run.finish()
	await _inspect(screen, "result")
	for key in kept:
		evolve.set(key, kept[key])
	evolve.on = false
	evolve.save()

func _open(scene: String) -> Node:
	change_scene_to_file("res://scenes/%s.tscn" % scene)
	await _frames(4)
	return current_scene

func _open_game() -> Node:
	load("res://scripts/Main.gd").demo_mode = false
	root.get_node("Settings").god_mode = true
	return await _open("Main")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _fail(where: String, what: String) -> void:
	_failures += 1
	printerr("PROBLEM  %s: %s" % [where, what])

func _inspect(screen: String, state: String) -> void:
	await _frames(3)
	var where := "%s/%s" % [screen, state]
	var safe: Rect2 = _layout.safe.grow(1.0)
	var lens: Rect2 = _layout.lens
	var crease := _crease_rect()
	var found: Array[Dictionary] = []
	# A full-screen menu covers what is under it, so look at the menu alone.
	var top: Node = current_scene
	if state == "pause":
		top = current_scene.get_node("PauseMenu")._panel
	elif state.begins_with("cards"):
		top = current_scene.evolve.cards
	elif state.begins_with("result"):
		top = current_scene.evolve.result
	for c: Control in _controls(top):
		var r := _drawn_rect(c)
		if r.size.x < 1.0:
			continue
		_checked += 1
		var label := "%s '%s'" % [c.get_class(), c.get("text")]
		if c is Label and c.clip_text and c.get_line_count() * c.get_line_height() > c.size.y + 12.0:
			_fail(where, "%s is cut short" % label)
		if _in_scroll(c):
			# Scrolled rows only have to fit sideways. On the folded Duo held upright
			# they have the whole width and start under the camera itself.
			var room: Rect2 = safe if not lens.has_area() else (_layout.low as Rect2).grow(-20.0)
			if r.position.x < room.position.x or r.end.x > room.end.x:
				_fail(where, "%s is wider than the safe area %s" % [label, r])
			var window := _window_of(c)
			if window.intersects(lens):
				_fail(where, "%s can scroll under the camera" % label)
			if _layout.crease == _layout.Crease.VERTICAL and r.intersects(crease):
				_fail(where, "%s crosses the crease" % label)
			continue
		if not safe.encloses(r) and not (_layout.low as Rect2).grow(1.0).encloses(r) and not (_layout.column as Rect2).grow(1.0).encloses(r):
			_fail(where, "%s leaves the safe area: %s outside %s" % [label, r, safe])
		if r.intersects(crease):
			_fail(where, "%s crosses the crease" % label)
		for other in found:
			if c.has_meta("round") and other.node.has_meta("round"):   # corners may cross, circles may not
				if r.get_center().distance_to(other.rect.get_center()) < (r.size.x + other.rect.size.x) * 0.5:
					_fail(where, "%s touches %s" % [label, other.label])
				continue
			if r.intersects(other.rect) and not other.node.is_ancestor_of(c) and not c.is_ancestor_of(other.node):
				_fail(where, "%s overlaps %s" % [label, other.label])
		found.append({"rect": r, "label": label, "node": c})
	await _shot(screen, state)

## Text and buttons on show. World-space labels (score popups) are part of play.
func _controls(n: Node, out: Array[Control] = []) -> Array[Control]:
	for child in n.get_children():
		if child is CanvasLayer and not child.visible:
			continue
		if child is CanvasItem and not child.is_visible_in_tree():
			continue
		if (child is Label or child is Button or child is Slider) and child.get_canvas_layer_node() != null and child.modulate.a > 0.01:
			out.append(child)
		_controls(child, out)
	return out

func _in_scroll(c: Node) -> bool:
	while c:
		if c is ScrollContainer:
			return true
		c = c.get_parent()
	return false

## What shows of the list that `c` is in.
func _window_of(c: Node) -> Rect2:
	while not c is ScrollContainer:
		c = c.get_parent()
	return (c as Control).get_global_rect()

## Where the text itself is, since a label's box can be wider than its words.
func _drawn_rect(c: Control) -> Rect2:
	var r := c.get_global_rect()
	if c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var w := 0.0
		var h := 0.0
		for line in c.text.split("\n"):
			var s: Vector2 = c.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size"))
			w = maxf(w, s.x)
			h += s.y
		match c.horizontal_alignment:
			HORIZONTAL_ALIGNMENT_CENTER: r.position.x += (r.size.x - w) * 0.5
			HORIZONTAL_ALIGNMENT_RIGHT: r.position.x += r.size.x - w
		r.size = Vector2(w, maxf(h, 1.0))
	return r

func _crease_rect() -> Rect2:
	var v: Vector2 = _layout.view
	match _layout.crease:
		_layout.Crease.VERTICAL: return Rect2(v.x * 0.5 - 1.0, 0, 2.0, v.y)
		_layout.Crease.HORIZONTAL: return Rect2(0, v.y * 0.5 - 1.0, v.x, 2.0)
	return Rect2(-10, -10, 1, 1)

## Drive the ship into each corner; the safe area must only ever show arena.
func _check_camera(screen: String, game: Node) -> void:
	var cam: Camera2D = game.get_node("Camera")
	var player: Node2D = game.get_node("Player")
	var arena: Script = load("res://scripts/Arena.gd")
	var half: Vector2 = arena.half + Vector2(cam.WALL + 3.0, cam.WALL + 3.0)
	var world: Vector2 = _layout.view / cam.zoom.x
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		player.global_position = corner * arena.inner()
		cam.global_position = player.global_position * cam.follow + cam._bias
		cam.force_update_scroll()
		var origin := cam.get_screen_center_position() - world * 0.5
		var seen := Rect2(origin + _layout.safe.position / cam.zoom.x, _layout.safe.size / cam.zoom.x)
		_checked += 1
		if not Rect2(-half, half * 2.0).encloses(seen):
			_fail(screen + "/camera", "shows past the arena at %s: %s" % [corner, seen])
		if not seen.has_point(player.global_position):
			_fail(screen + "/camera", "ship leaves the safe area at %s" % corner)
	player.global_position = Vector2.ZERO

## Open, turn and close the phone in the middle of a run.
func _check_live_switch() -> void:
	_layout.simulate("duo_outer_portrait", 3.0)
	await _frames(3)
	var game := await _open_game()
	var session := root.get_node("GameSession")
	await create_timer(4.0).timeout
	session.add_points(50)
	var pause: CanvasLayer = game.get_node("PauseMenu")
	var player: Node2D = game.get_node("Player")
	for step: Array in [["duo_inner_landscape", true], ["duo_inner_portrait", false], ["duo_outer_portrait", true], ["duo_outer_landscape", false]]:
		var before := [session.current_score, session.level, player.global_position, get_nodes_in_group("enemies").size()]
		player._begin_stick(Vector2(300, 300))
		player._update_stick(Vector2(900, 300))
		_layout.simulate(step[0], 3.0)
		_layout._refresh()
		var after := [session.current_score, session.level, player.global_position, get_nodes_in_group("enemies").size()]
		_checked += 1
		if before != after:
			_fail("switch to " + step[0], "run changed from %s to %s" % [before, after])
		if player._joy_vec != Vector2.ZERO:
			_fail("switch to " + step[0], "ship still steered by the old touch")
		if paused != step[1]:
			_fail("switch to " + step[0], "paused is %s" % paused)
		var was := player.global_position
		_check_camera("switch to " + step[0], game)
		player.global_position = was
		if game != current_scene:
			_fail("switch to " + step[0], "the run was restarted")
		await _frames(3)
		pause.close_menu()
		await _frames(3)
	if Engine.time_scale != 1.0:
		_fail("switch", "game speed changed")

func _shot(screen: String, state: String) -> void:
	var dir := OS.get_environment("PIU_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s__%s.png" % [dir, screen, state])
