extends Node2D
class_name EchoTwin
## ECHO TWIN - a level-up mutation. A glowing SPINE appears down the middle of
## the arena (world x = 0) and a mirror image of the ship flies on the far side
## of it, firing on its own and absorbing a hit now and then.
##
## It is chosen from the upgrade cards like any other mutation and behaves the
## same on every phone, folded or open.

var _level := 0
var _echo: Echo
var _spine: Spine

func _ready() -> void:
	z_index = 5
	_spine = Spine.new()
	_spine.z_index = -6
	add_child(_spine)
	_echo = Echo.new()
	add_child(_echo)

## First pick brings the twin in; later picks make it recover faster.
func upgrade() -> void:
	_level += 1
	if _level == 1:
		_spine.appear()
		_echo.appear()
	else:
		_echo.respawn_time = maxf(2.0, _echo.respawn_time * 0.7)

## Set how strong the twin is outright: how hard its shots hit, compared with the
## ship's, and how long it takes to come back.
func set_strength(share: float, respawn_time: float) -> void:
	if _level == 0:
		upgrade()
	_echo.share = share
	_echo.respawn_time = respawn_time

func is_up() -> bool:
	return _level > 0 and _echo._alive and _echo._vis > 0.95

func at() -> Vector2:
	return _echo.global_position

func _physics_process(_delta: float) -> void:
	var p := Player.instance
	if _level == 0 or p == null or not is_instance_valid(p):
		return
	_echo.follow(p)

static func is_boss(n: Node) -> bool:
	return n.is_in_group("bosses") or n.has_meta("ready_made") or "max_health" in n and float(n.get("max_health")) >= 1000.0

## The mirror line, drawn in world space down the arena centre.
class Spine extends Node2D:
	var _amount := 0.0
	var _t := 0.0

	func appear() -> void:
		create_tween().tween_property(self, "_amount", 1.0, 0.45)

	func _process(delta: float) -> void:
		_t += delta
		if _amount > 0.001:
			queue_redraw()

	func _draw() -> void:
		if _amount <= 0.001:
			return
		var a := _amount * (0.55 + 0.25 * sin(_t * 3.0))
		var end := Arena.half.y + 10.0
		draw_line(Vector2(0, -end), Vector2(0, end), Color(1.4, 0.3, 1.9, a * 0.14), 30.0)
		draw_line(Vector2(0, -end), Vector2(0, end), Color(1.5, 0.62, 1.8, a), 3.0, true)
		# sparks travelling along the seam
		for i in 6:
			var y := fposmod(_t * 520.0 + i * end / 3.0, end * 2.0) - end
			draw_circle(Vector2(0, y), 9.0, Color(2.6, 1.2, 2.8, _amount * 0.9), true, -1.0, true)

## Mirror-image ship across the spine. Fires its own volleys, absorbs one hit
## (taking the enemy with it), then re-forms after a cooldown.
class Echo extends Node2D:
	const HIT_RADIUS := 46.0
	var respawn_time := 6.0
	var share := 0.8
	var _alive := true
	var _respawn := 0.0
	var _cool := 0.0
	var _vis := 0.0
	var _phase := 0.0
	var _art: Texture2D = load("res://art/neon/player.png")

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func appear() -> void:
		create_tween().tween_property(self, "_vis", 1.0, 0.4)

	func follow(p: Player) -> void:
		var target := Vector2(-p.global_position.x, p.global_position.y)
		# While materialising it slides out of the ship, through the spine.
		global_position = p.global_position.lerp(target, _vis)
		var dt := get_physics_process_delta_time()
		_phase += dt
		queue_redraw()
		if _vis < 0.95 or not p.is_alive():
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
			p.fire_volley(global_position, share)

	func _shatter(enemy: Node2D) -> void:
		_alive = false
		_respawn = respawn_time
		Main.spawn_death_vfx(global_position, Color(2.2, 0.5, 2.4), true)
		Settings.buzz(40)
		if enemy.has_method("take_damage"):
			enemy.take_damage(300.0 if EchoTwin.is_boss(enemy) else 1.0e6)

	func _draw() -> void:
		if _vis <= 0.01:
			return
		var a := _vis * (1.0 if _alive else 0.18)
		# The ship's own rings, in the spine's pink.
		draw_circle(Vector2.ZERO, 46.0, Color(1.6, 0.4, 2.2, 0.14 * a), true, -1.0, true)
		draw_texture_rect(_art, Rect2(-80.0, -80.0, 160.0, 160.0), false, Color(1.7, 0.75, 1.5, a))
		draw_arc(Vector2.ZERO, 60.0, _phase * 3.0, _phase * 3.0 + PI, 32, Color(2.0, 0.7, 1.7, 0.55 * a), 3.0, true)
