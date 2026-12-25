extends ColorRect
class_name Glass
## A rounded panel that fills its parent and sits behind the parent's content.
## `frost` is frosted glass with the game showing through it; `solid` reads
## nothing behind it and is for small shapes and for anything that already sits on
## glass, like `inset`, a card on a sheet.

## Room around the panel for its shadow.
const PAD := 60.0
## The button on a screen that most people want: filled with light.
const MAIN := {"tint": Color(0.93, 0.16, 0.66, 0.90), "tint2": Color(0.50, 0.17, 0.95, 0.92),
	"rim": Color(1.0, 0.86, 0.96), "rim2": Color(0.90, 0.84, 1.0), "light": 0.25}
## The same in the logo's blue, where two of them stand together.
const MAIN_BLUE := {"tint": Color(0.05, 0.50, 0.90, 0.90), "tint2": Color(0.24, 0.24, 0.92, 0.92),
	"rim": Color(0.84, 0.97, 1.0), "rim2": Color(0.86, 0.88, 1.0), "light": 0.25}

const _FROST := preload("res://art/glass.gdshader")
const _SOLID := preload("res://art/pill.gdshader")

static func frost(radius: float, params := {}) -> Glass:
	return _make(_FROST, radius, params)

## Glass stained in one colour, for a panel that is about one thing.
static func lit(color: Color) -> Dictionary:
	return {"tint": Color(Look.deep(color, 0.14), 0.42), "tint2": Color(Look.deep(color, 0.07), 0.46),
		"rim": color.lightened(0.55), "rim2": color.lightened(0.55)}

static func solid(radius: float, top: Color, bottom: Color, rim := Color(1, 1, 1, 0.35), shade := 0.0, light := 0.0) -> Glass:
	return _make(_SOLID, radius, {"top": top, "bot": bottom, "rim": rim, "shade": shade, "light": light})

## A card or a button that lies on a sheet of glass and lets it show through.
static func inset(radius: float, color := Color.WHITE) -> Glass:
	if color == Color.WHITE:
		return solid(radius, Color(1, 1, 1, 0.13), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.42))
	return solid(radius, Color(Look.deep(color, 0.15), 0.56), Color(Look.deep(color, 0.07), 0.50), Color(color.lightened(0.5), 0.8))

## The square behind an ability's icon: its colour, deep enough for white on it.
static func tile(color: Color, on := 1.0) -> Glass:
	return solid(Look.TILE, Color(Look.deep(color, 0.24), on), Color(Look.deep(color, 0.10), on), Color(color.lightened(0.6), 0.9 * on), 0.25 * on)

## Change the colour of a panel that is already there.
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
