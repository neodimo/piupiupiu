extends Camera2D
## Shows nearly the whole arena and glides with the ship by just enough to bring
## each wall into view as the ship reaches it.
##
## The view may run past the walls only underneath the camera column and the
## home indicator, so the safe area always shows arena up to the wall's glow.

## Most arena on screen at once, in square units. Every phone shows this much, so
## things are larger on a larger display.
const VIEW_AREA := 3.9e6
## How much room past the arena's edge the wall's line needs.
const WALL := 34.0

@export var follow_lerp: float = 18.0

## Camera travel for each unit the ship moves.
var follow := Vector2.ONE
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
	var edge := Arena.half + Vector2(WALL, WALL)
	var z := sqrt(view.x * view.y / VIEW_AREA)
	z = maxf(z, maxf(safe.size.x / (edge.x * 2.0), safe.size.y / (edge.y * 2.0)))
	zoom = Vector2(z, z)
	var before := safe.position / z
	var after := (view - safe.end) / z
	limit_left = floori(-edge.x - before.x)
	limit_top = floori(-edge.y - before.y)
	limit_right = ceili(edge.x + after.x)
	limit_bottom = ceili(edge.y + after.y)
	_bias = (after - before) * 0.5
	follow = ((edge - safe.size * 0.5 / z) / Arena.inner()).clampf(0.0, 1.0)

func _process(delta: float) -> void:
	var player := Player.instance
	if player == null:
		return
	var target := player.global_position * follow + _bias
	global_position = global_position.lerp(target, 1.0 - exp(-follow_lerp * delta))
