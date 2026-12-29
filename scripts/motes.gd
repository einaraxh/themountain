class_name Motes
extends MultiMeshInstance3D
## Snowflakes or dust in the air around the camera. The shader moves them.

const MOST_LAMPS := 8

@export_range(0, 6000) var amount := 1500
@export var color := Color.WHITE
@export_range(0.0, 1.0) var opacity := 0.9
## Metres across.
@export_range(0.005, 0.2) var size := 0.03
## Metres a second.
@export var drift := Vector3(0.4, -1.0, 0.2)
## How far each one wanders from its path, in metres.
@export_range(0.0, 2.0) var sway := 0.3
## The box of air around the camera that is filled.
@export var area := Vector3(24, 16, 24)
## Shows up only where lamps reach, in their colour.
@export var lit_by_lamps := false


func _ready() -> void:
	set_meta(&"no_look", true)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0) # Always in view.
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = amount
	var air := ShaderMaterial.new()
	air.shader = preload("res://shaders/motes.gdshader")
	for key: StringName in [&"color", &"opacity", &"size", &"drift", &"sway", &"area", &"lit_by_lamps"]:
		air.set_shader_parameter(key, get(key))
	if lit_by_lamps:
		_find_lamps(air)
	material_override = air


func _find_lamps(air: ShaderMaterial) -> void:
	var places := PackedVector4Array()
	var colors := PackedVector3Array()
	for lamp: OmniLight3D in get_parent().find_children("*", "OmniLight3D", true, false).slice(0, MOST_LAMPS):
		var at := lamp.global_position
		places.append(Vector4(at.x, at.y, at.z, lamp.omni_range))
		var tone := lamp.light_color.srgb_to_linear()
		colors.append(Vector3(tone.r, tone.g, tone.b))
	air.set_shader_parameter(&"lamp_count", places.size())
	places.resize(MOST_LAMPS)
	colors.resize(MOST_LAMPS)
	air.set_shader_parameter(&"lamps", places)
	air.set_shader_parameter(&"lamp_colors", colors)
