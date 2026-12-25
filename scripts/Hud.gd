extends Control
class_name Hud
## In-game display: score, multiplier, level and progress on frosted pills, and
## the result when a run ends. Everything stays inside the safe area; results go
## in the info half so they never sit on the iPhone Duo's crease.
##
## The pause button lives here too, so all the glass on screen during play is on
## one layer and the engine copies the screen for it only once a frame.

var pause_button: Button
var _score: Label
var _mult: Label
var _level: Label
var _fps: Label
var _version: Label
var _pill: Control
var _chip: Control
var _badge: Control
var _bar: Control
var _flash: Label
var _over: Control
var _over_title: Label
var _over_score: Label
var _over_best: Label
var _ratio := 0.0
var _fps_time := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_pill = Look.box(Glass.frost(60.0, Glass.between(Look.TUBE_PINK, Look.TUBE_VIOLET)))
	add_child(_pill)
	_score = Look.label("0", 60, Look.INK, 700, HORIZONTAL_ALIGNMENT_LEFT)
	_pill.add_child(_score)
	_chip = Look.box(Glass.solid(40.0, Color("e0218c"), Color("7a22e8"), Color(1.0, 0.72, 0.95, 0.9), 0.5, 0.3))
	_pill.add_child(_chip)
	_mult = Look.label("x1", 38)
	_chip.add_child(_mult)
	Look.fill(_mult)

	_badge = Look.box(Glass.frost(60.0, Glass.between(Look.TUBE_VIOLET, Look.TUBE_BLUE)))
	add_child(_badge)
	_level = Look.label("Level 0", 40)
	_badge.add_child(_level)
	Look.fill(_level)

	pause_button = Look.button(Glass.frost(80.0, Glass.between(Look.TUBE_BLUE, Look.TUBE_BLUE)), func(): pass)
	add_child(pause_button)
	var bars := Look.icon("pause")
	pause_button.add_child(bars)
	Look.fill(bars, 12.0)

	_bar = Look.box(Glass.frost(20.0, {"blur": 14.0, "rim_w": 3.0, "wash": 0.15}))
	_bar.draw.connect(_draw_bar)
	add_child(_bar)

	_fps = Look.label("FPS  --", 26, Color(Look.BLUE, 0.95), 700, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_fps)
	_version = Look.label("v%s" % ProjectSettings.get_setting("application/config/version"), 26, Color(Look.SOFT, 0.7), 700, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(_version)

	_flash = Look.label("", 52, Look.BLUE.lightened(0.45))
	_flash.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.16, 0.85))
	_flash.add_theme_constant_override("outline_size", 14)
	_flash.modulate.a = 0.0
	add_child(_flash)

	_over = Look.box(Glass.frost(Look.PANEL))
	_over.visible = false
	add_child(_over)
	_over_title = Look.label("Game over", 64, Look.SOFT)
	_over_score = Look.label("0", 128)
	_over_best = Look.label("", 46)
	for l: Label in [_over_title, _over_score, _over_best]:
		_over.add_child(l)

	GameSession.score_changed.connect(_on_score)
	GameSession.exp_changed.connect(_on_exp)
	ScreenLayout.changed.connect(_layout)
	_on_score(GameSession.current_score, GameSession.multiplier)

## Evolve shows its progress in its own way and does without the level's number.
func plain(on: bool) -> void:
	_badge.visible = not on

## Everything but the pause button, for a run that starts with an empty screen.
func parts() -> Array:
	return [_pill, _badge, _bar, _fps, _version]

func _process(delta: float) -> void:
	# Four times a second: legible on the phone, next to no redrawing.
	_fps_time += delta
	if _fps_time >= 0.25:
		_fps_time = 0.0
		_fps.text = "FPS  %d" % Engine.get_frames_per_second()

func _on_score(score: int, mult: int) -> void:
	var resize := _score.text.length() != Look.commas(score).length()
	_score.text = Look.commas(score)
	_mult.text = "x%d" % mult
	if resize or _pill.size.x < 1.0:
		_layout()

func _on_exp(current: int, required: int, level: int) -> void:
	_ratio = clampf(float(current) / maxf(required, 1.0), 0.0, 1.0)
	_level.text = "Level %d" % level
	_bar.queue_redraw()

## A few words under the top row that come and go without stopping the game.
func flash(words: String) -> void:
	_flash.text = words
	var t := _flash.create_tween()
	t.tween_property(_flash, "modulate:a", 1.0, 0.1)
	t.tween_interval(1.1)
	t.tween_property(_flash, "modulate:a", 0.0, 0.35)

func show_result(score: int, best: int) -> void:
	_over_score.text = Look.commas(score)
	var record := score >= best
	_over_best.text = "New best!" if record else "Best  %s" % Look.commas(best)
	_over_best.add_theme_color_override("font_color", Look.AMBER.lightened(0.35) if record else Look.SOFT)
	_over.visible = true
	_over.pivot_offset = _over.size * 0.5
	_over.scale = Vector2(0.9, 0.9)
	create_tween().tween_property(_over, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Top corner of the safe area, clear of the Dynamic Island and the status column.
static func button_rect() -> Rect2:
	var view: Vector2 = ScreenLayout.view
	var safe: Rect2 = ScreenLayout.safe
	var top := maxf(34.0, safe.position.y + 18.0)
	var right := view.x - maxf(38.0, view.x - safe.end.x + 18.0)
	return Rect2(right - 112.0, top, 112.0, 108.0)

func _layout() -> void:
	var safe: Rect2 = ScreenLayout.safe
	var b := button_rect()
	# Wide enough for the widest digits, so the pill keeps still while scoring.
	var digits := "0".repeat(_score.text.length() - _score.text.count(",")) + ",".repeat(_score.text.count(","))
	var w := Look.font().get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x + 6.0
	ScreenLayout.place(pause_button, b)
	ScreenLayout.place(_pill, Rect2(safe.position.x + 34.0, b.position.y, w + 190.0, b.size.y))
	ScreenLayout.place(_score, Rect2(42.0, 0.0, w, b.size.y))
	ScreenLayout.place(_chip, Rect2(w + 62.0, 17.0, 110.0, b.size.y - 34.0))
	ScreenLayout.place(_badge, Rect2(b.position.x - 238.0, b.position.y, 214.0, b.size.y))
	ScreenLayout.place(_bar, Rect2(safe.position.x + 34.0, safe.end.y - 44.0, safe.size.x - 68.0, 24.0))
	ScreenLayout.place(_fps, Rect2(safe.position.x + 40.0, safe.end.y - 92.0, 190.0, 40.0))
	ScreenLayout.place(_version, Rect2(safe.end.x - 230.0, safe.end.y - 92.0, 190.0, 40.0))
	ScreenLayout.place(_flash, Rect2(ScreenLayout.info.position.x, maxf(b.end.y + 40.0, ScreenLayout.info.position.y), ScreenLayout.info.size.x, 80.0))
	var over: Rect2 = ScreenLayout.centered(ScreenLayout.info, Vector2(720.0, 440.0))
	ScreenLayout.place(_over, over)
	ScreenLayout.place(_over_title, Rect2(0.0, 44.0, over.size.x, 84.0))
	ScreenLayout.place(_over_score, Rect2(0.0, 134.0, over.size.x, 160.0))
	ScreenLayout.place(_over_best, Rect2(0.0, 312.0, over.size.x, 64.0))

func _draw_bar() -> void:
	if _ratio <= 0.0:
		return
	const STEPS := 24
	var y := _bar.size.y * 0.5
	var w := maxf((_bar.size.x - 24.0) * _ratio, 1.0)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in STEPS + 1:
		pts.append(Vector2(12.0 + w * i / STEPS, y))
		var t := pts[i].x / _bar.size.x
		cols.append(Look.TUBE_PINK.lerp(Look.TUBE_VIOLET, t * 2.0) if t < 0.5 else Look.TUBE_VIOLET.lerp(Look.TUBE_BLUE, t * 2.0 - 1.0))
	_bar.draw_circle(pts[0], 6.5, cols[0], true, -1.0, true)
	_bar.draw_polyline_colors(pts, cols, 13.0)
	# A hot thread along the middle, hottest at the end that is growing.
	var core := PackedColorArray()
	for i in STEPS + 1:
		core.append(Color(1.0, 0.92, 1.0, lerpf(0.15, 0.95, pow(float(i) / STEPS, 3.0))))
	_bar.draw_polyline_colors(pts, core, 5.0)
	for k: Array in [[15.0, 0.25], [10.0, 0.6], [6.5, 1.0]]:
		_bar.draw_circle(pts[STEPS], k[0], Color(cols[STEPS].lightened(k[1] * 0.85), k[1]), true, -1.0, true)
