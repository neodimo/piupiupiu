extends Resource
class_name Ramp
## Every number that shapes how a run builds up, in one place. `EnemySpawner`
## plays it; a game mode with its own pace hands the spawner its own Ramp:
##
##     var r := Ramp.new()
##     r.crowd = [Vector2(0, 5), Vector2(120, 30)]
##     spawner.ramp = r            # before the run starts
##
## A run is a string of waves. Each has a build-up, when enemies trickle in one
## by one; a peak, when set pieces arrive on top of them; and a breather, when
## nothing new comes until the field has thinned out.
##
## A curve is a list of (seconds, value) points, joined by straight lines. Past
## the last point it keeps climbing at `beyond` per minute, so there is no ceiling.

## The set pieces a peak can be made of. See EnemySpawner for what each does.
enum Piece { SWARM, PINCER, CORNERS, ROW, CROSS, COMB, PACK, HUNT, RING }

## How many enemies the build-up keeps on the field.
@export var crowd: Array[Vector2] = [Vector2(0, 8), Vector2(20, 14), Vector2(45, 21), Vector2(90, 34), Vector2(150, 52), Vector2(240, 82)]
@export var crowd_beyond: float = 22.0
## Most new enemies a second in the build-up, however fast they are shot.
@export var trickle: Array[Vector2] = [Vector2(0, 5.0), Vector2(30, 8.0), Vector2(90, 13.0), Vector2(180, 21.0), Vector2(300, 34.0)]
@export var trickle_beyond: float = 8.0
## Size of the set pieces: 1 is the first swarm of six.
@export var size: Array[Vector2] = [Vector2(0, 1.15), Vector2(60, 1.6), Vector2(120, 2.3), Vector2(240, 4.0)]
@export var size_beyond: float = 1.0
## Set pieces in one peak.
@export var pieces: Array[Vector2] = [Vector2(0, 1), Vector2(55, 1), Vector2(70, 2), Vector2(130, 3), Vector2(210, 4)]
@export var pieces_beyond: float = 0.7
## How much faster than their own speed new enemies move.
@export var haste: Array[Vector2] = [Vector2(0, 0.9), Vector2(45, 1.0), Vector2(150, 1.08), Vector2(300, 1.25)]
@export var haste_beyond: float = 0.04
## How long an arrival glows before anything comes out: 1 is its own time.
@export var warn: Array[Vector2] = [Vector2(0, 1.7), Vector2(60, 1.0), Vector2(240, 0.8)]

## Seconds of build-up before a peak, and between the set pieces inside it.
@export var build: Array[Vector2] = [Vector2(0, 6.0), Vector2(60, 7.5), Vector2(150, 5.5), Vector2(300, 3.0)]
@export var stagger: Array[Vector2] = [Vector2(0, 2.4), Vector2(120, 1.7), Vector2(300, 1.1)]
## A breather lasts at least the first of these, and ends once the field is down to
## a share of the crowd or the second has gone. They shrink as the run goes on.
@export var breather_least: Array[Vector2] = [Vector2(0, 2.6), Vector2(120, 2.0), Vector2(300, 0.6)]
@export var breather_most: Array[Vector2] = [Vector2(0, 6.0), Vector2(120, 4.5), Vector2(300, 1.5)]
@export var breather_share: float = 0.55
## With this many times the crowd on the field the player is in trouble: nothing
## more trickles in, and the next peak holds off for up to `mercy` seconds.
@export var trouble: float = 1.8
@export var mercy: float = 5.0

## The first waves, in order: each shows one new thing. After these every peak is
## a fresh mix, never the same piece twice in a row.
@export var opening: Array[Piece] = [Piece.SWARM, Piece.ROW, Piece.PINCER, Piece.PACK, Piece.CROSS, Piece.RING]
## Seconds from which a piece may turn up in a mix.
@export var allowed_from: Dictionary = {Piece.SWARM: 0.0, Piece.ROW: 0.0, Piece.PINCER: 25.0, Piece.PACK: 40.0, Piece.CROSS: 50.0, Piece.RING: 60.0, Piece.CORNERS: 75.0, Piece.COMB: 90.0, Piece.HUNT: 105.0}
## Share of the trickle that is wave and smart enemies, once each has been shown.
@export var trickle_wave: float = 0.14
@export var trickle_smart: float = 0.10
## The boss takes the place of a peak at these intervals, in seconds.
@export var boss_every: float = 150.0
## However long a run lasts, new arrivals wait while this many are on the field.
@export var most_alive: int = 170

static func at(curve: Array[Vector2], t: float, beyond: float = 0.0) -> float:
	var last := curve[-1]
	if t >= last.x:
		return last.y + (t - last.x) / 60.0 * beyond
	for i in range(1, curve.size()):
		if t < curve[i].x:
			return lerpf(curve[i - 1].y, curve[i].y, inverse_lerp(curve[i - 1].x, curve[i].x, t))
	return last.y
