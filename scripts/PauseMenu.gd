extends CanvasLayer
class_name PauseMenu
## In-game pause surface. This layer keeps processing while SceneTree is paused.

var _panel: ColorRect
var _plate: Control
var _title: Label
var _buttons: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 6
	_build_ui()
	_layout()
	ScreenLayout.changed.connect(_layout)
	ScreenLayout.display_switched.connect(_on_display_switched)

func _build_ui() -> void:
	_panel = ColorRect.new()
	_panel.color = Color.TRANSPARENT   # the arena itself goes dark, see Main.dim
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_plate = Look.box()
	_panel.add_child(_plate)
	_title = Look.label("Paused", Look.TITLE)
	_title.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.08, 0.85))
	_title.add_theme_constant_override("outline_size", 14)
	_plate.add_child(_title)
	Look.fill(_title)
	for item: Array in [["Resume", "play", close_menu], ["Restart", "restart", _restart], ["Settings", "gear", _settings], ["Exit to title", "home", _exit_to_title]]:
		var b := Look.pill(item[0], item[1], item[2], _buttons.is_empty())
		_panel.add_child(b)
		_buttons.append(b)

func _layout() -> void:
	const TITLE := 136.0
	const GAP := 26.0
	const WIDTH := 640.0
	const TALL := 132.0
	var count := _buttons.size()
	var body := TALL * count + GAP * (count - 1)
	# One column: the word sits right on top of its buttons, on the thumbs' side.
	var pane: Rect2 = ScreenLayout.actions if ScreenLayout.split else ScreenLayout.safe
	var all: Rect2 = ScreenLayout.centered(pane, Vector2(WIDTH, TITLE + body), 24.0)
	var head := Rect2(all.position, Vector2(all.size.x, TITLE))
	var list := Rect2(all.position + Vector2(0, TITLE), all.size - Vector2(0, TITLE))
	ScreenLayout.place(_plate, head)
	# A short pane (the folded Duo on its side) squeezes the buttons, not the gaps.
	var tall := (list.size.y - GAP * (count - 1)) / count
	for i in count:
		ScreenLayout.place(_buttons[i], Rect2(list.position + Vector2(0, i * (tall + GAP)), Vector2(list.size.x, tall)))

## Opening or closing an iPhone Duo takes both hands off the controls, so a live
## run waits on the pause menu instead of carrying on without the player.
func _on_display_switched() -> void:
	if GameSession.is_running and not Main.demo_mode and not get_tree().paused:
		open_menu()

func open_menu() -> void:
	_panel.visible = true
	Main.instance.dim(Look.DIM)
	get_tree().paused = true

func close_menu() -> void:
	get_tree().paused = false
	Main.instance.dim(0.0)
	_panel.visible = false

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _settings() -> void:
	get_tree().paused = false
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/Settings.tscn")

func _exit_to_title() -> void:
	get_tree().paused = false
	Main.demo_mode = false
	get_tree().change_scene_to_file("res://scenes/TitleScreen.tscn")
