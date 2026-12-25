extends Foe
## One of the Loom's five knots. The Loom moves it.

func _ready() -> void:
	super()
	remove_from_group("herd")
	add_to_group("bosses")   # nothing drags or freezes it
	set_meta("r", 46.0)
