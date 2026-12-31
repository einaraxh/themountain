extends SubViewport
## One molded tray, lit in an isolated 3D viewport. Orthographic projection keeps the
## cell edges aligned with the square click targets drawn over the tray.

const Finish := preload("res://scripts/pack_prototype/pack_finish.gd")

const RIM := Color("#9b9186")
const BEVEL := Color("#aba196")
const WELL := Color("#6f6961")

var _columns: int
var _rows: int


func _init(columns: int, rows: int, pixels: Vector2i) -> void:
	_columns = columns
	_rows = rows
	size = pixels * 2
	own_world_3d = true
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_ONCE


func _ready() -> void:
	var tray := MeshInstance3D.new()
	tray.set_meta(&"no_look", true)
	tray.mesh = _mold()
	add_child(tray)

	var lighting := Environment.new()
	lighting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.ambient_light_color = Color("#fff3e3")
	lighting.ambient_light_energy = 0.54

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _rows
	camera.position = Vector3(_columns * 0.5, _rows * 0.5, 6)
	camera.environment = lighting
	add_child(camera)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -41, 0)
	light.light_color = Color("#fff1da")
	light.light_energy = 0.70
	add_child(light)


func _mold() -> ArrayMesh:
	var metal := _surface(Finish.STEEL, 0.76)
	var lining := _surface(Finish.HIDE, 1.0)
	for row in _rows:
		for column in _columns:
			var center := Vector3(column + 0.5, row + 0.5, 0)
			var edge := _square(center, 0.5)
			var lip := _square(center, 0.472)
			var bottom := _square(center + Vector3(0, 0, -0.054), 0.415)
			for i in 4:
				var next := (i + 1) % 4
				_quad(metal, edge[i], edge[next], lip[next], lip[i], RIM, 0.29)
				_quad(metal, lip[i], lip[next], bottom[next], bottom[i], BEVEL, 0.29)
			_quad(lining, bottom[0], bottom[1], bottom[2], bottom[3], WELL, 0.49)
	return lining.commit(metal.commit())


func _surface(texture: Texture2D, roughness: float) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	surface.set_material(material)
	return surface


func _square(center: Vector3, half: float) -> PackedVector3Array:
	return PackedVector3Array([
		center + Vector3(-half, -half, 0), center + Vector3(half, -half, 0),
		center + Vector3(half, half, 0), center + Vector3(-half, half, 0),
	])


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, tile_scale: float) -> void:
	var normal := (b - a).cross(c - a).normalized()
	for vertex: Vector3 in [a, c, b, a, d, c]:
		surface.set_normal(normal)
		surface.set_uv(Vector2(vertex.x, -vertex.y) * tile_scale)
		surface.set_color(color)
		surface.add_vertex(vertex)
