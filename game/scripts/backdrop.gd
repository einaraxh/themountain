class_name Backdrop
extends TextureRect
## A picture that fills the screen and is never quite still.

func _init(path: String) -> void:
	if ResourceLoader.exists(path):
		texture = load(path)
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_COVERED
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/backdrop.gdshader")
	material = paint


func _process(_delta: float) -> void:
	(material as ShaderMaterial).set_shader_parameter(&"area", size)
