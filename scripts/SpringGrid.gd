extends Node2D
## Mass-spring vector grid — the Geometry Wars "flex" background.
## Godot-native rebuild of the Unity VectorGrid asset: a lattice of point
## masses connected by springs to their neighbours and their rest position,
## disturbed by explosions and the player, drawn as a loose net of glowing lines
## whose colour shifts with local displacement/energy (violet and blue at rest →
## bright blue → hot pink where it is violently pushed). Colours are pushed into
## HDR range so the WorldEnvironment glow blooms the energetic lines.

## The grid is an arena-sized world surface. It intentionally extends beyond
## the portrait viewport so camera travel reveals new grid space.
@export var cols: int = 56
@export var rows: int = 101
@export var spacing: float = 35.0
@export var arena_half: Vector2 = Vector2(950.0, 1750.0)
@export var stiffness: float = 19.0      # slow, weighty pull back toward rest
@export var link_stiffness: float = 17.0 # carries shockwaves through the mesh
@export var damping: float = 1.35        # deliberately under-damped: big elastic recoil
@export var impulse_gain: float = 3.2    # every gameplay hit lands with real force
@export var falloff_power: float = 1.65  # smooth edge rather than a hard impulse ring
## Displacement (units) at which a line is about two thirds of the way to hot.
@export var color_energy_scale: float = 150.0
## Colours at rest, drifting across the arena; the alpha is the line's own.
@export var rest_violet: Color = Color(0.62, 0.38, 1.0, 0.30)
@export var rest_blue: Color = Color(0.25, 0.66, 1.0, 0.30)
## Every `line_step`th row and column is drawn. The springs in between still
## shape the lines, which keeps the curves smooth.
@export var line_step: int = 2
## However hard the springs are thrown, lines are drawn at most this far out, so
## a big blast reads as a swell and never as a tangle.
@export var max_swell: float = 70.0

var _rest: PackedVector2Array = PackedVector2Array()
var _pos: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _energy: PackedFloat32Array = PackedFloat32Array()
var _origin := Vector2.ZERO
var _hue_time: float = 0.0   # drives the slow drift of shape and colour
var _bent: PackedVector2Array = PackedVector2Array()

func _idx(c: int, r: int) -> int:
	return r * cols + c

func _ready() -> void:
	# Keep the declared arena and lattice in agreement if either is tuned.
	cols = maxi(cols, int(ceil(arena_half.x * 2.0 / spacing)) + 1)
	rows = maxi(rows, int(ceil(arena_half.y * 2.0 / spacing)) + 1)
	_origin = Vector2(-(cols - 1) * spacing * 0.5, -(rows - 1) * spacing * 0.5)
	for r in rows:
		for c in cols:
			var p := _origin + Vector2(c * spacing, r * spacing)
			_rest.append(p)
			_pos.append(p)
			_vel.append(Vector2.ZERO)
			_energy.append(0.0)
			_bent.append(p)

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
			var d := _pos[i] - local
			var dist := d.length()
			if dist < radius and dist > 0.001:
				# The exponent gives the wave a soft, continuous edge. Combined with
				# low damping this creates a large wobbling pocket instead of a small
				# one-frame dent.
				var falloff := pow(1.0 - dist / radius, falloff_power)
				_vel[i] += d / dist * strength * impulse_gain * falloff

func _physics_process(delta: float) -> void:
	var n := _pos.size()
	for i in n:
		var force := (_rest[i] - _pos[i]) * stiffness
		force -= _vel[i] * damping
		_vel[i] += force * delta
	# neighbour springs (right + down), applied symmetrically
	for r in rows:
		for c in cols:
			var i := _idx(c, r)
			if c + 1 < cols:
				var j := _idx(c + 1, r)
				var f: Vector2 = (_pos[j] - _pos[i]) - (_rest[j] - _rest[i])
				f *= link_stiffness * delta
				_vel[i] += f
				_vel[j] -= f
			if r + 1 < rows:
				var j2 := _idx(c, r + 1)
				var f2: Vector2 = (_pos[j2] - _pos[i]) - (_rest[j2] - _rest[i])
				f2 *= link_stiffness * delta
				_vel[i] += f2
				_vel[j2] -= f2
	for i in n:
		_pos[i] += _vel[i] * delta
		_energy[i] = (_pos[i] - _rest[i]).length()
	_hue_time += delta
	queue_redraw()

## Colour of one stretch of line: violet to blue at rest, then through bright
## blue to hot pink where the net is pushed. Past 1.0 the glow catches it.
func _line_color(at: Vector2, energy: float) -> Color:
	var drift := 0.5 + 0.5 * sin(at.x * 0.0022 + at.y * 0.0016 + _hue_time * 0.3)
	var rest := rest_violet.lerp(rest_blue, drift)
	if energy < 0.5:
		return rest
	var e := 1.0 - exp(-energy / color_energy_scale)
	var hot := Color.from_hsv(lerpf(0.55, 0.90, e), 0.62, 1.15 + e * 0.9, 0.95)
	return rest.lerp(hot, minf(e * 1.6, 1.0))

## The cells on screen, with a margin for the camera's next step.
func _visible_cells() -> Rect2i:
	var whole := Rect2i(0, 0, cols, rows)
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return whole
	var half: Vector2 = ScreenLayout.view * 0.5 / camera.zoom + Vector2.ONE * (max_swell + spacing * 2.0)
	var centre := to_local(camera.get_screen_center_position())
	var first := Vector2i(((centre - half - _origin) / spacing).floor())
	var last := Vector2i(((centre + half - _origin) / spacing).ceil())
	return Rect2i(first, last - first + Vector2i.ONE).intersection(whole)

## Where each visible point is drawn: its own push evened out with its
## neighbours', held within max_swell, on top of a slow drift that keeps the net
## from ever looking ruled.
func _bend(cells: Rect2i) -> void:
	var sway_x := PackedFloat32Array()
	var sway_y := PackedFloat32Array()
	for r in range(cells.position.y, cells.end.y):
		sway_x.append(11.0 * sin((_origin.y + r * spacing) * 0.0048 + _hue_time * 0.5))
	for c in range(cells.position.x, cells.end.x):
		sway_y.append(11.0 * cos((_origin.x + c * spacing) * 0.0052 - _hue_time * 0.4))
	for r in range(cells.position.y, cells.end.y):
		var drawn_row := r % line_step == 0
		for c in range(cells.position.x, cells.end.x):
			if not drawn_row and c % line_step != 0:
				continue
			var i := _idx(c, r)
			var home := _rest[i]
			var push := _pos[i] - home
			if _energy[i] > 0.5 and c > 0 and r > 0 and c < cols - 1 and r < rows - 1:
				push = (push * 2.0 + _pos[i - 1] - _rest[i - 1] + _pos[i + 1] - _rest[i + 1]
						+ _pos[i - cols] - _rest[i - cols] + _pos[i + cols] - _rest[i + cols]) / 6.0
			_bent[i] = home + push * (max_swell / (max_swell + push.length())) \
					+ Vector2(sway_x[r - cells.position.y], sway_y[c - cells.position.x])

func _draw() -> void:
	var cells := _visible_cells()
	if cells.size.x < 2 or cells.size.y < 2:
		return
	_bend(cells)
	# The whole net goes to the GPU as one batch, colours included.
	var pts := PackedVector2Array()
	var line_colors := PackedColorArray()
	for r in range(cells.position.y, cells.end.y):
		if r % line_step != 0:
			continue
		for i in range(_idx(cells.position.x, r), _idx(cells.end.x - 1, r)):
			pts.append(_bent[i])
			pts.append(_bent[i + 1])
			line_colors.append(_line_color(_rest[i], (_energy[i] + _energy[i + 1]) * 0.5))
	for c in range(cells.position.x, cells.end.x):
		if c % line_step != 0:
			continue
		for r in range(cells.position.y, cells.end.y - 1):
			var i := _idx(c, r)
			pts.append(_bent[i])
			pts.append(_bent[i + cols])
			line_colors.append(_line_color(_rest[i], (_energy[i] + _energy[i + cols]) * 0.5))
	draw_multiline_colors(pts, line_colors, 2.4, true)
