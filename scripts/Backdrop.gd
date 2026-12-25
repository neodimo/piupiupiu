extends CanvasLayer
class_name Backdrop
## Fills the screen behind the arena and drifts with the camera.

var _material := ShaderMaterial.new()
var _sheet := ColorRect.new()

func _ready() -> void:
	layer = -10
	var r := _sheet
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = preload("res://art/backdrop.gdshader")
	r.material = _material
	add_child(r)

func _process(_delta: float) -> void:
	# Anchors would follow the screen, and the arena is drawn past it.
	_sheet.size = Vector2((custom_viewport as SubViewport).size)
	_material.set_shader_parameter("view", ScreenLayout.view * Stage.over)
	var camera := get_viewport().get_camera_2d()
	if camera:
		_material.set_shader_parameter("cam", camera.get_screen_center_position())
