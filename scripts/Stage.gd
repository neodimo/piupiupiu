class_name Stage
extends Node
## Where the arena is drawn before the lens bends it.
##
## A lens that bends the picture outwards shows more at the edges than the screen
## holds. So the arena is drawn on a sheet that reaches past every edge of the
## screen, exactly as far as the lens can see (`over`), and the last pass
## (art/post_fx.gdshader) looks at that sheet. The middle stays as sharp as ever.
##
## The sheet shares the world of the main view, so nothing in the game has to know
## about it. The arena is on canvas layer bit 2, which the main view skips.
## Anything in it with `top_level` set needs that bit too (see `join`).
##
## A bigger sheet is more to draw. Its sharpness gives way before the frame rate
## does: at first where the lens is strong, and again if the phone falls behind.

const ARENA_BIT := 2
## The sheet has at most this many pixels for each one of the screen: at first,
## and at the least.
const BUDGET := 1.55
const LEAST := 0.75
## Below this many frames a second the sheet gets lighter.
const SLOW := 56.0

## How far the sheet reaches: 1 is the screen itself.
static var over := 1.0
## Kept from one scene to the next, so a phone that needed it stays quick.
static var budget := BUDGET
static var _settled := false

var view := SubViewport.new()
## The last pass, which has to know how far the sheet reaches.
var lens: ShaderMaterial
var _lens := 1.0
var _clock := -2.0   # the first seconds go to loading
var _frames := 0
var _before := 0.0
var _was := BUDGET

## Put a thing with `top_level` set in the arena's picture and nowhere else.
static func join(item: CanvasItem) -> void:
	item.visibility_layer = ARENA_BIT

func _init() -> void:
	view.use_hdr_2d = true
	view.own_world_3d = true   # for its own glow
	view.disable_3d = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.gui_disable_input = true
	view.handle_input_locally = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(view)
	view.world_2d = get_viewport().find_world_2d()
	get_viewport().canvas_cull_mask &= ~ARENA_BIT
	RenderingServer.frame_pre_draw.connect(_aim)
	_fit()

## How strongly the lens bends and splits colours: the furthest it can look.
func set_lens(bend: float, split: float) -> void:
	# The corner is the furthest. The numbers are those of post_fx.gdshader.
	var reach := 1.0 + 1.5 * maxf(bend, 0.0) + 0.0085 * split
	# In steps, so dragging a slider does not make a new sheet for every touch.
	_lens = 1.0 if reach <= 1.0 else 1.0 + ceilf((reach - 1.0) / 0.025) * 0.025
	_fit()

func _fit() -> void:
	over = _lens
	if lens:
		lens.set_shader_parameter("reach", Vector2(over, over))
	if not view.is_inside_tree():
		return
	var screen := Vector2(get_tree().root.size)
	var sharp := minf(1.0, sqrt(budget) / over)
	var want := Vector2i((screen * over * sharp * 0.5).ceil()) * 2
	if view.size != want and want.x > 0 and want.y > 0:
		view.size = want
		view.oversampling_override = _zoom()

## Sheet pixels for each viewport unit.
func _zoom() -> float:
	return view.size.x / (get_tree().root.get_visible_rect().size.x * over)

## Same place and same size as the main view would show, with more around it.
## Done just before drawing, when the camera has settled.
func _aim() -> void:
	if not is_inside_tree():
		return
	_fit()
	var root := get_tree().root
	var middle := root.get_visible_rect().size * 0.5
	view.canvas_transform = Transform2D(0.0, Vector2(view.size) * 0.5) \
		* Transform2D(0.0, Vector2.ONE * _zoom(), 0.0, Vector2.ZERO) \
		* Transform2D(0.0, -middle) * root.canvas_transform

## If the phone cannot keep up, draw the arena with fewer pixels. If that did not
## help, the time is going somewhere else, so give the sharpness back for good.
func _process(delta: float) -> void:
	if _settled or OS.get_name() != "iOS" and not OS.has_environment("PIU_ADAPT"):
		return
	if get_tree().paused:
		_clock = 0.0
		_frames = 0
		return
	_clock += delta
	if _clock <= 0.0:
		return
	_frames += 1
	if _clock < 2.0:
		return
	var rate := _frames / _clock
	_clock = 0.0
	_frames = 0
	if _before > 0.0:
		var helped := rate > _before * 1.05
		if not helped:
			budget = _was
			_settled = true
			return
	_before = 0.0
	if rate < SLOW and budget > LEAST:
		_before = rate
		_was = budget
		# Start from what is drawn now, which can be less than the budget allows.
		budget = maxf(minf(budget, over * over) * 0.8, LEAST)
