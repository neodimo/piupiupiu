extends ColorRect
class_name Glass
## A rounded panel that fills its parent and sits behind the parent's content.
## `frost` blurs the game behind it; `solid` reads nothing behind it and is for
## small shapes and for anything that already sits on frosted glass.

## Room around the panel for its shadow.
const PAD := 60.0
## The one button on a screen that most people want.
const MAIN := {"tint": Color(0.70, 0.06, 0.74, 0.74), "rim": Color(1.0, 0.80, 0.98, 1.0), "light": 0.35}

const _FROST := preload("res://art/glass.gdshader")
const _SOLID := preload("res://art/pill.gdshader")

static func frost(radius: float, params := {}) -> Glass:
	return _make(_FROST, radius, params)

static func solid(radius: float, top: Color, bottom: Color, rim := Color(1, 1, 1, 0.35), glow := 0.0) -> Glass:
	return _make(_SOLID, radius, {"top": top, "bot": bottom, "rim": rim, "glow": glow})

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
