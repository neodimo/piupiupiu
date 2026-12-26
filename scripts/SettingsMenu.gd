extends Node2D
## Settings page. Runs the game as a live, softened background so post-processing
## changes are visible in real time while you dial in a sweet spot. Audio,
## haptics, the full post-FX stack, and a god-mode toggle — all persisted.

## Room inside the scrolling columns for the cards' shadows.
const EDGE := 24
const SWITCH := Vector2(136, 76)

var _demo: Node
var _preview: AudioStreamPlayer
var _scroll_a: ScrollContainer
var _scroll_b: ScrollContainer
var _audio: VBoxContainer
var _fx: VBoxContainer
var _play: VBoxContainer
var _back: Button
var _heading: Label
var _hdr: HSlider
var _hdr_note: Label

func _ready() -> void:
	# live background demo so FX sliders show their effect immediately
	Main.demo_mode = true
	_demo = load("res://scenes/Main.tscn").instantiate()
	add_child(_demo)
	move_child(_demo, 0)

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)

	# Dimmed only a little: the panels are frosted, so the text stays readable.
	var scrim := ColorRect.new()
	scrim.color = Color(Look.SCRIM, 0.2)   # thin, or the sliders would seem to do too little
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(scrim)

	_scroll_a = _column(layer)
	_scroll_b = _column(layer)
	_audio = _group()
	_fx = _group()
	_play = _group()
	_heading = Look.label("Settings", Look.TITLE, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	layer.add_child(_heading)
	var vbox := _rows(_audio, "Sound and touch")
	_slider(vbox, "Music", Settings.music_volume, 0.0, 1.0, 0.01, func(v):
		Settings.music_volume = v
		if _preview: _preview.volume_db = Settings.music_db())
	_slider(vbox, "SFX", Settings.sfx_volume, 0.0, 1.0, 0.01, func(v): Settings.sfx_volume = v)
	_toggle(vbox, "Haptics", Settings.haptics, func(on):
		Settings.haptics = on
		Settings.buzz(20))

	vbox = _rows(_fx, "Picture")
	_slider(vbox, "Contrast", Settings.fx_contrast, 0.5, 1.8, 0.01, func(v):
		Settings.fx_contrast = v
		_reapply())
	_hdr = _slider(vbox, "HDR brightness", Settings.fx_hdr, 0.0, 1.0, 0.01, func(v):
		Settings.fx_hdr = v
		_reapply())
	_hdr_note = Look.label("", 32, Look.SOFT, 700, HORIZONTAL_ALIGNMENT_LEFT)
	_hdr_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hdr_note.custom_minimum_size = Vector2(0, 84)   # two lines, so nothing jumps when the words change
	_hdr_note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	vbox.add_child(_hdr_note)
	_say_hdr()
	_slider(vbox, "Glow", Settings.fx_glow, 0.0, 3.0, 0.05, func(v):
		Settings.fx_glow = v
		_reapply())
	_slider(vbox, "Bloom", Settings.fx_bloom, 0.0, 0.6, 0.01, func(v):
		Settings.fx_bloom = v
		_reapply())
	_slider(vbox, "Aberration", Settings.fx_aberration, 0.0, 5.0, 0.1, func(v):
		Settings.fx_aberration = v
		_reapply())
	_slider(vbox, "Vignette", Settings.fx_vignette, 0.0, 1.0, 0.01, func(v):
		Settings.fx_vignette = v
		_reapply())
	_slider(vbox, "Grain", Settings.fx_grain, 0.0, 0.08, 0.002, func(v):
		Settings.fx_grain = v
		_reapply())
	_slider(vbox, "Saturation", Settings.fx_saturation, 0.0, 2.0, 0.01, func(v):
		Settings.fx_saturation = v
		_reapply())
	_slider(vbox, "Brightness", Settings.fx_brightness, -0.25, 0.25, 0.01, func(v):
		Settings.fx_brightness = v
		_reapply())
	_slider(vbox, "Lens bend", Settings.fx_lens_distortion, -0.35, 0.35, 0.01, func(v):
		Settings.fx_lens_distortion = v
		_reapply())

	vbox = _rows(_play, "Player feel")
	_slider(vbox, "Grid distortion", Settings.player_distortion, 4.0, 35.0, 0.5, func(v):
		Settings.player_distortion = v)

	if Evolve.runs > 0 or Evolve.has_other():
		_evolve_rows(_rows(_play, "Evolve"))

	vbox = _rows(_play, "Enemy testing")
	_toggle(vbox, "Basic (green)", Settings.enemy_basic_enabled, func(on):
		Settings.enemy_basic_enabled = on)
	_toggle(vbox, "Wave", Settings.enemy_wave_enabled, func(on):
		Settings.enemy_wave_enabled = on)
	_toggle(vbox, "Smart", Settings.enemy_smart_enabled, func(on):
		Settings.enemy_smart_enabled = on)
	_toggle(vbox, "Boss: Prism Warden", Settings.enemy_boss_enabled, func(on):
		Settings.enemy_boss_enabled = on)

	vbox = _rows(_play, "Debug")
	_toggle(vbox, "God mode", Settings.god_mode, func(on): Settings.god_mode = on)

	_back = Look.pill("Back", "home", _on_back, true)
	# On its own layer, so it frosts the cards that scroll beneath it.
	var front := CanvasLayer.new()
	front.layer = 6
	add_child(front)
	front.add_child(_back)
	_layout()
	ScreenLayout.changed.connect(_layout)

	_preview = AudioStreamPlayer.new()
	_preview.stream = load("res://art/venus.wav")
	_preview.volume_db = Settings.music_db()
	add_child(_preview)
	_preview.play()

## Play Evolve from its first run and come back again. Nothing is thrown away, so
## there is nothing to confirm.
func _evolve_rows(rows: VBoxContainer) -> void:
	var text := "Play Evolve again from the very first run. What you have now is kept, and you can bring it back here."
	if Evolve.has_other():
		var aside := Evolve.other()
		text = "Playing now: %s.\nPut aside: %s." % [_progress(Evolve.runs, Evolve.best_score), _progress(aside.runs, aside.best_score)]
	var say := Look.label(text, 32, Look.SOFT, 700, HORIZONTAL_ALIGNMENT_LEFT)
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	say.custom_minimum_size = Vector2(0, 126)
	say.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var change := Look.pill("Switch back" if Evolve.has_other() else "Start over", "restart", func():
		if Evolve.trade():
			Settings.buzz(25)
		for c in rows.get_children().slice(1):
			c.queue_free()
		_evolve_rows.call_deferred(rows))
	change.custom_minimum_size = Vector2(0, 112)
	var again := Look.pill("Play the opening", "play", func():
		Settings.save_settings()
		Evolve.taught = false
		Evolve.launch())
	again.custom_minimum_size = Vector2(0, 112)
	rows.add_child(again)
	rows.add_child(say)
	rows.add_child(change)

func _progress(runs: int, best: int) -> String:
	return "a fresh start" if runs == 0 else "%d run%s, best %s" % [runs, "" if runs == 1 else "s", Look.commas(best)]

func _column(layer: CanvasLayer) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, EDGE if side != "bottom" else 220)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 34)
	margin.add_child(col)
	scroll.add_child(margin)
	layer.add_child(scroll)
	return scroll

func _group() -> VBoxContainer:
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 34)
	return g

## A frosted card with a small heading, added to a group; rows go in the result.
func _rows(group: VBoxContainer, heading: String) -> VBoxContainer:
	var card := MarginContainer.new()
	for side in ["left", "right"]:
		card.add_theme_constant_override("margin_" + side, 44)
	card.add_theme_constant_override("margin_top", 34)
	card.add_theme_constant_override("margin_bottom", 38)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	card.add_child(rows)
	var glass := Glass.frost(Look.CARD)
	card.add_child(glass)
	# The container would squeeze the glass inside the margins with the rows.
	card.sort_children.connect(func(): ScreenLayout.place(glass, Rect2(Vector2.ZERO, card.size).grow(Glass.PAD)))
	rows.add_child(Look.label(heading, 42, Look.BLUE.lightened(0.55), 700, HORIZONTAL_ALIGNMENT_LEFT))
	group.add_child(card)
	return rows

## One scrolling column on an upright screen, two side by side when sideways
## (one each side of the iPhone Duo's crease). Back stays in reach below them.
func _layout() -> void:
	const BACK := 124.0
	const HEAD := 130.0
	var sideways: bool = ScreenLayout.view.x > ScreenLayout.view.y
	_scroll_b.visible = sideways
	var a := _scroll_a.get_child(0).get_child(0)
	var b := _scroll_b.get_child(0).get_child(0)
	for g: Control in [_audio, _fx, _play]:
		if g.get_parent():
			g.get_parent().remove_child(g)
	a.add_child(_audio)
	(b if sideways else a).add_child(_fx)
	a.add_child(_play)
	var left: Rect2
	var right: Rect2
	if sideways:
		var side := 14.0 if ScreenLayout.is_closed else 34.0
		left = ScreenLayout.info.grow_individual(-side, -24, -10, -10)
		right = ScreenLayout.actions.grow_individual(-10, -24, -side, -20)
	else:
		var r: Rect2 = ScreenLayout.safe.grow_individual(0, -24, 0, -20)
		if ScreenLayout.is_closed:   # the whole width, starting just under the camera
			r = Rect2(0.0, maxf(24.0, ScreenLayout.lens.end.y - HEAD), ScreenLayout.view.x, 0.0)
			r.size.y = ScreenLayout.safe.end.y - 20.0 - r.position.y
		var w := minf(r.size.x - 68.0, 1200.0)
		left = Rect2(r.get_center().x - w * 0.5, r.position.y, w, r.size.y)
		right = Rect2(left.position.x, r.position.y, w, r.size.y)
	ScreenLayout.place(_heading, Rect2(left.position + Vector2(44, 0), Vector2(left.size.x - 44.0, HEAD)))
	# The cards run on under Back to the edge of the glass, with room at the end
	# to scroll the last one clear.
	var below: float = ScreenLayout.view.y - left.end.y
	ScreenLayout.place(_scroll_a, left.grow_individual(EDGE, -HEAD, EDGE, below))
	ScreenLayout.place(_scroll_b, right.grow_individual(EDGE, 0, EDGE, ScreenLayout.view.y - right.end.y))
	var bw := minf(right.size.x, 640.0)
	ScreenLayout.place(_back, Rect2(right.get_center().x - bw * 0.5, right.end.y - BACK, bw, BACK))

## What the screen makes of the slider right now. It can change at any moment, as
## the phone's own brightness does.
func _say_hdr() -> void:
	var state := HdrOutput.state()
	_hdr.editable = state != HdrOutput.State.NONE
	_hdr.get_parent().modulate.a = 1.0 if _hdr.editable else 0.45
	match state:
		HdrOutput.State.NONE:
			_hdr_note.text = "This screen has no HDR, so the picture is fitted to it."
		HdrOutput.State.OFF:
			_hdr_note.text = "Off. Highlights stop at normal white."
		HdrOutput.State.HELD:
			_hdr_note.text = "The phone gives no extra light now. Lower its brightness or turn off Low Power Mode."
		HdrOutput.State.ON:
			_hdr_note.text = "On. Shots and sparks can shine %.1f times as bright as white." % HdrOutput.peak

func _process(_delta: float) -> void:
	_say_hdr()

## Re-push post-FX into the live demo so slider changes show immediately.
func _reapply() -> void:
	if _demo and _demo.has_method("_apply_post_fx"):
		_demo._apply_post_fx()

func _slider(parent: Node, name: String, value: float, lo: float, hi: float, step: float, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var lbl := Look.label(name, 40, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.custom_minimum_size = Vector2(300, 0)
	row.add_child(lbl)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 92)
	s.add_theme_stylebox_override("slider", _track(Color(1, 1, 1, 0.30)))
	s.add_theme_stylebox_override("grabber_area", _track(Look.TUBE_PINK))
	s.add_theme_stylebox_override("grabber_area_highlight", _track(Look.TUBE_PINK))
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(state, _knob())
	var val := Look.label("%.2f" % value, 34, Look.SOFT, 700, HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size = Vector2(88, 0)
	s.value_changed.connect(func(v):
		val.text = "%.2f" % v
		on_change.call(v))
	row.add_child(s)
	row.add_child(val)
	parent.add_child(row)
	return s

func _toggle(parent: Node, name: String, value: bool, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var lbl := Look.label(name, 40, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var chk := Button.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		chk.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	chk.toggle_mode = true
	chk.custom_minimum_size = Vector2(SWITCH.x, 92)
	chk.button_pressed = value
	# Drawn flat: it already sits on glass.
	chk.draw.connect(_draw_switch.bind(chk))
	chk.toggled.connect(func(on):
		chk.queue_redraw()
		on_change.call(on))
	row.add_child(chk)
	parent.add_child(row)

func _draw_switch(b: Button) -> void:
	var on := b.button_pressed
	var body := _track(Look.TUBE_PINK if on else Color(1, 1, 1, 0.28))
	var r := Rect2((b.size - SWITCH) * 0.5, SWITCH)
	body.draw(b.get_canvas_item(), r)
	var x := r.end.x - r.size.y * 0.5 if on else r.position.x + r.size.y * 0.5
	b.draw_circle(Vector2(x, r.get_center().y), 29.0, Look.INK, true, -1.0, true)

func _track(color: Color) -> StyleBoxFlat:
	var t := StyleBoxFlat.new()
	t.bg_color = color
	t.set_corner_radius_all(40)
	t.corner_detail = 12
	t.content_margin_top = 7
	t.content_margin_bottom = 7
	return t

static var _knob_art: ImageTexture
static func _knob() -> Texture2D:
	if _knob_art == null:
		var img := Look.dot().get_image()
		img.resize(48, 48, Image.INTERPOLATE_LANCZOS)
		_knob_art = ImageTexture.create_from_image(img)
	return _knob_art

func _on_back() -> void:
	Settings.save_settings()
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/TitleScreen.tscn")
