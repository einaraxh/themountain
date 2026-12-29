class_name Sunbeam
extends MeshInstance3D
## A pale shaft of light under the hole in the roof, with snow drifting down in it.
## Only a see-through cone: the real light on the floor comes from the sun.

@export var top := Vector3(0, 32, 0.6)
@export var foot := Vector3(0, 0.1, -1.7)
@export var radius := 6.3
@export var color := Color(0.75, 0.87, 1.0, 0.3)
@export var snowflakes := 260


func _ready() -> void:
	set_meta(&"no_look", true)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	mesh = _shaft()
	var air := ShaderMaterial.new()
	air.shader = preload("res://shaders/sunbeam.gdshader")
	air.set_shader_parameter(&"color", color)
	material_override = air
	add_child(_snow())


func _shaft() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 32
	for i in sides:
		var a := Vector3(cos(i * TAU / sides), 0, sin(i * TAU / sides))
		var b := Vector3(cos((i + 1) * TAU / sides), 0, sin((i + 1) * TAU / sides))
		for corner: Array in [[top, a, 1.0], [top, b, 1.0], [foot, b, 0.25], [top, a, 1.0], [foot, b, 0.25], [foot, a, 0.25]]:
			tool.set_color(Color(1, 1, 1, corner[2]))
			tool.set_normal(corner[1])
			tool.add_vertex(corner[0] + corner[1] * radius)
	return tool.commit()


func _snow() -> CPUParticles3D:
	var snow := CPUParticles3D.new()
	var flake := BoxMesh.new()
	flake.size = Vector3.ONE * 0.05
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.85, 0.92, 1.0)
	snow.mesh = flake
	snow.material_override = white
	snow.position = top + Vector3.DOWN * 4.0
	snow.amount = snowflakes
	snow.lifetime = 18.0
	snow.preprocess = 18.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	snow.emission_sphere_radius = radius * 0.8
	snow.direction = Vector3.DOWN
	snow.spread = 8.0
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 1.4
	snow.initial_velocity_max = 2.0
	snow.visibility_aabb = AABB(Vector3(-15, -45, -15), Vector3(30, 60, 30))
	return snow
