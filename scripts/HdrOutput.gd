extends Node
## How bright this screen may go (autoload). Ordinary white is 1.0. An HDR screen
## can show small things several times brighter than that, and how much more
## changes from moment to moment with the phone's own brightness: a lot in a dark
## room, next to nothing in full sun, nothing in Low Power Mode or on a screen
## without HDR.
##
## The result goes to the shaders as `hdr_peak`. Light in the arena and the logo
## use all of it. Words and icons take a fifth of it: beside shots four times as
## bright as white, plain white looks grey. The glass itself takes none.
##
## Desktop testing: PIU_HDR=4 pretends the screen has room for four times white.

## Times white at the top of the Settings slider. More only glares.
const MOST := 6.0
## How quickly the picture follows when the room for HDR changes, per second.
const EASE := 5.0

enum State { NONE, OFF, HELD, ON }

## What the screen can show right now.
var room := 1.0
## What the game uses of it.
var peak := 1.0

var _pretend := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_environment("PIU_HDR") and OS.get_name() != "iOS":
		_pretend = float(OS.get_environment("PIU_HDR"))
	apply()

## Ask the phone for HDR, or give it back when the player has turned it off.
func apply() -> void:
	var window := get_window()
	var want := Settings.fx_hdr > 0.0
	if want and not supported():
		return
	if window.hdr_output_requested != want:
		window.hdr_output_requested = want

func supported() -> bool:
	return _pretend > 0.0 or DisplayServer.window_is_hdr_output_supported()

## For the line under the slider in Settings.
func state() -> State:
	if not supported():
		return State.NONE
	if Settings.fx_hdr <= 0.0:
		return State.OFF
	return State.ON if room > 1.05 else State.HELD

func _process(delta: float) -> void:
	room = maxf(_pretend if _pretend > 0.0 else get_window().get_output_max_linear_value(), 1.0)
	var goal := minf(room, lerpf(1.0, MOST, Settings.fx_hdr))
	# Never above what the screen shows now, or it would cut highlights off flat.
	var next := minf(lerpf(peak, goal, 1.0 - exp(-EASE * delta)), room)
	if absf(next - goal) < 0.004:
		next = goal
	if next != peak:
		peak = next
		RenderingServer.global_shader_parameter_set("hdr_peak", peak)
