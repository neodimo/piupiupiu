extends SceneTree
## Plays Evolve runs by itself, as fast as the computer allows, and prints how
## they went. For balancing builds against each other.
##
##   godot --headless --fixed-fps 60 --path . -s tools/evolve_sim.gd
##
## Set PIU_WANT to what the pilot takes first, in order ("halo,comet,drones");
## anything else is taken as it comes. PIU_RUNS, PIU_DEPTH, PIU_LIMIT (seconds),
## PIU_OWNED ("guns:5,hull:2") and PIU_SEED do what they say.
## PIU_GIVE ("wake,wake,comet"), PIU_SECTOR and PIU_CLOCK start a run part way. PIU_ARCADE=1 plays
## Arcade instead. PIU_TRACE=1 prints a line every five seconds.
##
## The pilot sees a fifth of a second late and slips now and then, like a person.

func _initialize() -> void:
	_go.call_deferred()

## The pilot is loaded only now, because it names the game's own classes and they
## need the autoloads.
func _go() -> void:
	root.add_child(load("res://tools/evolve_pilot.gd").new())
