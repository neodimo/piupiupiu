extends CanvasLayer
class_name PauseMenu
## In-game pause surface. This layer keeps processing while SceneTree is paused.

var _panel: Control
var _pause_button: Button
var _title: Label
var _list: VBoxContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 6
	_build_ui()
	_layout()
	ScreenLayout.changed.connect(_layout)
	ScreenLayout.display_switched.connect(_on_display_switched)
	# The title and settings screens run the game as a backdrop; it has nothing
	# to pause there.
	visible = not Main.demo_mode

func _build_ui() -> void:
	var pause_button := Button.new()
	pause_button.text = "Ⅱ"
	pause_button.tooltip_text = "Pause"
	pause_button.add_theme_font_size_override("font_size", 52)
	pause_button.pressed.connect(open_menu)
	add_child(pause_button)
	_pause_button = pause_button

	_panel = Control.new()
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.01, 0.04, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(shade)

	_title = Label.new()
	_title.text = "PAUSED"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 76)
	_panel.add_child(_title)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 28)
	_panel.add_child(_list)
	_button(_list, "RESUME", close_menu)
	_button(_list, "RESTART", _restart)
	_button(_list, "SETTINGS", _settings)
	_button(_list, "EXIT TO TITLE", _exit_to_title)

## Top corner of the safe area, clear of the Dynamic Island and the status column.
static func button_rect() -> Rect2:
	var view: Vector2 = ScreenLayout.view
	var safe: Rect2 = ScreenLayout.safe
	var top := maxf(34.0, safe.position.y + 18.0)
	var right := view.x - maxf(38.0, view.x - safe.end.x + 18.0)
	return Rect2(right - 112.0, top, 112.0, 108.0)

func _layout() -> void:
	const TITLE := 110.0
	const GAP := 28.0
	const BUTTONS := 112.0 * 4.0 + GAP * 3.0
	ScreenLayout.place(_pause_button, button_rect())
	if ScreenLayout.split:
		ScreenLayout.place(_title, ScreenLayout.centered(ScreenLayout.info, Vector2(520, TITLE)))
		ScreenLayout.place(_list, ScreenLayout.centered(ScreenLayout.actions, Vector2(520, BUTTONS)))
		return
	var all: Rect2 = ScreenLayout.centered(ScreenLayout.safe, Vector2(520, TITLE + GAP + BUTTONS))
	ScreenLayout.place(_title, Rect2(all.position, Vector2(all.size.x, TITLE)))
	ScreenLayout.place(_list, Rect2(all.position + Vector2(0, TITLE + GAP), Vector2(all.size.x, BUTTONS)))

## Opening or closing an iPhone Duo takes both hands off the controls, so a live
## run waits on the pause menu instead of carrying on without the player.
func _on_display_switched() -> void:
	if GameSession.is_running and not Main.demo_mode and not get_tree().paused:
		open_menu()

func _button(parent: VBoxContainer, caption: String, action: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(0, 112)
	b.add_theme_font_size_override("font_size", 42)
	b.pressed.connect(action)
	parent.add_child(b)

func open_menu() -> void:
	_panel.visible = true
	get_tree().paused = true

func close_menu() -> void:
	get_tree().paused = false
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
