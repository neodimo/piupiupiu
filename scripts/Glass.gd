extends ColorRect
class_name Glass
## A rounded panel that fills its parent and sits behind the parent's content.
## `frost` is glass with a neon tube round its edge and the game faintly behind
## it; `solid` reads nothing behind it and is for small shapes and for anything
## that already sits on glass.

## Room around the panel for the light it throws.
const PAD := 60.0
## The buttons on a screen that most people want: filled, and brighter than the rest.
const MAIN := {"tint": Color(0.80, 0.06, 0.58, 0.93), "tint2": Color(0.36, 0.06, 0.80, 0.95),
	"rim": Color(1.0, 0.62, 0.90), "rim2": Color(0.80, 0.62, 1.0), "halo": 0.80, "wash": 0.22, "light": 0.5}
## The same in the logo's blue, where two of them stand together.
const MAIN_BLUE := {"tint": Color(0.02, 0.36, 0.78, 0.93), "tint2": Color(0.16, 0.10, 0.74, 0.95),
	"rim": Color(0.52, 0.90, 1.0), "rim2": Color(0.60, 0.66, 1.0), "halo": 0.80, "wash": 0.22, "light": 0.5}

const _FROST := preload("res://art/glass.gdshader")
const _SOLID := preload("res://art/pill.gdshader")

static func frost(radius: float, params := {}) -> Glass:
	return _make(_FROST, radius, params)

## Glass lit in one colour, for a card that is about one thing.
static func lit(color: Color) -> Dictionary:
	var pure := Look.vivid(color)
	return {"rim": pure, "rim2": pure, "tint": Color(pure.darkened(0.86), 0.84), "wash": 0.40, "halo": 0.62, "light": 0.3}

## Glass lit from one colour to another, left to right.
static func between(left: Color, right: Color, more := {}) -> Dictionary:
	var d := {"rim": left, "rim2": right}
	d.merge(more, true)
	return d

static func solid(radius: float, top: Color, bottom: Color, rim := Color(1, 1, 1, 0.35), glow := 0.0, light := 0.0) -> Glass:
	return _make(_SOLID, radius, {"top": top, "bot": bottom, "rim": rim, "glow": glow, "light": light})

## The square behind an ability's icon.
static func tile(color: Color, on := 1.0) -> Glass:
	var pure := Look.vivid(color)
	return solid(Look.TILE, Color(pure.darkened(0.42), on), Color(pure.darkened(0.80), on), Color(pure.lightened(0.25), on), 0.45 * on, 0.25 * on)

## Change the light of a panel that is already there.
func relight(color: Color) -> void:
	var m := material as ShaderMaterial
	var params := lit(color)
	for k: String in params:
		m.set_shader_parameter(k, params[k])

static func _make(shader: Shader, radius: float, params: Dictionary) -> Glass:
	var g := Glass.new()
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("pad", PAD)
	m.set_shader_parameter("radius", radius)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	g.material = m
	g.show_behind_parent = true
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.offset_left = -PAD
	g.offset_top = -PAD
	g.offset_right = PAD
	g.offset_bottom = PAD
	g.resized.connect(func(): m.set_shader_parameter("size", g.size))
	return g
