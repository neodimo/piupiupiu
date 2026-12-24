extends CanvasLayer
class_name Backdrop
## Fills the screen behind the arena and drifts with the camera.

var _material := ShaderMaterial.new()

func _ready() -> void:
	layer = -10
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = preload("res://art/backdrop.gdshader")
	r.material = _material
	add_child(r)

func _process(_delta: float) -> void:
	_material.set_shader_parameter("view", ScreenLayout.view)
	var camera := get_viewport().get_camera_2d()
	if camera:
		_material.set_shader_parameter("cam", camera.get_screen_center_position())
