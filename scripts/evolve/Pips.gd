class_name Pips
extends Control
## A row of dots: how far something has come, without a word or a number. The one
## that a choice would add breathes.

var have := 0
var most := 5
## The dot being offered, or 0.
var adding := 0
var tint := Color.WHITE
var dot := 9.0
## Ask this each frame how many are lit, for dots that follow a scene.
var follow: Demo

static func of(lit: int, all: int, color: Color, radius := 9.0) -> Pips:
	var p := Pips.new()
	p.have = lit
	p.most = all
	p.tint = color
	p.dot = radius
	return p

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	if adding > 0:
		queue_redraw()

func wide() -> float:
	return most * dot * 3.0 - dot

func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for k in most:
		var p := Vector2(dot + k * dot * 3.0, size.y * 0.5)
		var on := k < have
		if k + 1 == adding:
			var beat := 0.5 + 0.5 * sin(t * 6.0)
			draw_circle(p, dot * (1.55 + 0.35 * beat), Color(tint, 0.30), true, -1.0, true)
			draw_circle(p, dot * 1.1, Color.WHITE if follow == null or follow.shown() >= adding else Color(1, 1, 1, 0.25), true, -1.0, true)
		else:
			draw_circle(p, dot, tint.lightened(0.35) if on else Color(1, 1, 1, 0.22), true, -1.0, true)
