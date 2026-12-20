extends Node2D
class_name DuoLayer
## DUO MODE — turns the iPhone Duo's fold into gameplay.
##
## * Unfolded: the arena grows a glowing SPINE at world x = 0 (the crease, in
##   world space) and an ECHO twin mirrors the ship across it, firing on its own.
##   The camera also pulls back so the bigger glass shows more arena.
## * UNFOLD mid-run = BLOOM: slow-mo, the echo bursts out of the spine and a
##   shockwave shoves nearby enemies away.
## * FOLD shut mid-run with a full HINGE meter = FOLD CRUSH: two walls slam in
##   from the screen edges and flatten everything on screen. The meter charges
##   from kills and time, so physically folding the phone is the bomb button.

const CHARGE_PER_SEC := 1.0 / 40.0
const CHARGE_PER_POINT := 1.0 / 900.0

var charge: float = 0.35
var _last_score: int = 0
var _echo: Echo
var _spine: Spine
var _hud: CanvasLayer
var _meter: ProgressBar
var _meter_label: Label
var _banner: Label
var _crush_fx: CrushWalls

func _ready() -> void:
	z_index = 5
	_spine = Spine.new()
	_spine.z_index = -6
	add_child(_spine)
	_echo = Echo.new()
	add_child(_echo)
	_build_hud()
	DuoDisplay.fold_changed.connect(_on_fold_changed)
	_apply_state(DuoDisplay.is_open, false)

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 3
	add_child(_hud)
	_meter = ProgressBar.new()
	_meter.show_percentage = false
	_meter.min_value = 0.0
	_meter.max_value = 1.0
	_meter.step = 0.0
	_meter.anchor_left = 0.5
	_meter.anchor_right = 0.5
	_meter.anchor_top = 1.0
	_meter.anchor_bottom = 1.0
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.9, 0.45, 2.2)
	fill.set_corner_radius_all(8)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.05, 0.22, 0.75)
	bg.set_corner_radius_all(8)
	_meter.add_theme_stylebox_override("fill", fill)
	_meter.add_theme_stylebox_override("background", bg)
	_hud.add_child(_meter)
	_meter_label = Label.new()
	_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter_label.anchor_left = 0.5
	_meter_label.anchor_right = 0.5
	_meter_label.anchor_top = 1.0
	_meter_label.anchor_bottom = 1.0
	_meter_label.add_theme_font_size_override("font_size", 28)
	_meter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_meter_label)
	set_bottom_inset(0.0)
	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -500.0
	_banner.offset_right = 500.0
	_banner.offset_top = 320.0
	_banner.offset_bottom = 540.0
	_banner.pivot_offset = Vector2(500, 110)
	_banner.add_theme_font_size_override("font_size", 96)
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_banner)
	_crush_fx = CrushWalls.new()
	_hud.add_child(_crush_fx)
	_meter.visible = false
	_meter_label.visible = false

## Lift the meter above the home indicator; Main calls this with its inset.
func set_bottom_inset(px: float) -> void:
	_meter.offset_left = -170.0
	_meter.offset_right = 170.0
	_meter.offset_top = -92.0 - px
	_meter.offset_bottom = -76.0 - px
	_meter_label.offset_left = -320.0
	_meter_label.offset_right = 320.0
	_meter_label.offset_top = -138.0 - px
	_meter_label.offset_bottom = -96.0 - px

func _process(delta: float) -> void:
	var score := GameSession.current_score
	if GameSession.is_running:
		charge = minf(1.0, charge + delta * CHARGE_PER_SEC + maxi(0, score - _last_score) * CHARGE_PER_POINT)
	_last_score = score
	if Main.demo_mode:
		return
	var show := DuoDisplay.seen_open and Settings.duo_mode and GameSession.is_running
	_meter.visible = show
	_meter_label.visible = show
	if not show:
		return
	_meter.value = charge
	if charge >= 1.0:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
		_meter_label.add_theme_color_override("font_color", Color(2.2, 0.8, 2.4, pulse))
		_meter_label.text = "FOLD SHUT TO CRUSH" if DuoDisplay.is_open else "UNFOLD, THEN FOLD TO CRUSH"
	else:
		_meter_label.add_theme_color_override("font_color", Color(0.75, 0.55, 1.0, 0.8))
		_meter_label.text = "HINGE %d%%" % int(charge * 100.0)

func _physics_process(_delta: float) -> void:
	var p := Player.instance
	if p == null or not is_instance_valid(p):
		return
	_echo.follow(p)

func _apply_state(open: bool, animate: bool) -> void:
	_spine.set_open(open, animate)
	_echo.set_open(open, animate)

func _on_fold_changed(open: bool) -> void:
	_apply_state(open, true)
	var live := GameSession.is_running and not Main.demo_mode and not get_tree().paused
	if not live:
		return
	if open:
		_bloom()
	elif charge >= 1.0:
		_crush()
	else:
		_flash_banner("FOLDED", Color(0.6, 0.7, 1.6))

func _flash_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.scale = Vector2(0.4, 0.4)
	_banner.modulate.a = 1.0
	var t := _banner.create_tween().set_parallel(true)
	t.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_banner, "modulate:a", 0.0, 0.6).set_delay(0.9)

## Slow-motion beat; its own timer ignores time_scale.
func _slowmo(scale: float, real_secs: float) -> void:
	Engine.time_scale = scale
	await get_tree().create_timer(real_secs, true, false, true).timeout
	Engine.time_scale = 1.0

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _bloom() -> void:
	_flash_banner("DUO!", Color(2.2, 0.7, 2.4))
	Settings.buzz(60)
	var p := Player.instance
	var origin := p.global_position if p else Vector2.ZERO
	var grid := get_tree().get_first_node_in_group("spring_grid")
	if grid and grid.has_method("disturb"):
		grid.disturb(origin, 3200.0, 650.0)
		grid.disturb(Vector2(0.0, origin.y), 2400.0, 520.0)
	var ring_colors := [Color(2.0, 0.5, 2.3), Color(0.5, 1.6, 2.4), Color(1.0, 1.0, 2.6)]
	for i in 3:
		var ring := Main._Shockwave.new()
		ring.color = ring_colors[i]
		Main.instance.add_child(ring)
		ring.global_position = origin
		ring._r = 8.0 + i * 60.0
	# Shove every nearby enemy outward; they resume chasing afterwards.
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node2D
		var away := n.global_position - origin
		var d := away.length()
		if d < 700.0 and d > 0.01:
			var push := away / d * (700.0 - d) * 0.6
			n.create_tween().tween_property(n, "global_position", n.global_position + push, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_slowmo(0.35, 0.55)

func _crush() -> void:
	charge = 0.0
	_flash_banner("FOLD CRUSH!", Color(2.6, 1.6, 0.5))
	Settings.buzz(200)
	_crush_fx.play()
	_slowmo(0.5, 0.35)
	await get_tree().create_timer(0.22, true, false, true).timeout
	if not is_inside_tree():
		return
	var cam := get_viewport().get_camera_2d()
	var view := get_viewport_rect().size
	var center := Vector2.ZERO
	if cam:
		view /= cam.zoom
		center = cam.get_screen_center_position()
	var rect := Rect2(center - view * 0.5, view).grow(80.0)
	var grid := get_tree().get_first_node_in_group("spring_grid")
	if grid and grid.has_method("disturb"):
		for k in range(-3, 4):
			grid.disturb(Vector2(center.x, center.y + k * 300.0), 2600.0, 420.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var n := e as Node2D
		if not rect.has_point(n.global_position) or not n.has_method("take_damage"):
			continue
		n.take_damage(650.0 if DuoLayer.is_boss(n) else 1.0e6)

static func is_boss(n: Node) -> bool:
	return "max_health" in n and float(n.get("max_health")) >= 1000.0

## The crease, drawn in world space down the arena centre while unfolded.
class Spine extends Node2D:
	var _amount := 0.0
	var _t := 0.0

	func set_open(open: bool, animate: bool) -> void:
		var target := 1.0 if open else 0.0
		if animate:
			create_tween().tween_property(self, "_amount", target, 0.45)
		else:
			_amount = target
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if _amount > 0.001:
			queue_redraw()

	func _draw() -> void:
		if _amount <= 0.001:
			return
		var a := _amount * (0.55 + 0.25 * sin(_t * 3.0))
		draw_line(Vector2(0, -1760), Vector2(0, 1760), Color(1.4, 0.3, 1.9, a * 0.14), 30.0)
		draw_line(Vector2(0, -1760), Vector2(0, 1760), Color(2.2, 0.8, 2.6, a), 3.0)
		# sparks travelling along the seam
		for i in 6:
			var y := fposmod(_t * 520.0 + i * 586.0, 3520.0) - 1760.0
			draw_circle(Vector2(0, y), 9.0, Color(2.6, 1.2, 2.8, _amount * 0.9))

## Mirror-image ship across the spine. Fires its own volleys, absorbs one hit
## (taking the enemy with it), then re-forms after a cooldown.
class Echo extends Node2D:
	const RESPAWN := 6.0
	const HIT_RADIUS := 46.0
	var _open := false
	var _alive := true
	var _respawn := 0.0
	var _cool := 0.0
	var _vis := 0.0
	var _phase := 0.0

	func set_open(open: bool, animate: bool) -> void:
		_open = open
		var target := 1.0 if open else 0.0
		if animate:
			create_tween().tween_property(self, "_vis", target, 0.4)
		else:
			_vis = target

	func follow(p: Player) -> void:
		var target := Vector2(-p.global_position.x, p.global_position.y)
		# While materialising it slides out of the ship, through the spine.
		global_position = p.global_position.lerp(target, _vis)
		var dt := get_physics_process_delta_time()
		_phase += dt
		queue_redraw()
		if not _open or _vis < 0.95 or not p.is_alive():
			return
		if not _alive:
			_respawn -= dt
			if _respawn <= 0.0:
				_alive = true
				Main.spawn_death_vfx(global_position, Color(2.0, 0.6, 2.4), true)
			return
		for e in get_tree().get_nodes_in_group("enemies"):
			var n := e as Node2D
			if n.global_position.distance_to(global_position) < HIT_RADIUS:
				_shatter(n)
				return
		_cool -= dt
		if _cool <= 0.0:
			_cool = p.fire_period_current()
			p.fire_volley(global_position, 0.8)

	func _shatter(enemy: Node2D) -> void:
		_alive = false
		_respawn = RESPAWN
		Main.spawn_death_vfx(global_position, Color(2.2, 0.5, 2.4), true)
		Settings.buzz(40)
		if enemy.has_method("take_damage"):
			enemy.take_damage(300.0 if DuoLayer.is_boss(enemy) else 1.0e6)

	func _draw() -> void:
		if _vis <= 0.01:
			return
		var a := _vis * (1.0 if _alive else 0.18)
		draw_circle(Vector2.ZERO, 34.0, Color(1.6, 0.4, 2.2, 0.18 * a))
		var pts := PackedVector2Array([Vector2(0, -30), Vector2(22, 22), Vector2(0, 10), Vector2(-22, 22), Vector2(0, -30)])
		draw_polyline(pts, Color(2.3, 0.8, 2.6, a), 4.0, true)
		draw_arc(Vector2.ZERO, 42.0, _phase * 3.0, _phase * 3.0 + PI, 20, Color(0.6, 1.5, 2.4, 0.6 * a), 2.0, true)

## Screen-space wall slam for FOLD CRUSH: two light curtains close on the centre.
class CrushWalls extends Control:
	const DUR := 0.42
	var _t := -1.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func play() -> void:
		_t = 0.0

	func _process(delta: float) -> void:
		if _t < 0.0:
			return
		_t += delta / maxf(Engine.time_scale, 0.05)
		if _t > DUR + 0.3:
			_t = -1.0
		queue_redraw()

	func _draw() -> void:
		if _t < 0.0:
			return
		var w := size.x
		var h := size.y
		var k := clampf(_t / DUR, 0.0, 1.0)
		k = k * k * k   # accelerate into the slam
		var x := w * 0.5 * k
		var fade := 1.0 - clampf((_t - DUR) / 0.3, 0.0, 1.0)
		draw_rect(Rect2(0, 0, x, h), Color(0.5, 0.1, 0.8, 0.35 * fade))
		draw_rect(Rect2(w - x, 0, x, h), Color(0.5, 0.1, 0.8, 0.35 * fade))
		draw_line(Vector2(x, 0), Vector2(x, h), Color(2.6, 1.2, 2.8, fade), 10.0)
		draw_line(Vector2(w - x, 0), Vector2(w - x, h), Color(2.6, 1.2, 2.8, fade), 10.0)
		if _t >= DUR:
			draw_rect(Rect2(0, 0, w, h), Color(2.0, 1.4, 2.4, 0.5 * fade))
