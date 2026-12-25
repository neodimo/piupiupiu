extends SceneTree
## Checks the rules of the Evolve mode and what it saves.
##
##   godot --headless --path . -s tools/evolve_check.gd        then once more with
##   PIU_RELAUNCH=1, which looks for what the first launch left behind.
##
## It writes to the user folder, so give it a HOME of its own.

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	root.add_child(load("res://tools/evolve_checks.gd").new())
