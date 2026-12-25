class_name Arena
## The size and shape of the playing field, in one place.
##
## The field is only a little bigger than the screen, so nearly all of it can be
## seen at once. It takes the shape of the screen the run starts on: tall on an
## upright phone, wide on a sideways one. Its area never changes, so a run is
## equally roomy however the phone is held. A phone opened or turned in the
## middle of a run keeps the field it started with, and the camera follows more.

const AREA := 4.5e6
## The grid draws a line every 80 units, so walls land on a line.
const SNAP := 40.0
## How far inside the wall the ship and the enemies stop.
const MARGIN := 52.0

static var half := Vector2(720.0, 1560.0)

static func fit(view: Vector2) -> void:
	var aspect := clampf(view.x / view.y, 0.45, 2.2)
	var height := sqrt(AREA / aspect)
	half = (Vector2(height * aspect, height) * 0.5).snappedf(SNAP)

## Half of the area things may move in.
static func inner() -> Vector2:
	return half - Vector2(MARGIN, MARGIN)

static func keep_in(p: Vector2) -> Vector2:
	return p.clamp(-inner(), inner())
