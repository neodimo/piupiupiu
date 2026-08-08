extends Node2D
## Mass-spring vector grid — the Geometry Wars "flex" background.
## Godot-native rebuild of the Unity VectorGrid asset: a lattice of point
## masses connected by springs to their neighbours and their rest position,
## disturbed by explosions and the player, drawn as glowing lines whose
## colour shifts with local displacement/energy (blue at rest → cyan → green
## → hot yellow where the grid is violently pushed). Colours are pushed into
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
## Displacement (px) at which a line reaches full hot colour.
@export var color_energy_scale: float = 360.0
@export var rest_color: Color = Color(0.12, 0.28, 0.75, 0.45)
## Preserve the bright, reactive detail without turning a full-arena shockwave
## into thousands of individual CanvasItem draw calls on an iPhone.
@export var max_colored_segments: int = 720

var _rest: PackedVector2Array = PackedVector2Array()
var _pos: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _energy: PackedFloat32Array = PackedFloat32Array()
var _origin := Vector2.ZERO
var _hue_time: float = 0.0   # drives the psychedelic hue cycling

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

## Displacement magnitude of a grid point from its rest position.
## Map a line's energy (avg endpoint displacement) to a glowing HDR colour.
## Rest → dim blue; energetic → saturated cyan/green/yellow boosted past 1.0
## so bloom catches it. This is the "colourful and amazing" grid feel.
func _line_color(energy: float) -> Color:
	# An exponential response avoids a colour cliff: even a tiny displacement
	# gently lifts the resting blue, while hard impacts travel continuously all
	# the way through cyan, green, yellow, and hot pink.
	var e := 1.0 - exp(-energy / color_energy_scale)
	var gradient := smoothstep(0.0, 1.0, e)
	var hue := lerpf(0.62, 0.92, pow(e, 0.78))
	var c := Color.from_hsv(hue, lerpf(0.50, 0.94, gradient), 1.0 + gradient * gradient * 2.8)
	c = rest_color.lerp(c, gradient)
	c.a = lerpf(rest_color.a, 1.0, gradient)
	return c

func _draw() -> void:
	# Dense static lattice: two batched calls instead of one draw call per line.
	# The energetic overlay below carries the HDR colour/width variation.
	var horizontal := PackedVector2Array()
	var vertical := PackedVector2Array()
	horizontal.resize(rows * (cols - 1) * 2)
	vertical.resize((rows - 1) * cols * 2)
	var h := 0
	var v := 0
	for r in rows:
		for c in cols:
			var i := _idx(c, r)
			if c + 1 < cols:
				horizontal[h] = _pos[i]
				horizontal[h + 1] = _pos[_idx(c + 1, r)]
				h += 2
			if r + 1 < rows:
				vertical[v] = _pos[i]
				vertical[v + 1] = _pos[_idx(c, r + 1)]
				v += 2
	draw_multiline(horizontal, rest_color, 0.9, false)
	draw_multiline(vertical, rest_color, 0.9, false)

	var colored_drawn := 0
	for r in rows:
		for c in cols:
			var i := _idx(c, r)
			if c + 1 < cols:
				var j := _idx(c + 1, r)
				var e := (_energy[i] + _energy[j]) * 0.5
				if e > 1.0 and colored_drawn < max_colored_segments:
					var w := 1.1 + clampf(e / color_energy_scale, 0.0, 1.0) * 1.9
					draw_line(_pos[i], _pos[j], _line_color(e), w, true)
					colored_drawn += 1
			if r + 1 < rows:
				var j2 := _idx(c, r + 1)
				var e2 := (_energy[i] + _energy[j2]) * 0.5
				if e2 > 1.0 and colored_drawn < max_colored_segments:
					var w2 := 1.1 + clampf(e2 / color_energy_scale, 0.0, 1.0) * 1.9
					draw_line(_pos[i], _pos[j2], _line_color(e2), w2, true)
					colored_drawn += 1
