extends Camera2D
## Unity parity camera: follows the player at 0.8x so the arena moves around
## them.
##
## The arena is taller than it is wide, so a sideways or opened iPhone Duo would
## show past its walls. The camera zooms until the arena fills the safe area,
## and lets the view run past the walls only underneath the camera column and
## the home indicator, so the walls themselves are never hidden there.

@export var arena_half: Vector2 = Vector2(950.0, 1750.0)
@export var follow_factor: float = 0.8
@export var follow_lerp: float = 8.0
## Most arena on screen at once, in square units. A tall iPhone shows about 2.5
## million; the opened Duo upright shows this much, at a slightly larger scale.
@export var max_view_area: float = 3.6e6

## Offset from the view's centre to the safe area's centre, in world units.
var _bias := Vector2.ZERO

func _ready() -> void:
	position = Vector2.ZERO
	position_smoothing_enabled = false
	ScreenLayout.changed.connect(_fit)
	_fit()

func _fit() -> void:
	var view: Vector2 = ScreenLayout.view
	var safe: Rect2 = ScreenLayout.safe
	var z := maxf(1.0, sqrt(view.x * view.y / max_view_area))
	z = maxf(z, maxf(safe.size.x / (arena_half.x * 2.0), safe.size.y / (arena_half.y * 2.0)))
	zoom = Vector2(z, z)
	var before := safe.position / z
	var after := (view - safe.end) / z
	limit_left = floori(-arena_half.x - before.x)
	limit_top = floori(-arena_half.y - before.y)
	limit_right = ceili(arena_half.x + after.x)
	limit_bottom = ceili(arena_half.y + after.y)
	_bias = (after - before) * 0.5

func _process(delta: float) -> void:
	var player := Player.instance
	if player == null:
		return
	var target := player.global_position * follow_factor + _bias
	global_position = global_position.lerp(target, 1.0 - exp(-follow_lerp * delta))
