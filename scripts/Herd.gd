class_name Herd
## Keeps a chasing crowd from collapsing into one point, so it flows after the
## ship as a loose mass. Enemies in the "herd" group take part.

const CELL := 92.0

static var _frame := -1
static var _cells := {}

## Which way `e` is being nudged by the neighbours crowding it, 0 to about 1.
static func push(e: Node2D) -> Vector2:
	if _frame != Engine.get_physics_frames():
		_sort(e.get_tree())
	var at := e.global_position
	var home := Vector2i((at / CELL).floor())
	var out := Vector2.ZERO
	for y in range(home.y - 1, home.y + 2):
		for x in range(home.x - 1, home.x + 2):
			for other: Vector2 in _cells.get(Vector2i(x, y), []):
				var gap := at - other
				var d := gap.length()
				if d > 0.01 and d < CELL:
					out += gap / d * (1.0 - d / CELL)
	return out.limit_length(1.0)

static func _sort(tree: SceneTree) -> void:
	_frame = Engine.get_physics_frames()
	_cells.clear()
	for e: Node2D in tree.get_nodes_in_group("herd"):
		var at := e.global_position
		var cell := Vector2i((at / CELL).floor())
		if _cells.has(cell):
			_cells[cell].append(at)
		else:
			_cells[cell] = [at]
