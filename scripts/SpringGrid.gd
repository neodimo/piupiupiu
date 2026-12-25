extends Node2D
## Mass-spring vector grid — the Geometry Wars "flex" background.
## Godot-native rebuild of the Unity VectorGrid asset: a lattice of point
## masses connected by springs to their neighbours and their rest position,
## disturbed by explosions and the player, drawn as a loose net of glowing lines
## whose colour shifts with local displacement/energy (violet and blue at rest →
## bright blue → hot pink where it is violently pushed). Colours are pushed into
## HDR range so the WorldEnvironment glow blooms the energetic lines.
##
## The ship also paints the net as it flies: the lines around it light up, finer
## lines appear between them, and the colour runs through a spectrum behind it as
## it cools (see `paint`).

## The grid covers the arena exactly, whatever shape that has.
@export var spacing: float = 40.0
@export var stiffness: float = 150.0     # snaps back toward rest
@export var link_stiffness: float = 420.0 # sends shockwaves racing through the mesh
@export var damping: float = 5.0          # one or two quick rebounds, then calm
@export var impulse_gain: float = 16.0   # every gameplay hit lands with real force
@export var falloff_power: float = 1.65  # smooth edge rather than a hard impulse ring
## Displacement (units) at which a line is about two thirds of the way to hot.
@export var color_energy_scale: float = 110.0
## Colours at rest, drifting across the arena; the alpha is the line's own.
@export var rest_violet: Color = Color(0.58, 0.30, 1.0, 0.24)
@export var rest_blue: Color = Color(0.16, 0.58, 1.0, 0.24)
## Every `line_step`th row and column is drawn. The springs in between still
## shape the lines, which keeps the curves smooth.
@export var line_step: int = 2
## Every this many drawn lines, one is stronger at rest, which gives the dark
## field some depth without filling it.
@export var strong_every: int = 4
@export var strong: float = 2.0
## However hard the springs are thrown, lines are drawn at most this far out, so
## a big blast reads as a swell and never as a tangle.
@export var max_swell: float = 70.0
## Seconds for the ship's colour to cool all the way back to the resting net.
@export var paint_time: float = 1.0
## The colours it cools through, from the ship outwards.
@export var paint_colors: PackedColorArray = PackedColorArray([
	Color(1.00, 0.42, 0.20), Color(1.25, 0.26, 0.62), Color(1.05, 0.34, 1.45), Color(0.62, 0.62, 1.75), Color(0.62, 1.25, 1.70)])
## How strongly the space between the lines is tinted, 0 to 1.
@export var paint_sheet: float = 0.20

var cols: int
var rows: int

var _rest: PackedVector2Array = PackedVector2Array()
var _push: PackedVector2Array = PackedVector2Array()   # how far each point is off its rest
var _next: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _energy: PackedFloat32Array = PackedFloat32Array()
var _paint: PackedFloat32Array = PackedFloat32Array()   # 1 at the ship, 0 when cold
var _origin := Vector2.ZERO
var _hue_time: float = 0.0   # drives the slow drift of shape and colour
var _bent: PackedVector2Array = PackedVector2Array()
var _tone: PackedColorArray = PackedColorArray()

func _idx(c: int, r: int) -> int:
	return r * cols + c

func _ready() -> void:
	cols = roundi(Arena.half.x * 2.0 / spacing) + 1
	rows = roundi(Arena.half.y * 2.0 / spacing) + 1
	_origin = Vector2(-(cols - 1) * spacing * 0.5, -(rows - 1) * spacing * 0.5)
	for r in rows:
		for c in cols:
			var p := _origin + Vector2(c * spacing, r * spacing)
			_rest.append(p)
			_push.append(Vector2.ZERO)
			_next.append(Vector2.ZERO)
			_vel.append(Vector2.ZERO)
			_energy.append(0.0)
			_paint.append(0.0)
			_bent.append(p)
			_tone.append(rest_violet)

## Push the grid outward from a world point — call on explosions / impacts.
func disturb(world_pos: Vector2, strength: float, radius: float = 260.0) -> void:
	var local := to_local(world_pos)
	# Only test points inside the impulse's square. This avoids scanning every
	# point in the arena for every laser tick, which matters at the denser mesh.
	var min_c := clampi(int(floor((local.x - radius - _origin.x) / spacing)), 0, cols - 1)
	var max_c := clampi(int(ceil((local.x + radius - _origin.x) / spacing)), 0, cols - 1)
	var min_r := clampi(int(floor((local.y - radius - _origin.y) / spacing)), 0, rows - 1)
	var max_r := clampi(int(ceil((local.y + radius - _origin.y) / spacing)), 0, rows - 1)
	for r in range(min_r, max_r + 1):
		for c in range(min_c, max_c + 1):
			var i := _idx(c, r)
			var d := _rest[i] + _push[i] - local
			var dist := d.length()
			if dist < radius and dist > 0.001:
				# The exponent gives the wave a soft, continuous edge. Combined with
				# low damping this creates a large wobbling pocket instead of a small
				# one-frame dent.
				var falloff := pow(1.0 - dist / radius, falloff_power)
				_vel[i] += d / dist * strength * impulse_gain * falloff

## Light the net along the stretch the ship has just flown, `from` to `to`.
func paint(from: Vector2, to: Vector2, radius: float) -> void:
	var a := to_local(from)
	var b := to_local(to)
	var low := (((a.min(b) - Vector2(radius, radius)) - _origin) / spacing).ceil().max(Vector2.ZERO)
	var high := (((a.max(b) + Vector2(radius, radius)) - _origin) / spacing).floor().min(Vector2(cols - 1, rows - 1))
	for r in range(int(low.y), int(high.y) + 1):
		for c in range(int(low.x), int(high.x) + 1):
			var i := _idx(c, r)
			var d := _rest[i].distance_to(Geometry2D.get_closest_point_to_segment(_rest[i], a, b)) / radius
			if d < 1.0:
				_paint[i] = maxf(_paint[i], pow(1.0 - d * d, 1.5))

## How much of the ship's colour a place still holds: 1 at the ship, 0 when cold.
func heat_at(world_pos: Vector2) -> float:
	var at := ((to_local(world_pos) - _origin) / spacing).round()
	if at.x < 0.0 or at.y < 0.0 or at.x >= cols or at.y >= rows:
		return 0.0
	return _paint[_idx(int(at.x), int(at.y))]

## One step of the net. Points along the wall are fastened to it. The arrays are
## held in locals and written in one pass, because this is the busiest loop in
## the game.
func _physics_process(delta: float) -> void:
	var push := _push
	var next := _next
	var vel := _vel
	var energy := _energy
	var heat := _paint
	# Let go of the members, or the first write to each local would copy it.
	_push = PackedVector2Array()
	_next = PackedVector2Array()
	_vel = PackedVector2Array()
	_energy = PackedFloat32Array()
	_paint = PackedFloat32Array()
	var wide := cols
	var link := link_stiffness * delta
	var pull := stiffness * delta + link * 4.0
	var keep := 1.0 - damping * delta
	var cool := delta / paint_time
	for r in range(1, rows - 1):
		var row := r * wide
		for i in range(row + 1, row + wide - 1):
			var here := push[i]
			var v := vel[i] * keep - here * pull + (push[i - 1] + push[i + 1] + push[i - wide] + push[i + wide]) * link
			vel[i] = v
			here += v * delta
			next[i] = here
			energy[i] = here.length()
	for i in heat.size():
		if heat[i] > 0.0:
			heat[i] = maxf(0.0, heat[i] - cool)
	_push = next
	_next = push
	_vel = vel
	_energy = energy
	_paint = heat
	_hue_time += delta
	queue_redraw()

## Violet or blue at rest, then through bright blue to hot pink where the net is
## pushed. Past 1.0 the glow catches it.
func _pushed(rest: Color, energy: float) -> Color:
	var e := 1.0 - exp(-energy / color_energy_scale)
	var hot := Color.from_hsv(lerpf(0.55, 0.90, e), 0.68, 0.95 + e * 1.0, lerpf(0.55, 0.95, e))
	return rest.lerp(hot, minf(e * 1.6, 1.0))

## What the ship's colour looks like once it has cooled to `heat`.
func _paint_color(heat: float) -> Color:
	var t := heat * (paint_colors.size() - 1)
	var i := mini(int(t), paint_colors.size() - 2)
	return paint_colors[i].lerp(paint_colors[i + 1], t - i)

## The cells on screen, with a margin for the camera's next step.
func _visible_cells() -> Rect2i:
	var whole := Rect2i(0, 0, cols, rows)
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return whole
	var half: Vector2 = ScreenLayout.view * 0.5 * Stage.over / camera.zoom + Vector2.ONE * (max_swell + spacing * 2.0)
	var centre := to_local(camera.get_screen_center_position())
	var first := Vector2i(((centre - half - _origin) / spacing).floor())
	var last := Vector2i(((centre + half - _origin) / spacing).ceil())
	return Rect2i(first, last - first + Vector2i.ONE).intersection(whole)

## Where each visible point is drawn, and in what colour. Its own push is evened
## out with its neighbours' and held within max_swell, on top of a slow drift
## that keeps the net from ever looking ruled. The resting colour drifts across
## the arena, and the ship's colour goes on top.
func _bend(cells: Rect2i) -> void:
	var push := _push
	var energy := _energy
	var heat := _paint
	var rest := _rest
	var bent := _bent
	var tone := _tone
	_bent = PackedVector2Array()
	_tone = PackedColorArray()
	var wide := cols
	var left := cells.position.x
	var sway_y := PackedFloat32Array()
	var drift_sin := PackedFloat32Array()
	var drift_cos := PackedFloat32Array()
	for c in range(left, cells.end.x):
		var x := _origin.x + c * spacing
		sway_y.append(11.0 * cos(x * 0.0052 - _hue_time * 0.4))
		drift_sin.append(0.5 * sin(x * 0.0022 + _hue_time * 0.3))
		drift_cos.append(0.5 * cos(x * 0.0022 + _hue_time * 0.3))
	for r in range(cells.position.y, cells.end.y):
		var y := _origin.y + r * spacing
		var sway_x := 11.0 * sin(y * 0.0048 + _hue_time * 0.5)
		var row_sin := sin(y * 0.0016)
		var row_cos := cos(y * 0.0016)
		for c in range(cells.size.x):
			var i := r * wide + left + c
			# sin(x + y) from the two halves, so there is no sine for each point
			var color := rest_violet.lerp(rest_blue, 0.5 + drift_sin[c] * row_cos + drift_cos[c] * row_sin)
			var sway := Vector2(sway_x, sway_y[c])
			var e := energy[i]
			if e > 0.5:   # never true on the wall, where the net is fastened
				var off := (push[i] * 2.0 + push[i - 1] + push[i + 1] + push[i - wide] + push[i + wide]) / 6.0
				bent[i] = rest[i] + off * (max_swell / (max_swell + off.length())) + sway
				color = _pushed(color, e)
			else:
				bent[i] = rest[i] + push[i] + sway
			if heat[i] > 0.0:
				color = color.lerp(Color(_paint_color(heat[i]), 0.95), smoothstep(0.0, 0.42, heat[i]))
			tone[i] = color
	_bent = bent
	_tone = tone

func _draw() -> void:
	var cells := _visible_cells()
	if cells.size.x < 2 or cells.size.y < 2:
		return
	_bend(cells)
	_draw_paint(cells)
	# The whole net goes to the GPU as one batch, colours included.
	var bent := _bent
	var tone := _tone
	var pts := PackedVector2Array()
	var line_colors := PackedColorArray()
	var step := line_step * strong_every
	for r in range(cells.position.y, cells.end.y):
		if r % line_step != 0:
			continue
		var gain := strong if r % step == 0 else 1.0
		for i in range(_idx(cells.position.x, r), _idx(cells.end.x - 1, r)):
			pts.append(bent[i])
			pts.append(bent[i + 1])
			var color := tone[i]
			color.a = minf(color.a * gain, 1.0)
			line_colors.append(color)
	for r in range(cells.position.y, cells.end.y - 1):
		for i in range(_idx(cells.position.x + cells.position.x % line_step, r), _idx(cells.end.x, r), line_step):
			pts.append(bent[i])
			pts.append(bent[i + cols])
			var color := tone[i]
			if (i - r * cols) % step == 0:
				color.a = minf(color.a * strong, 1.0)
			line_colors.append(color)
	draw_multiline_colors(pts, line_colors, 2.4, true)

## The sheet is strongest just behind the ship and thinner right under it, so the
## ship itself stands out.
func _sheet(heat: float) -> float:
	return smoothstep(0.0, 0.6, heat) * (1.0 - 0.6 * smoothstep(0.55, 1.0, heat))

## What the ship has painted: a soft sheet of colour between the lines, and finer
## lines between the ones that are always there. Both bend with the net.
func _draw_paint(cells: Rect2i) -> void:
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var fine := PackedVector2Array()
	var fine_colors := PackedColorArray()
	for r in range(cells.position.y, cells.end.y - 1):
		for i in range(_idx(cells.position.x, r), _idx(cells.end.x - 1, r)):
			if _paint[i] + _paint[i + 1] + _paint[i + cols] + _paint[i + cols + 1] <= 0.0:
				continue
			var n := pts.size()
			for j: int in [i, i + 1, i + cols + 1, i + cols]:
				pts.append(_bent[j])
				colors.append(Color(_paint_color(_paint[j]), paint_sheet * _sheet(_paint[j])))
			order.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
			var faint := Color(_tone[i], minf(_paint[i] * 1.2, 0.6))
			if r % line_step != 0:
				fine.append(_bent[i])
				fine.append(_bent[i + 1])
				fine_colors.append(faint)
			if (i - r * cols) % line_step != 0:
				fine.append(_bent[i])
				fine.append(_bent[i + cols])
				fine_colors.append(faint)
	if order.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, pts, colors)
	if not fine.is_empty():
		draw_multiline_colors(fine, fine_colors, 2.4, true)
