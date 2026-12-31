extends ModelLand
## The model viewer interface for a baked map made with map_tools/.

@export_multiline var words := ""
@export var names: Dictionary = {}
@export var starting_surface := 0.0
@export var cave_to_world := Transform3D.IDENTITY
@export var cave_bounds := AABB()

var _lined := true
var _terrain_paint: Array[ShaderMaterial] = []


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D"):
		if mesh.has_meta(&"loose_climb_foot"):
			add_child(LayerLooseRock.new(mesh, mesh.get_meta(&"loose_climb_foot")))
		var paint := mesh.material_override as ShaderMaterial
		if paint and paint.shader == preload("res://map_tools/platform.gdshader") and paint not in _terrain_paint:
			_terrain_paint.append(paint)
		for index in mesh.get_surface_override_material_count():
			paint = mesh.get_active_material(index) as ShaderMaterial
			if paint and paint.shader == preload("res://map_tools/platform.gdshader") and paint not in _terrain_paint:
				_terrain_paint.append(paint)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		KEY_K:
			$Marks.visible = not $Marks.visible
		KEY_H:
			_lined = not _lined
			for paint in _terrain_paint:
				paint.set_shader_parameter(&"lined", _lined)


func surface(_x: float, _z: float) -> float:
	# Shore only uses this for its initial model placement. Walking uses the baked collision.
	return starting_surface


func places() -> Dictionary:
	return names


func about() -> String:
	return words
