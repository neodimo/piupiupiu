class_name Look
## Midnight neon: the game's colours, type and controls in one place, so every
## screen is made of the same frosted parts. Sizes are viewport units; about 2.7
## of them make a point on every phone (see ScreenLayout).

const INK := Color("ffffff")
const SOFT := Color("f0edff")
const PINK := Color("ff62c8")
const BLUE := Color("5fd4ff")
const VIOLET := Color("c77dff")
const AMBER := Color("ffb443")
const SCRIM := Color(0.008, 0.002, 0.04, 0.46)
## Light rather than paint: what tubes and fills are made of. Across a screen
## they run from pink on the left to blue on the right, like the logo.
const TUBE_PINK := Color("ff3da8")
const TUBE_VIOLET := Color("9a4dff")
const TUBE_BLUE := Color("2fb4ff")
## How far a menu takes the arena down.
const DIM := 0.62

const TITLE := 96
const BUTTON := 50
const BODY := 39
const SMALL := 34

## Corner radii.
const PANEL := 84.0
const CARD := 64.0
const TILE := 46.0

const _TYPEFACE := preload("res://art/fonts/Quicksand.ttf")
const _INK := preload("res://art/ink.gdshader")
static var _fonts := {}
static var _ink: ShaderMaterial
static var _dot: Texture2D

## The same colour at full strength, for light rather than for words.
static func vivid(color: Color) -> Color:
	return Color.from_hsv(color.h, clampf(color.s * 1.45, 0.55, 0.95), 1.0)

## The same colour, as light or as deep as `lum` asks: how bright it is to the eye,
## where white is 1. White words are easy to read on anything up to about 0.18.
static func deep(color: Color, lum: float) -> Color:
	var c := vivid(color).srgb_to_linear()
	c = c.lerp(Color(c.get_luminance(), c.get_luminance(), c.get_luminance()), 0.12)
	var k := lum / maxf(c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722, 0.001)
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0)).linear_to_srgb()

static func font(weight := 700) -> Font:
	if not _fonts.has(weight):
		var v := FontVariation.new()
		v.base_font = _TYPEFACE
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = v
	return _fonts[weight]

static func style(l: Control, size: int, color := INK, weight := 700) -> void:
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)

static func label(text: String, size: int, color := INK, weight := 700, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style(l, size, color, weight)
	l.material = ink()
	return l

## Set a one-line label as large as fits in `width`, up to `size`.
static func fit(l: Label, width: float, size: int, least := 22) -> void:
	while size > least and font().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	l.add_theme_font_size_override("font_size", size)

static func icon(name: String, tint := INK) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://art/neon/icon_%s.png" % name)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate = tint
	r.material = ink()
	return r

## What every word and icon is printed with (art/ink.gdshader).
static func ink() -> ShaderMaterial:
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = _INK
	return _ink

## An empty box that lets touches through.
static func box(back: Glass = null) -> Control:
	var b := Control.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if back:
		b.add_child(back)
	return b

## A button that is only its glass and what is put on it. It gives a little
## under the finger.
static func button(back: Glass, action: Callable) -> Button:
	var b := Button.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.add_child(back)
	b.button_down.connect(func(): b.create_tween().tween_property(b, "scale", Vector2(0.96, 0.96), 0.08))
	b.button_up.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK))
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.pressed.connect(action)
	return b

## Glass pill with an icon at its left end and the caption in the middle. One that
## lies `on_glass` lets the sheet under it show through.
static func pill(caption: String, icon_name: String, action: Callable, main := false, on_glass := false) -> Button:
	var back := Glass.solid(200.0, Glass.MAIN.tint, Glass.MAIN.tint2, Glass.MAIN.rim, 0.25, 0.1) if main and on_glass \
		else Glass.inset(200.0) if on_glass else Glass.frost(200.0, Glass.MAIN if main else {})
	var b := button(back, action)
	var i := icon(icon_name)
	b.add_child(i)
	var l := label(caption, BUTTON)
	b.add_child(l)
	b.resized.connect(func():
		var s := minf(88.0, b.size.y - 24.0)
		ScreenLayout.place(i, Rect2(34.0, (b.size.y - s) * 0.5, s, s))
		# Centred on the button if the words fit there, or else beside the icon.
		var wide := font().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, BUTTON).x > b.size.x - 230.0
		var room := Rect2(118.0, 0.0, b.size.x - 118.0 - 36.0, b.size.y) if wide else Rect2(110.0, 0.0, b.size.x - 220.0, b.size.y)
		fit(l, room.size.x, BUTTON)
		ScreenLayout.place(l, room))
	return b

static func fill(c: Control, inset := 0.0) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(inset))

static func sprite(s: AnimatedSprite2D, art: String, size: float, spin := 0.0) -> void:
	s.sprite_frames = SheetAnim.build_from_textures([load("res://art/neon/%s.png" % art)])
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.scale = Vector2(size, size)
	# Drawn a little past full strength, so its lines are among the lights.
	s.self_modulate = Color(1.18, 1.18, 1.18)
	if spin > 0.0:
		s.rotation = randf_range(0.0, TAU)
		s.create_tween().set_loops().tween_property(s, "rotation", TAU, spin).as_relative()

## A small round dot with a clean edge, for sparks.
static func dot() -> Texture2D:
	if _dot == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(31.0 - Vector2(x - 31.5, y - 31.5).length(), 0.0, 1.0)))
		img.generate_mipmaps()
		_dot = ImageTexture.create_from_image(img)
	return _dot

static func commas(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
