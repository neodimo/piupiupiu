class_name Demo
extends Control
## A small looping scene that shows what a card does, so nothing has to be read.
## Each one is a toy version of the game, drawn with its own ship and enemies: the
## thing the card is about happens alone, large and slowed down. A level-up plays
## the level the ship has and then the next one, on the same enemies.
##
## Every scene is worked out from the time alone (`_u`), with nothing to remember,
## so one can start anywhere and costs next to nothing. The counts and shares are
## the real ones from Arsenal.gd; the distances are made to fit.

const TALL := 200.0              # the scene is this high in its own units, and as wide as it comes
const BEFORE := 1.9
const AFTER := 3.0
const MEET := 1.0                # two abilities coming together, before a fusion's scene
const _SHIP := preload("res://art/neon/player.png")
const _FOE := preload("res://art/neon/enemy.png")
const FLAME := Color("ff9a3c")
const ICE := Color("a9ecff")
const GOLD := Color("ffd15c")

var id := "fan"
## The level the ship has, or 0 when it is new, and the one the card brings.
var level := 0
var next := 1
## True where the scene should not go back to the level before, as in the Hangar.
var steady := false

var _clock := 0.0
var _u := 0.0                    # seconds into the part that is playing
var _lv := 1                     # the level being shown
var _w := 400.0
var _tone := Color.WHITE

static func of(what: String, had := 0, brings := 1) -> Demo:
	var d := Demo.new()
	d.id = what
	d.level = had
	d.next = brings
	return d

const ROUND := 44.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var window := ShaderMaterial.new()
	window.shader = preload("res://art/window.gdshader")
	material = window
	_tone = _color()
	# Cards side by side should not all beat at once.
	_clock = randf() * 0.3

func _process(delta: float) -> void:
	_clock += delta
	var to_px := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var px := to_px * Rect2(Vector2.ZERO, size)
	(material as ShaderMaterial).set_shader_parameter("box", Vector4(px.position.x, px.position.y, px.size.x, px.size.y))
	(material as ShaderMaterial).set_shader_parameter("radius", minf(ROUND, size.y * 0.3) * to_px.get_scale().x)
	queue_redraw()

## The level on show right now, for the dots beside the scene.
func shown() -> int:
	if level <= 0 or steady:
		return next
	return level if fmod(_clock, BEFORE + AFTER) < BEFORE else next

func _color() -> Color:
	if Kit.ABILITIES.has(id) or Kit.FUSIONS.has(id) or Kit.CORES.has(id):
		return Kit.info(id).color
	return Color("9dffc6") if id == "repair" else GOLD if id == "sparks" else Look.VIOLET

func _draw() -> void:
	if size.y < 10.0:
		return
	_w = size.x / size.y * TALL
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * size.y / TALL)
	_floor()
	_lv = shown()
	if Kit.FUSIONS.has(id):
		_u = fmod(_clock, MEET + AFTER)
		if _u < MEET:
			_meet(Kit.FUSIONS[id].of[0], Kit.FUSIONS[id].of[1])
			return
		_u -= MEET
	elif level > 0 and not steady:
		_u = fmod(_clock, BEFORE + AFTER)
		if _u >= BEFORE:
			_u -= BEFORE
			_sweep()
	else:
		_u = fmod(_clock, AFTER)
	call("_do_" + id)

# --- what scenes are made of ------------------------------------------------------------

## A dark piece of the net, so the toy reads on any glass.
func _floor() -> void:
	draw_rect(Rect2(0, 0, _w, TALL), Color(0.015, 0.005, 0.06, 0.40))
	var x := fmod(_w * 0.5, 40.0)
	while x < _w:
		draw_line(Vector2(x, 0), Vector2(x, TALL), Color(0.45, 0.45, 1.0, 0.13), 1.5)
		x += 40.0
	for k in 5:
		draw_line(Vector2(0, 20 + 40 * k), Vector2(_w, 20 + 40 * k), Color(0.45, 0.45, 1.0, 0.13), 1.5)

## The moment the next level takes over: a bar of light runs across.
func _sweep() -> void:
	var t := _u / 0.35
	if t < 1.0:
		var x := lerpf(-60.0, _w + 60.0, t)
		for k in 4:
			draw_rect(Rect2(x - 12.0 * (k + 1), 0, 24.0 * (k + 1), TALL), Color(_tone.lightened(0.5), 0.16))

func _ship(p: Vector2, tint := Color.WHITE) -> void:
	draw_circle(p, 27.0, Color(0.35, 0.8, 1.0, 0.16), true, -1.0, true)
	draw_texture_rect(_SHIP, Rect2(p - Vector2(29, 29), Vector2(58, 58)), false, tint)

func _foe(p: Vector2, a := 1.0, cold := 0.0, big := 1.0) -> void:
	var r := 23.0 * big
	draw_texture_rect(_FOE, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a).lerp(Color(0.55, 0.85, 1.0, a), cold))
	if cold > 0.5:
		draw_arc(p, r * 0.95, 0.4, 0.4 + TAU, 7, Color(ICE, a), 2.5, true)

func _pop(p: Vector2, age: float, tint := Color("7dffa8"), big := 1.0) -> void:
	if age < 0.0 or age > 0.4:
		return
	var t := age / 0.4
	for k in 8:
		var way := Vector2.from_angle(TAU * k / 8.0 + 0.3)
		draw_line(p + way * (8.0 + 24.0 * t) * big, p + way * (14.0 + 34.0 * t) * big, Color(tint.lightened(0.4), 1.0 - t), 4.0, true)

## An enemy that stands at `p` until it is hit, and bursts then.
func _mark(p: Vector2, hit: float, cold := 0.0) -> void:
	if _u < hit:
		_foe(p, smoothstep(0.0, 0.2, _u), cold)
	else:
		_pop(p, _u - hit, ICE if cold > 0.5 else Color("7dffa8"))

func _shot(p: Vector2, way: Vector2, tint := Color("bfeaff"), big := 1.0, long := 1.0) -> void:
	var half := way * 11.0 * big * long
	draw_line(p - half * 1.2, p + half * 1.2, Color(0, 0, 0.04, 0.6), 13.0 * big, true)
	draw_line(p - half, p + half, tint, 8.0 * big, true)
	draw_line(p - half * 0.8, p + half * 0.8, Color.WHITE, 3.5 * big, true)

## A shot on its way from `a` to `b` between two moments.
func _fly(a: Vector2, b: Vector2, from: float, to: float, tint := Color("bfeaff"), big := 1.0, long := 1.0) -> void:
	if _u >= from and _u < to:
		_shot(a.lerp(b, (_u - from) / (to - from)), (b - a).normalized(), tint, big, long)

func _ring(p: Vector2, r: float, a: float, tint: Color, thick := 5.0) -> void:
	if a > 0.0 and r > 1.0:
		draw_arc(p, r, 0.0, TAU, 48, Color(tint, a * 0.25), thick * 3.2, true)
		draw_arc(p, r, 0.0, TAU, 48, Color(tint.lightened(0.35), a), thick, true)

func _bolt(a: Vector2, b: Vector2, tint: Color, a_ := 1.0) -> void:
	var pts := PackedVector2Array([a])
	var side := (b - a).orthogonal() * 0.16
	for k in 3:
		pts.append(a.lerp(b, (k + 1) / 4.0) + side * randf_range(-1.0, 1.0))
	pts.append(b)
	draw_polyline(pts, Color(tint, a_ * 0.4), 10.0, true)
	draw_polyline(pts, Color(tint.lightened(0.6), a_), 4.0, true)

func _blade(centre: Vector2, ring: float, turn: float, big := 1.0) -> void:
	var pts := PackedVector2Array()
	for side in 2:
		for q in 9:
			var t := q / 8.0 if side == 0 else 1.0 - q / 8.0
			var way := Vector2.from_angle(turn + (t - 0.4) * 46.0 * big / ring)
			pts.append(centre + way * (ring + (13.0 if side == 0 else -7.0) * big * sin(t * PI)))
	draw_colored_polygon(pts, Color("ff62c8"))
	pts.append(pts[0])
	draw_polyline(pts, Color("ffd9f3"), 2.5, true)

func _drone(p: Vector2) -> void:
	draw_circle(p, 14.0, Color(0.45, 0.2, 0.8, 0.75), true, -1.0, true)
	draw_circle(p, 7.0, Color("dcc4ff"), true, -1.0, true)
	draw_arc(p, 13.0, _clock * 5.0, _clock * 5.0 + 4.4, 16, Color("b58cff"), 3.0, true)

func _dart(p: Vector2, way: Vector2) -> void:
	draw_line(p - way * 15.0, p + way * 8.0, Color(0, 0, 0.04, 0.6), 11.0, true)
	draw_line(p - way * 14.0, p + way * 7.0, Color("ff8fd6"), 6.5, true)
	draw_line(p - way * 4.0, p + way * 7.0, Color.WHITE, 4.0, true)

## A dart that leaves `a` backwards and comes round to `b`.
func _chase(a: Vector2, off: Vector2, b: Vector2, from: float, to: float) -> void:
	if _u < from or _u >= to:
		return
	var t := pow((_u - from) / (to - from), 1.25)
	var at := func(s: float) -> Vector2: return a.lerp(a + off, s).lerp((a + off).lerp(b, s), s)
	var p: Vector2 = at.call(t)
	_dart(p, ((at.call(minf(t + 0.03, 1.02)) as Vector2) - p).normalized())

static var _art := {}

func _picture(what: String, p: Vector2, s: float, tint: Color) -> void:
	if not _art.has(what):   # kept, because drawing alone does not hold on to it
		_art[what] = load("res://art/neon/icon_%s.png" % what)
	draw_texture_rect(_art[what], Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, tint)

func _swirl(p: Vector2, r: float, a: float, tint: Color) -> void:
	draw_circle(p, r, Color(0.2, 0.12, 0.6, 0.30 * a), true, -1.0, true)
	for k in 3:
		var pts := PackedVector2Array()
		for q in 15:
			var t := q / 14.0
			pts.append(p + Vector2.from_angle(_clock * -7.0 + TAU * k / 3.0 + t * 3.4) * lerpf(12.0, r, t))
		draw_polyline(pts, Color(tint, a), 4.5, true)
	draw_circle(p, 12.0, Color(0.01, 0, 0.05, a), true, -1.0, true)

## The hits a ship can still take, as the pieces of the ring round it.
func _hull(p: Vector2, have: int, most: int, flash := -1) -> void:
	var part := TAU / most
	for k in most:
		var from := -PI * 0.5 + part * k + 0.14
		var tone := Color("9dffc6") if k < have else Color(1, 1, 1, 0.16)
		if k == flash:
			tone = Color.WHITE
		draw_arc(p, 42.0, from, from + part - 0.28, 16, tone, 9.0 if k == flash else 6.5, true)

func _flames(p: Vector2, way: Vector2, big := 1.0) -> void:
	for k in 5:
		draw_circle(p - way * 17.0 * k * big, 36.0 * (1.0 - k * 0.15) * big, Color(1.0, 0.62 - 0.1 * k, 0.15, 0.34), true, -1.0, true)

func _meet(a: String, b: String) -> void:
	var c := Vector2(_w * 0.5, 100.0)
	var t := ease(clampf(_u / 0.7, 0.0, 1.0), 2.6)
	var gap := lerpf(_w * 0.32, 0.0, t)
	var fade := 1.0 - smoothstep(0.72, 0.9, _u)
	_picture(Kit.info(a).icon, c - Vector2(gap, 0), 104.0, Color(Kit.info(a).color.lightened(0.3), fade))
	_picture(Kit.info(b).icon, c + Vector2(gap, 0), 104.0, Color(Kit.info(b).color.lightened(0.3), fade))
	var s := (_u - 0.68) / 0.32
	if s > 0.0:
		draw_circle(c, 70.0 * s, Color(1, 1, 1, 0.7 * (1.0 - s)), true, -1.0, true)
		_ring(c, 30.0 + _w * 0.5 * s, 1.0 - s, _tone, 7.0)

# --- the abilities ----------------------------------------------------------------------

## Six in a column; each volley takes out as many as it has shots.
func _column(n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in n:
		out.append(Vector2(_w - 44.0 - 16.0 * absf(k - (n - 1) * 0.5) / n, 100.0 + (k - (n - 1) * 0.5) * 33.0))
	return out

func _do_fan() -> void:
	var at := Vector2(56, 100)
	var foes := _column(6)
	var c := _lv + 1
	var first := (6 - c) / 2
	var period := AFTER / 2.0 if _u > 0.0 else 1.0
	_u = fmod(_u, period)
	for k in 6:
		var mine := k >= first and k < first + c
		_mark(foes[k], 1.0 if mine else 99.0)
		if mine:
			_fly(at, foes[k], 0.45, 1.0)
	_ship(at)

func _do_lance() -> void:
	var at := Vector2(50, 100)
	var n := 6
	_u = fmod(_u, 1.5)
	var end := at.x + (_u - 0.35) * _w * 1.5
	var last := 0.0
	for k in n:
		var p := Vector2(lerpf(_w * 0.36, _w - 28.0, k / 5.0), 100.0)
		var hit := 0.35 + (p.x - at.x) / (_w * 1.5)
		_mark(p, hit if k <= _lv else 99.0)
		if k <= _lv:
			last = p.x
	if _u > 0.35 and end < last:
		_shot(Vector2(end, 100), Vector2.RIGHT, Color("63f5e6"), 1.15, 2.6)
	_ship(at)

func _do_seekers() -> void:
	var at := Vector2(_w * 0.3, 100)
	var count: int = [0, 2, 3, 4, 6, 8][_lv]
	_u = fmod(_u, 1.5)
	for k in 8:
		var p := Vector2(_w * [0.62, 0.9, 0.76, 0.55, 0.95, 0.72, 0.84, 0.48][k], [34, 60, 166, 172, 140, 96, 24, 26][k])
		var to := 0.95 + 0.04 * k
		_mark(p, to if k < count else 99.0)
		if k < count:
			_chase(at, Vector2(-_w * 0.24, (k - (count - 1) * 0.5) * 150.0 / count), p, 0.25, to)
	_ship(at)

func _orbit(at: Vector2, k: int, n: int, r: float) -> Vector2:
	return at + Vector2.from_angle(-_clock * 1.6 + TAU * k / n) * r

func _do_drones() -> void:
	var at := Vector2(_w * 0.26, 100)
	var foes := _column(5)
	_u = fmod(_u, 1.5)
	for k in 5:
		var mine := k < _lv
		var spot: int = [2, 1, 3, 0, 4][k]
		_mark(foes[spot], 0.95 if mine else 99.0)
		if mine:
			_fly(_orbit(at, k, _lv, 56.0), foes[spot], 0.45, 0.95, Color("b58cff"))
	_ship(at)
	for k in _lv:
		_drone(_orbit(at, k, _lv, 56.0))

## Enemies walk in from both sides and are cut at the ring.
func _walkers(centre: Vector2, stop: float, every := 0.5, speed := 170.0) -> void:
	for side: float in [-1.0, 1.0]:
		for k in 9:
			var birth := (k - 3) * every + (0.0 if side < 0 else every * 0.5)
			var age := _u - birth
			var from := _w * 0.5 + 30.0
			var hit := (from - stop) / speed
			var y: float = 100.0 + [0, -26, 22, -12, 30, 8, -30, 14, -6][k]
			var p := Vector2(centre.x + side * maxf(from - age * speed, stop), lerpf(y, 100.0, clampf(age / hit, 0.0, 1.0) * 0.5))
			if age < 0.0:
				continue
			if age < hit:
				_foe(p)
			else:
				_pop(p, age - hit)

func _do_halo() -> void:
	var at := Vector2(_w * 0.5, 100)
	_walkers(at, 74.0)
	_ship(at)
	for k in _lv + 1:
		_blade(at, 62.0, _clock * 4.6 + TAU * k / (_lv + 1), 1.25)

func _do_comet() -> void:
	var n := 6
	var lit := 1.0
	var u := _u
	var start := Vector2(46, 100)
	var x := start.x + (24.0 * u if u < lit else 24.0 * lit + (u - lit) * _w * 0.75)
	var out := 0.0
	for k in n:
		var p := Vector2(lerpf(_w * 0.36, _w - 26.0, k / 5.0), 100.0)
		var hit := lit + (p.x - 24.0 - start.x - 24.0 * lit) / (_w * 0.75)
		_mark(p, hit if k <= _lv else 99.0)
		if k <= _lv:
			out = p.x + 4.0
	var p := Vector2(minf(x, out), 100)
	if u < lit:
		# Speed lines, and the ring that fills until it catches.
		for k in 4:
			var s := fmod(u * 2.4 + k * 0.25, 1.0)
			draw_line(p + Vector2(-30.0 - 40.0 * s, (k - 1.5) * 16.0), p + Vector2(-46.0 - 40.0 * s, (k - 1.5) * 16.0), Color(1, 1, 1, 0.7 * (1.0 - s)), 3.0, true)
		draw_arc(p, 37.0, -PI * 0.5, -PI * 0.5 + TAU * u / lit, 32, FLAME, 6.0, true)
	elif x < out:
		_flames(p, Vector2.RIGHT)
	else:
		_ring(p, 30.0 + 220.0 * (x - out) / _w, 1.0 - (x - out) / (_w * 0.3), FLAME, 6.0)
	_ship(p)

## The ship flies a wave and what it leaves behind burns whatever walks into it.
func _trail(hot: Color, wide: float, stays: float, burnt: int, cold := false) -> void:
	var way := func(s: float) -> Vector2: return Vector2(-30.0 + (_w * 0.62) * s, 100.0 + 34.0 * sin(s * 4.2))
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for q in 29:
		var s := maxf(0.0, _u - stays * (1.0 - q / 28.0))
		pts.append(way.call(s))
		cols.append(Color(hot, 0.75 * q / 28.0))
	if pts[0].distance_to(pts[-1]) > 4.0:
		draw_polyline_colors(pts, cols, wide)
		draw_polyline_colors(pts, cols, wide * 0.4)
	for k in 6:
		var s := 0.42 + 0.21 * k
		var spot: Vector2 = way.call(s)
		var from_top := k % 2 == 0
		var hit := s + stays * 0.62
		var start := Vector2(spot.x, -26.0 if from_top else TALL + 26.0)
		var p := start.lerp(spot, clampf(_u / hit, 0.0, 1.0))
		if k >= burnt:
			p = start.lerp(spot, clampf(_u / (hit + 1.0), 0.0, 1.0))
			_foe(p)
		elif cold:
			if _u < hit + 0.45:
				_foe(p, 1.0, 1.0 if _u >= hit else 0.0)
			else:
				_pop(p, _u - hit - 0.45, ICE, 1.5)
				_ring(p, 20.0 + 130.0 * (_u - hit - 0.45), 1.0 - 3.0 * (_u - hit - 0.45), ICE, 4.0)
		elif _u < hit:
			_foe(p)
		else:
			_pop(p, _u - hit, FLAME)
	_ship(way.call(_u))

func _do_wake() -> void:
	_trail(FLAME, 26.0 + 5.0 * _lv, 0.55 + 0.17 * _lv, 1 + _lv)

func _do_frost() -> void:
	var at := Vector2(_w * 0.5, 100)
	var r := 58.0 + 8.0 * _lv
	draw_circle(at, r, Color(ICE, 0.16), true, -1.0, true)
	for k in 6:
		var a := _clock * 0.5 + TAU * k / 6.0
		draw_arc(at, r, a, a + 0.75, 12, ICE, 4.0, true)
	var speed := 150.0
	var slow := speed * (1.0 - (0.28 + 0.08 * _lv))
	for side: float in [-1.0, 1.0]:
		for k in 9:
			var age := _clock - floorf(_clock / 0.62) * 0.62 + k * 0.62 + (0.0 if side < 0 else 0.31)
			var from := _w * 0.5 + 26.0
			var edge := (from - r) / speed
			var d := from - age * speed if age < edge else r - (age - edge) * slow
			if d > 26.0:
				_foe(at + Vector2(side * d, 0), 1.0, 1.0 if d < r else 0.0)
	_ship(at)

func _do_well() -> void:
	var spots: Array[Vector2] = [Vector2(_w * 0.62, 100)]
	if _lv >= 5:
		spots = [Vector2(_w * 0.45, 104), Vector2(_w * 0.82, 96)]
	var r := 74.0 + 5.0 * _lv
	var u := fmod(_u, 3.0)
	var on := smoothstep(0.3, 0.6, u) * (1.0 - smoothstep(2.3, 2.6, u))
	for w in spots.size():
		if on > 0.0:
			_swirl(spots[w], r * (0.7 if spots.size() > 1 else 1.0) * on, on, _tone.lightened(0.2))
	for k in 4 + _lv:
		var c := spots[k % spots.size()]
		var a := TAU * k / (4 + _lv) + 0.4
		var far := Vector2(cos(a) * r * 1.25, sin(a) * minf(r, 78.0))
		var t := clampf((u - 0.6 - 0.05 * k) / 1.1, 0.0, 1.0)
		var p := c + far.rotated(t * 1.6) * (1.0 - t * 0.82)
		if t < 1.0:
			_foe(p, smoothstep(0.0, 0.2, u))
		else:
			_pop(p, u - 1.7 - 0.05 * k)
	_ship(Vector2(48, 100))

func _do_nova() -> void:
	var at := Vector2(_w * 0.5, 100)
	var period: float = [0.0, 1.5, 1.5, 1.25, 1.25, 1.0][_lv]
	var reach := minf(100.0 + 16.0 * _lv, _w * 0.46)
	var u := fmod(_u, period)
	var r := reach * ease(clampf(u / 0.55, 0.0, 1.0), 0.45)
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		var near := 62.0 + 14.0 * (k % 3)
		var back := near + 70.0
		var d := lerpf(back, near, clampf(u / period, 0.0, 1.0))
		if u < 0.55 and r > near:
			d = lerpf(near, back, clampf((r - near) / 40.0, 0.0, 1.0))
		elif u < 0.55:
			d = near
		var p := at + Vector2(cos(a) * d * 1.45, sin(a) * d * 0.72)
		if k % 2 == 0 and _lv >= 2 and u < 0.55 and r > near:
			_pop(p, (r - near) / 160.0)
		else:
			_foe(p)
	_ring(at, r, 1.0 - clampf(u / 0.6, 0.0, 1.0), _tone, 8.0)
	_ship(at)

func _do_twin() -> void:
	var sway := sin(_clock * 2.2) * 46.0
	var a := Vector2(_w * 0.16, 100.0 + sway)
	var b := Vector2(_w * 0.84, 100.0 - sway)
	draw_line(Vector2(_w * 0.5, 0), Vector2(_w * 0.5, TALL), Color(1, 1, 1, 0.12), 2.0)
	var big := 0.8 + 0.16 * _lv
	_u = fmod(_u, 1.0)
	for k in 3:
		_mark(Vector2(_w * 0.42, 45.0 + 55.0 * k), 0.7 if k == 1 else 99.0)
		_mark(Vector2(_w * 0.58, 45.0 + 55.0 * k), 0.7 if k == 1 or _lv >= 4 else 99.0)
	_fly(a, Vector2(_w * 0.42, 100), 0.2, 0.7)
	_fly(b, Vector2(_w * 0.58, 100), 0.2, 0.7, _tone, big)
	_ship(a)
	_ship(b, Color(1.0, 0.55, 0.85, 0.95))

func _do_arc() -> void:
	var at := Vector2(50, 100)
	var spots: Array[Vector2] = []
	for k in 6:
		spots.append(Vector2(lerpf(_w * 0.4, _w - 34.0, k / 5.0), [100, 54, 142, 62, 146, 88][k]))
	_u = fmod(_u, 1.5)
	_fly(at, spots[0], 0.3, 0.6)
	for k in 6:
		_mark(spots[k], 0.68 + 0.05 * k if k <= _lv else 99.0)
	if _u > 0.6 and _u < 1.0:
		for k in _lv:
			if _u > 0.6 + 0.05 * k:
				_bolt(spots[k], spots[k + 1], _tone, 1.0 - (_u - 0.6) / 0.4)
	_ship(at)

# --- fusions ------------------------------------------------------------------------------

func _do_prism() -> void:
	var at := Vector2(50, 100)
	var front := Vector2(_w * 0.48, 100)
	_u = fmod(_u, 1.5)
	_fly(at, front, 0.25, 0.6, Color("8ff0ff"), 1.15, 1.8)
	_mark(front, 0.6)
	for k in 3:
		var p := Vector2(_w - 46.0, 34.0 + 66.0 * k)
		_fly(front, p, 0.6, 1.0, Color.from_hsv([0.92, 0.14, 0.45][k], 0.55, 1.0))
		_mark(p, 1.0)
	_ship(at)

func _do_threader() -> void:
	var at := Vector2(_w * 0.2, 100)
	var way: Array[Vector2] = [at + Vector2(-30, -60), Vector2(_w * 0.36, 40), Vector2(_w * 0.5, 146), Vector2(_w * 0.64, 48), Vector2(_w * 0.78, 150), Vector2(_w * 0.92, 60)]
	var from := at
	var clock := 0.2
	for k in way.size():
		var to := clock + 0.27
		if k > 0:
			_mark(way[k], to)
		if _u >= clock and _u < to:
			_dart(from.lerp(way[k], (_u - clock) / 0.27), (way[k] - from).normalized())
		if k > 0 and _u >= to and _u < to + 0.7:
			draw_line(from, way[k], Color(_tone, 0.5 * (1.0 - (_u - to) / 0.7)), 4.0, true)
		from = way[k]
		clock = to
	_ship(at)

func _do_hive() -> void:
	var at := Vector2(_w * 0.28, 100)
	for k in 12:
		var from := 0.1 + 0.17 * k
		var p := Vector2(_w * (0.58 + 0.36 * fmod(k * 0.38, 1.0)), 26.0 + 148.0 * fmod(k * 0.62, 1.0))
		_mark(p, from + 0.6)
		var d := _orbit(at, k % 3, 3, 56.0)
		_chase(d, (d - at) * 1.2, p, from, from + 0.6)
	_ship(at)
	for k in 3:
		_drone(_orbit(at, k, 3, 56.0))

func _do_sawmoons() -> void:
	var at := Vector2(_w * 0.5, 100)
	var r := 60.0 + 22.0 * sin(_clock * 2.6)
	_walkers(at, 92.0, 0.42)
	_ship(at)
	for k in 3:
		var p := _orbit(at, k, 3, r)
		for b in 3:
			_blade(p, 20.0, _clock * 13.0 + TAU * b / 3.0, 0.7)
		_drone(p)

func _do_pinwheel() -> void:
	var at := Vector2(_w * 0.5, 100)
	var hot := smoothstep(0.7, 1.0, _u) * (1.0 - smoothstep(2.6, 2.9, _u))
	var r := lerpf(44.0, 82.0, hot)
	_walkers(at, 100.0, 0.42)
	if hot > 0.1:
		for k in 6:
			draw_circle(at + Vector2.from_angle(_clock * 9.0 + k) * 12.0, 34.0, Color(1, 0.5, 0.15, 0.16 * hot), true, -1.0, true)
	_ship(at)
	for k in 5:
		_blade(at, r, _clock * 5.5 + TAU * k / 5.0, lerpf(1.0, 1.6, hot))

func _do_sunstreak() -> void:
	_flames(Vector2(-30.0 + _w * 0.62 * _u, 100.0 + 34.0 * sin(_u * 4.2)), Vector2.RIGHT, 1.1)
	_trail(Color("ffc04d"), 66.0, 1.3, 6)

func _do_black_ice() -> void:
	_trail(Color("6cc8ff"), 40.0, 1.0, 5, true)

func _do_cold_star() -> void:
	var c := Vector2(_w * 0.6, 100)
	var on := smoothstep(0.1, 0.4, _u) * (1.0 - smoothstep(1.9, 2.1, _u))
	if on > 0.0:
		_swirl(c, 88.0 * on, on, ICE)
	for k in 7:
		var a := TAU * k / 7.0
		var t := clampf((_u - 0.4) / 0.9, 0.0, 1.0)
		var p := c + Vector2(cos(a) * 110.0, sin(a) * 74.0).rotated(t) * (1.0 - 0.55 * t)
		if _u < 2.0 + 0.04 * k:
			_foe(p, 1.0, 1.0 if t > 0.55 else 0.0)
		else:
			_pop(p, _u - 2.0 - 0.04 * k, ICE, 1.5)
	_ring(c, 260.0 * (_u - 2.0), 1.0 - 1.6 * (_u - 2.0) if _u > 2.0 else 0.0, ICE, 6.0)
	_ship(Vector2(46, 100))

func _do_collapse() -> void:
	var c := Vector2(_w * 0.6, 100)
	var on := smoothstep(0.1, 0.4, _u) * (1.0 - smoothstep(1.4, 1.5, _u))
	if on > 0.0:
		_swirl(c, 84.0 * on, on, _tone)
	for k in 9:
		var a := TAU * k / 9.0
		var t := clampf((_u - 0.4) / 0.9, 0.0, 1.0)
		var p := c + Vector2(cos(a) * 120.0, sin(a) * 76.0).rotated(t * 1.5) * (1.0 - 0.72 * t)
		if _u < 1.5:
			_foe(p)
		else:
			_pop(p, _u - 1.5, _tone, 2.0)
	if _u > 1.5:
		var t := (_u - 1.5) / 0.7
		draw_circle(c, 120.0 * ease(minf(t, 1.0), 0.4), Color(1, 0.9, 1, maxf(0.0, 0.6 - 0.8 * t)), true, -1.0, true)
		_ring(c, 210.0 * ease(minf(t, 1.0), 0.5), 1.0 - t, _tone, 12.0)
	_ship(Vector2(46, 100))

func _do_duet() -> void:
	var a := Vector2(_w * 0.2, 100)
	var b := Vector2(_w * 0.72, 100)
	for k in 8:
		var p := b + Vector2(cos(TAU * k / 8.0) * 84.0, sin(TAU * k / 8.0) * 70.0)
		_mark(p, 1.0 if k % 2 == 0 else 1.4)
	_ring(a, 170.0 * (_u - 0.4), 1.0 - (_u - 0.4) / 0.7 if _u > 0.4 else 0.0, _tone, 7.0)
	for s: float in [0.75, 1.15]:
		_ring(b, 190.0 * (_u - s), 1.0 - (_u - s) / 0.7 if _u > s else 0.0, _tone, 7.0)
	_ship(a)
	_ship(b, Color(1.0, 0.55, 0.85, 0.95))

func _do_tether() -> void:
	var y := lerpf(22.0, 178.0, clampf((_u - 0.3) / 1.8, 0.0, 1.0))
	var a := Vector2(_w * 0.12, y)
	var b := Vector2(_w * 0.88, y)
	for k in 10:
		var p := Vector2(_w * (0.26 + 0.12 * (k % 5)), 78.0 if k < 5 else 138.0)
		_mark(p, 0.3 + 1.8 * (p.y - 22.0) / 156.0)
	_bolt(a, b, _tone)
	_bolt(a, b, _tone, 0.6)
	_ship(a)
	_ship(b, Color(1.0, 0.55, 0.85, 0.95))

func _do_stormfront() -> void:
	var at := Vector2(46, 100)
	_u = fmod(_u, 1.5)
	var t := (_u - 0.25) / 0.95
	for k in 9:
		var p := Vector2(_w * [0.45, 0.62, 0.8][k % 3] + 12.0 * (k / 3), 40.0 + 60.0 * (k / 3))
		_mark(p, 0.25 + 0.95 * (p.x - at.x) / (_w - at.x))
	if t > 0.0 and t < 1.0:
		var shots: Array[Vector2] = []
		for k in 4:
			shots.append(at + Vector2((_w - at.x) * t, (k - 1.5) * 56.0 * minf(t * 1.8, 1.0)))
		for k in 3:
			_bolt(shots[k], shots[k + 1], _tone)
		for s in shots:
			_shot(s, Vector2.RIGHT)
	_ship(at)

# --- boosts, and the two that are not for keeps ----------------------------------------------

func _do_overcharge() -> void:
	var at := Vector2(50, 100)
	var gap := 0.36 / (1.0 + 0.36 * _lv) if _lv > 0 else 0.36
	var end := _w - 50.0
	var t := fmod(_clock, gap)
	var x := at.x + t * 330.0
	while x < end - 16.0:
		_shot(Vector2(x, 100), Vector2.RIGHT)
		x += gap * 330.0
	_foe(Vector2(end, 100), 1.0, 0.0, 1.5 + 0.12 * sin(_clock * TAU / gap))
	_pop(Vector2(end - 22.0, 100), t * 1.4, Color("bfeaff"), 0.7)
	_ship(at)

## One tough enemy, and how many shots it takes.
func _do_amplify() -> void:
	var at := Vector2(50, 100)
	var foe := Vector2(_w - 62.0, 100)
	var need := maxi(1, 4 - _lv)
	var big := 1.0 + 0.28 * _lv
	_u = fmod(_u, 1.5)
	var hits := 0
	for k in need:
		var land := 0.55 + 0.24 * k
		_fly(at, foe - Vector2(24, 0), land - 0.36, land, Color("ffcf7a"), big)
		if _u >= land:
			hits += 1
			_pop(foe - Vector2(24, 0), _u - land, FLAME, 0.7)
	if hits < need:
		_foe(foe, 1.0, 0.0, 1.55)
		draw_arc(foe, 44.0, -PI * 0.5, -PI * 0.5 + TAU, 40, Color(1, 1, 1, 0.16), 7.0, true)
		draw_arc(foe, 44.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - float(hits) / need), 40, Color("7dffa8"), 7.0, true)
	else:
		_pop(foe, _u - 0.55 - 0.24 * (need - 1), Color("7dffa8"), 1.9)
	_ship(at)

func _do_reach() -> void:
	var at := Vector2(_w * 0.5, 100)
	var r := 44.0 + 15.0 * _lv
	draw_arc(at, 44.0, 0.0, TAU, 40, Color(1, 1, 1, 0.2), 2.5, true)
	draw_circle(at, r, Color(_tone, 0.14), true, -1.0, true)
	_ring(at, r, 0.9, _tone, 4.0)
	for k in 4:
		var way := Vector2.from_angle(TAU * k / 4.0 + PI / 4.0)
		var tip := at + way * (r + 2.0 + 6.0 * sin(_clock * 6.0))
		draw_polyline(PackedVector2Array([tip - way.rotated(0.8) * 16.0, tip, tip - way.rotated(-0.8) * 16.0]), Color.WHITE, 4.5, true)
	_walkers(at, r + 14.0, 0.55)
	_ship(at)

## A clock that runs round, and what happens each time it is full.
func _do_haste() -> void:
	var at := Vector2(_w * 0.5, 100)
	var period := 1.15 / (1.0 + 0.32 * _lv)
	var t := fmod(_clock, period) / period
	draw_arc(at, 44.0, 0.0, TAU, 40, Color(1, 1, 1, 0.16), 8.0, true)
	draw_arc(at, 44.0, -PI * 0.5, -PI * 0.5 + TAU * t, 40, _tone.lightened(0.2), 8.0, true)
	_ring(at, 50.0 + _w * 0.42 * t, 1.0 - t, _tone, 6.0)
	_ship(at)

func _do_magnet() -> void:
	var at := Vector2(_w * 0.5, 100)
	var r := 62.0 + 26.0 * _lv
	draw_arc(at, r, 0.0, TAU, 48, Color(_tone, 0.45), 3.0, true)
	for k in 18:
		var a := k * 2.4
		var d := 48.0 + 8.5 * k
		var home := at + Vector2(cos(a) * d * 1.25, sin(a) * minf(d, 88.0))
		var gone := 0.0
		if home.distance_to(at) < r * 1.15:
			gone = ease(clampf((_u - 0.45 - 0.05 * k) / 0.45, 0.0, 1.0), 2.5)
		if gone < 1.0:
			var p := home.lerp(at, gone)
			draw_circle(p, 11.0, Color(0.7, 0.45, 1.0, 0.35), true, -1.0, true)
			draw_circle(p, 5.5, Color("efe0ff"), true, -1.0, true)
	_ship(at)

## One more piece on the ring; then something hits, and only a piece is lost.
func _do_plating() -> void:
	var at := Vector2(_w * 0.42, 100)
	var most := 2 + next + (0 if _lv < next else 1)
	var land := 1.5
	var on := _u < 0.5 and _lv == next
	var have := most - (1 if _u > land else 0)
	_bump(at, land)
	_hull(at, have, most, most - 1 if on and fmod(_u, 0.25) < 0.13 else -1)
	_ship(at)

## Something runs into the ship from the right and is gone.
func _bump(at: Vector2, land: float) -> void:
	var p := Vector2(lerpf(_w + 26.0, at.x + 58.0, clampf(_u / land, 0.0, 1.0)), 100.0)
	if _u < land:
		_foe(p)
	else:
		_pop(p, _u - land, Color("ff6f7d"), 1.3)

func _do_repair() -> void:
	var at := Vector2(_w * 0.42, 100)
	var back := _u > 1.2
	var p := Vector2(_w - 70.0, 100).lerp(at, ease(clampf((_u - 0.4) / 0.8, 0.0, 1.0), 2.2))
	_hull(at, 3 if back else 2, 3, 2 if back and _u < 1.8 and fmod(_u, 0.25) < 0.13 else -1)
	_ship(at)
	if not back:
		_picture("heart", p, 62.0, Color("9dffc6"))
	else:
		_ring(at, 44.0 + 130.0 * (_u - 1.2), 1.0 - 1.6 * (_u - 1.2), Color("9dffc6"), 6.0)

## Far stronger shots; but what breaks stays broken.
func _do_glass() -> void:
	var at := Vector2(_w * 0.3, 100)
	for k in 3:
		_mark(Vector2(_w - 40.0, 40.0 + 60.0 * k), 0.75 + 0.2 * k)
		_fly(at, Vector2(_w - 40.0, 40.0 + 60.0 * k), 0.35 + 0.2 * k, 0.75 + 0.2 * k, Color("ff8d98"), 1.7)
	var land := 1.75
	if _u > 1.1:
		var p := Vector2(at.x + 58.0, lerpf(-26.0, 100.0, clampf((_u - 1.1) / (land - 1.1), 0.0, 1.0)))
		if _u < land:
			_foe(p)
		else:
			_pop(p, _u - land, Color("ff6f7d"), 1.3)
	_hull(at, 3 if _u < land else 2, 3)
	_ship(at)
	if _u > land + 0.2:
		var h := Vector2(_w * 0.62, 100)
		var a := smoothstep(land + 0.2, land + 0.4, _u)
		_picture("heart", h, 84.0, Color(0.7, 0.7, 0.8, 0.6 * a))
		draw_line(h + Vector2(-34, -34), h + Vector2(34, 34), Color("ff6f7d", a), 8.0, true)

## More of them come, and the bar underneath fills faster.
func _do_beacon() -> void:
	var at := Vector2(_w * 0.5, 84)
	var crowd := 5 if _u < 1.0 else 11
	for k in crowd:
		var a := k * 2.4
		var d := lerpf(_w * 0.5, 60.0, fmod(_clock * 0.55 + k * 0.29, 1.0))
		_foe(at + Vector2(cos(a) * d, sin(a) * d * 0.5))
	_ship(at)
	draw_line(Vector2(30, 180), Vector2(_w - 30.0, 180), Color(0, 0, 0.05, 0.8), 18.0, true)
	var full := fmod(_u * (0.45 if _u < 1.0 else 1.1), 1.0)
	draw_line(Vector2(30, 180), Vector2(30.0 + (_w - 60.0) * full, 180), _tone, 12.0, true)

func _do_sparks() -> void:
	var purse := Vector2(_w * 0.72, 100)
	for k in 6:
		var t := clampf((_u - 0.2 - 0.14 * k) / 0.6, 0.0, 1.0)
		if t < 1.0:
			var from := Vector2(_w * 0.2, 100) + Vector2.from_angle(TAU * k / 6.0) * 46.0
			_picture("spark", from.lerp(purse, ease(t, 2.0)), 50.0, GOLD)
	_picture("up", purse, 96.0, Color(GOLD.lightened(0.3), 0.9))
	_ring(purse, 58.0 + 6.0 * sin(_clock * 6.0), 0.9, GOLD, 5.0)

# --- things that open which are not one card ---------------------------------------------------

func _do_fusions() -> void:
	_u = fmod(_u, 1.6)
	if _u < MEET:
		_meet("drones", "halo")
	else:
		var c := Vector2(_w * 0.5, 100)
		var t := (_u - MEET) / 0.6
		_ring(c, 62.0 + 8.0 * sin(t * PI), 1.0, Look.PINK, 6.0)
		_picture("fusion", c, 108.0 * minf(1.0, t * 4.0), Color.WHITE)

## The dots of the sectors light up, and a lock springs open.
func _do_locked() -> void:
	for k in 3:
		var p := Vector2(_w * 0.18 + k * 46.0, 100)
		var on := _u > 0.35 + 0.35 * k
		draw_circle(p, 13.0, Look.BLUE.lightened(0.4) if on else Color(1, 1, 1, 0.2), true, -1.0, true)
		_ring(p, 13.0 + 60.0 * (_u - 0.35 - 0.35 * k), 1.0 - 2.4 * (_u - 0.35 - 0.35 * k) if on else 0.0, Look.BLUE, 4.0)
	var c := Vector2(_w * 0.74, 100)
	var up := smoothstep(1.4, 1.55, _u)
	draw_rect(Rect2(c + Vector2(-30, -4), Vector2(60, 46)), Color.WHITE)
	draw_circle(c + Vector2(0, 17), 7.0, Color(0.1, 0.05, 0.2), true, -1.0, true)
	draw_arc(c + Vector2(0, -8.0 - 18.0 * up), 20.0, PI, TAU, 20, Color.WHITE, 8.0, true)
	draw_line(c + Vector2(-20, -8.0 - 18.0 * up), c + Vector2(-20, -2), Color.WHITE, 8.0, true)
	_ring(c, 40.0 + 90.0 * (_u - 1.5), 1.0 - 1.6 * (_u - 1.5) if _u > 1.5 else 0.0, GOLD, 6.0)

func _do_boosts() -> void:
	_row_of(["overcharge", "plating"])

func _do_more_boosts() -> void:
	_row_of(["amplify", "reach", "magnet"])

func _do_risky_boosts() -> void:
	_row_of(["haste", "glass", "beacon"])

func _row_of(ids: Array) -> void:
	for k in ids.size():
		var t := clampf((_u - 0.15 - 0.2 * k) / 0.25, 0.0, 1.0)
		var p := Vector2(_w * (k + 0.5) / ids.size(), 100)
		var s := 96.0 * (t if t < 1.0 else 1.0 + 0.06 * sin(_clock * 5.0 + k))
		_ring(p, s * 0.66, t, Kit.CORES[ids[k]].color, 4.0)
		_picture(Kit.CORES[ids[k]].icon, p, s, Kit.CORES[ids[k]].color.lightened(0.4))

## Three cards turn over and are three others.
func _do_other_cards() -> void:
	var u := fmod(_u, 1.5)
	var before := [Look.BLUE, Look.PINK, GOLD]
	var after := [Color("9dffc6"), Look.VIOLET, FLAME]
	for k in 3:
		var t := clampf((u - 0.4 - 0.12 * k) / 0.35, 0.0, 1.0)
		var wide := absf(cos(t * PI)) * 74.0 + 3.0
		var tone: Color = before[k] if t < 0.5 else after[k]
		var r := Rect2(_w * 0.5 + (k - 1) * 96.0 - wide * 0.5, 44, wide, 112)
		draw_rect(r, Color(tone, 0.35))
		draw_rect(r, tone.lightened(0.3), false, 5.0)
