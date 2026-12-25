extends Node2D
class_name Main
## Root bootstrap: camera, grid, player, spawner, menus.

static var instance: Main
## When true this Main is an unfocused background demo (title screen): the
## player auto-plays and never dies, and the HUD/music stay quiet.
static var demo_mode: bool = false

var _hud: Hud
var _stage: Stage
var _light: WorldEnvironment
var _dimming: Tween
var _bgm: AudioStreamPlayer
var _echo: EchoTwin
## The Evolve run in progress, or null in Arcade.
var evolve: EvolveRun

## What the gun gains at each Arcade level, in order. No cards and no stopping:
## every run grows the same way, so scores compare and the flow is never broken.
const ARCADE_STEPS := [
	["spread", "Twin shot"], ["overcharge", "Faster fire"], ["pierce", "Shots punch through"], ["spread", "Triple shot"],
	["overcharge", "Faster fire"], ["amplify", "Harder hits"], ["spread", "Four shots"], ["pierce", "Shots punch deeper"], ["overcharge", "Faster fire"], ["amplify", "Harder hits"],
]

## Before any child wakes up: they all read the arena's size.
func _enter_tree() -> void:
	Arena.fit(ScreenLayout.view)

func _ready() -> void:
	instance = self
	# The arena is drawn on a sheet of its own; the glow belongs to that sheet.
	visibility_layer = Stage.ARENA_BIT
	_stage = Stage.new()
	add_child(_stage)
	_light = $WorldEnvironment
	remove_child(_light)
	_stage.view.add_child(_light)
	_stage.lens = $PostFX/Screen.material
	_stage.lens.set_shader_parameter("stage", _stage.view.get_texture())
	_stage.lens.set_shader_parameter("dim", 0.0)
	_apply_post_fx()
	GameSession.reset()
	GameSession.game_over.connect(_on_game_over)
	GameSession.leveled_up.connect(_on_leveled_up)
	var backdrop := Backdrop.new()
	backdrop.custom_viewport = _stage.view
	add_child(backdrop)
	_hud = $HUD/Hud
	_hud.pause_button.pressed.connect($PauseMenu.open_menu)
	_echo = EchoTwin.new()
	add_child(_echo)
	var apron := ArenaApron.new()
	apron.z_index = -1
	add_child(apron)
	if demo_mode:
		$HUD.visible = false
	else:
		_start_music()
		if Evolve.on:
			evolve = EvolveRun.new()
			add_child(evolve)
			evolve.start(self, _echo)
	if OS.has_environment("PIU_CAPTURE"):
		_capture_after(float(OS.get_environment("PIU_CAPTURE")))

## Push the dialable post-processing settings into the live environment + shader.
func _apply_post_fx() -> void:
	_light.environment.glow_intensity = Settings.fx_glow
	_light.environment.glow_bloom = Settings.fx_bloom
	_stage.set_lens(Settings.fx_lens_distortion, Settings.fx_aberration)
	HdrOutput.apply()
	var screen := get_node_or_null("PostFX/Screen") as ColorRect
	if screen and screen.material:
		var m := screen.material as ShaderMaterial
		m.set_shader_parameter("aberration", Settings.fx_aberration)
		m.set_shader_parameter("vignette_strength", Settings.fx_vignette)
		m.set_shader_parameter("grain", Settings.fx_grain)
		m.set_shader_parameter("saturation", Settings.fx_saturation)
		m.set_shader_parameter("contrast", Settings.fx_contrast)
		m.set_shader_parameter("brightness", Settings.fx_brightness)
		m.set_shader_parameter("lens_distortion", Settings.fx_lens_distortion)

## Take the arena down while a menu is up. Only the arena: the display above it
## stays bright, and so does the menu.
func dim(amount: float) -> void:
	if _dimming:
		_dimming.kill()
	var m := $PostFX/Screen.material as ShaderMaterial
	_dimming = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_dimming.tween_property(m, "shader_parameter/dim", amount, 0.16)

## Score, level and the rest, which step aside for a menu that needs the room.
func show_display(on: bool) -> void:
	$HUD.visible = on and not demo_mode

func _start_music() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.stream = load("res://art/venus.wav")
	_bgm.volume_db = Settings.music_db()
	add_child(_bgm)
	_bgm.finished.connect(_bgm.play)
	_bgm.play()

func _capture_after(secs: float) -> void:
	await get_tree().create_timer(secs).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://_capture.png")
	get_tree().quit()

func _on_leveled_up(lv: int) -> void:
	if demo_mode or evolve != null:
		return
	var i := lv - 1
	if i >= ARCADE_STEPS.size():
		return
	($Player as Player).apply_upgrade(ARCADE_STEPS[i][0])
	_hud.flash(ARCADE_STEPS[i][1])

func _on_game_over() -> void:
	if _bgm:
		var t := create_tween()
		t.tween_property(_bgm, "volume_db", -40.0, 1.2)
		t.tween_callback(_bgm.stop)
	if evolve != null:
		Settings.buzz(120)
		evolve.finish()
		return
	dim(0.55)
	_hud.show_result(GameSession.current_score, GameSession.high_score)
	Settings.buzz(120)
	get_tree().create_timer(3.0).timeout.connect(func(): get_tree().reload_current_scene())

static var _bursts: Array[int] = []
static var _popups: Array[int] = []
static var _bits: Array[int] = []

## Notes one more of something and says how much room is left for it: 1 when
## things are quiet, 0 once `most` have come in the last quarter of a second.
static func _room(recent: Array[int], most: int) -> float:
	var now := Time.get_ticks_msec()
	while not recent.is_empty() and now - recent[0] > 250:
		recent.pop_front()
	if recent.size() >= most:
		return 0.0
	recent.append(now)
	return 1.0 - float(recent.size() - 1) / most

## Floating "+N" score popup that rushes toward the camera — mirrors
## PopupScoreMovement.cs (which moved the text toward Camera.main). It punches
## in small, scales up dramatically while rising, then recedes and fades.
static func spawn_score_popup(pos: Vector2, points: int, color: Color = Color(1.6, 1.8, 1.0)) -> void:
	if instance == null or instance.evolve != null and _room(_popups, 5) <= 0.0:
		return
	var lbl := Label.new()
	lbl.text = "+%d" % points
	Look.style(lbl, 34, color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.z_index = 60
	lbl.pivot_offset = Vector2(60, 24)
	instance.add_child(lbl)
	lbl.global_position = pos + Vector2(-60, -24)
	lbl.scale = Vector2(0.15, 0.15)
	var t := lbl.create_tween()
	t.set_parallel(true)
	# rush toward camera: overshoot big fast, then settle — reads as "coming at you"
	t.tween_property(lbl, "scale", Vector2(2.0, 2.0), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(lbl, "global_position:y", lbl.global_position.y - 90.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.chain().set_parallel(true)
	t.tween_property(lbl, "scale", Vector2(1.4, 1.4), 0.28)
	t.tween_property(lbl, "global_position:y", lbl.global_position.y - 170.0, 0.28)
	t.tween_property(lbl, "modulate:a", 0.0, 0.2).set_delay(0.08)
	t.chain().tween_callback(lbl.queue_free)

## Per-enemy death VFX — faithful to the Unity enemyDeath prefab: a burst of
## small plain glowing dots that fly out fast and fade (NOT the star sprite;
## that Explosion-stars art was a separate effect). Tinted to the enemy; `big` for the tougher types.
static func spawn_death_vfx(pos: Vector2, color: Color = Color(0.5, 0.9, 1.0), big: bool = false) -> void:
	if instance == null:
		return
	# In Evolve dozens can go out together. Each burst gets smaller and dimmer the
	# more there are, so the enemies behind them stay in sight.
	var room := 1.0
	if instance.evolve != null:
		room = _room(_bursts, 10)
		if room <= 0.0:
			return
		color = Color(color.r, color.g, color.b) * lerpf(0.55, 0.9, room)
	var p := CPUParticles2D.new()
	instance.add_child(p)
	p.global_position = pos
	p.texture = Look.dot()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(4, roundi((26 if big else 18) * room * (0.7 if instance.evolve != null else 1.0)))
	p.lifetime = 0.6 if big else 0.45
	p.initial_velocity_min = 300.0
	p.initial_velocity_max = 1700.0 if big else 1300.0
	p.spread = 180.0
	p.damping_min = 1400.0
	p.damping_max = 2600.0
	p.scale_amount_min = 0.22 if big else 0.16
	p.scale_amount_max = 0.60 if big else 0.41
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 1.0))
	sc.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = sc
	p.color = color
	var g := Gradient.new()
	g.set_color(0, Color(color.r, color.g, color.b, 1.0))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	p.get_tree().create_timer(1.0).timeout.connect(p.queue_free)

## Emit N collectible multiplier bits from a dead enemy (Enemy.cs EmitMultipliers()).
static func spawn_mult_bits(pos: Vector2, count_min: int = 1, count_max: int = 5) -> void:
	if instance == null or instance.evolve != null and count_max < 4 and _room(_bits, 4) <= 0.0:
		return
	var count := randi_range(count_min, count_max)
	for i in count:
		var bit := MultBit.new()
		instance.add_child(bit)
		bit.global_position = pos + Vector2(randf_range(-24, 24), randf_range(-24, 24))
		bit.launch(Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(160, 340))

static func spawn_explosion(pos: Vector2) -> void:
	if instance == null:
		return
	var grid := instance.get_tree().get_first_node_in_group("spring_grid")
	if grid != null and grid.has_method("disturb"):
		grid.disturb(pos, 1600.0, 420.0)
	var p := CPUParticles2D.new()
	p.global_position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 24
	p.lifetime = 0.5
	p.initial_velocity_min = 220.0
	p.initial_velocity_max = 520.0
	p.spread = 180.0
	p.direction = Vector2.UP
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.color = Color(0.5, 0.9, 1.0)
	instance.add_child(p)
	p.get_tree().create_timer(0.8).timeout.connect(p.queue_free)


## Expanding, fading neon ring drawn on death — the classic Geometry Wars pop.
class _Shockwave extends Node2D:
	var color: Color = Color(0.5, 0.9, 1.0)
	var _r: float = 8.0
	var _life: float = 0.0
	const DURATION := 0.4

	func _process(delta: float) -> void:
		_life += delta
		_r += 900.0 * delta
		if _life >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var a := 1.0 - (_life / DURATION)
		var c := Color(color.r, color.g, color.b, a)
		draw_arc(Vector2.ZERO, _r, 0.0, TAU, 48, c, 4.0 * a + 1.0, true)
