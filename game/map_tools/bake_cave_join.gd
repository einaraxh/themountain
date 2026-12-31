extends RefCounted
## Cut the hollow from both the render mesh and its collision during the terrain bake.

var _cave: CaveMap
var _into_cave: Transform3D
var _into_mouth: Transform3D
var _bounds: AABB
var _distances := {}


func _init(cave: CaveMap) -> void:
	_cave = cave
	_into_cave = cave.transform.affine_inverse()
	_into_mouth = cave.shape.into_mouth
	var skin_mesh: MeshInstance3D = cave.skin_body.get_child(0)
	_bounds = skin_mesh.get_aabb().grow(3.0)


## Carry the mouth landing across the small cut in front of the wall.
func add_threshold(map: PlatformMap) -> void:
	const WIDTH := 4.5
	var face := _cave.face().transform
	var rows: Array[PackedVector3Array] = []
	for reach: float in [-0.75, 1.4, 3.0]:
		var row := PackedVector3Array()
		for column in 7:
			var x := lerpf(-WIDTH, WIDTH, column / 6.0)
			var point := face * Vector3(x, 0.02, reach)
			if reach > 0.0:
				# Meet the yard before its cut edge so the dwarf can walk out uphill.
				var at := _cave.transform * (face * Vector3(x, 0.0, maxf(reach, 2.0)))
				point.y += clampf(map.ground(at.x, at.z) - at.y, -0.35, 0.8)
			row.append(point)
		rows.append(row)
	var part := CavePart.new()
	part.color = CavePart.FLOOR
	part.sheet(rows, Vector3.UP)
	var body := StaticBody3D.new()
	body.name = "EntranceThreshold"
	body.add_to_group(&"walkable", true)
	body.add_to_group(&"no_climb", true)
	body.add_to_group(&"cave_floor", true)
	var mesh := MeshInstance3D.new()
	mesh.mesh = part.mesh()
	mesh.material_override = _cave.paint
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	collision.shape = mesh.mesh.create_trimesh_shape()
	body.add_child(collision)
	_cave.add_child(body)


func cut(mesh: ArrayMesh, to_map: Transform3D) -> ArrayMesh:
	if mesh.get_surface_count() != 1:
		return mesh
	var into_cave := _into_cave * to_map
	if not _bounds.intersects(into_cave * mesh.get_aabb()):
		return mesh
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if vertices.is_empty() or normals.is_empty() or colors.is_empty() or arrays[Mesh.ARRAY_INDEX] != null:
		return mesh

	var points := PackedVector3Array()
	var directions := PackedVector3Array()
	var paint := PackedColorArray()
	var lines := PackedVector2Array()
	const LINE := [Vector2.RIGHT, Vector2.DOWN, Vector2.ZERO]
	for i in range(0, vertices.size(), 3):
		var distances := Vector3(
			_distance(into_cave * vertices[i]),
			_distance(into_cave * vertices[i + 1]),
			_distance(into_cave * vertices[i + 2]))
		if distances.x >= 0.0 and distances.y >= 0.0 and distances.z >= 0.0:
			points.append_array(vertices.slice(i, i + 3))
			directions.append_array(normals.slice(i, i + 3))
			paint.append_array(colors.slice(i, i + 3))
			lines.append_array(LINE)
			continue
		if distances.x < 0.0 and distances.y < 0.0 and distances.z < 0.0:
			continue
		var polygon: Array[Vector3] = []
		for edge in 3:
			var next := (edge + 1) % 3
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[edge] = 1.0
			b[next] = 1.0
			if distances[edge] >= 0.0:
				polygon.append(a)
			if (distances[edge] >= 0.0) != (distances[next] >= 0.0):
				polygon.append(a.lerp(b, distances[edge] / (distances[edge] - distances[next])))
		for j in range(1, polygon.size() - 1):
			var corner := 0
			for weights: Vector3 in [polygon[0], polygon[j], polygon[j + 1]]:
				points.append(vertices[i] * weights.x + vertices[i + 1] * weights.y + vertices[i + 2] * weights.z)
				directions.append((normals[i] * weights.x + normals[i + 1] * weights.y + normals[i + 2] * weights.z).normalized())
				paint.append(colors[i] * weights.x + colors[i + 1] * weights.y + colors[i + 2] * weights.z)
				lines.append(LINE[corner])
				corner += 1
	if points == vertices:
		return mesh
	var result := ArrayMesh.new()
	if not points.is_empty():
		arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = directions
		arrays[Mesh.ARRAY_COLOR] = paint
		arrays[Mesh.ARRAY_TEX_UV] = lines
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(0, mesh.surface_get_material(0))
	return result


func _distance(point: Vector3) -> float:
	if not _bounds.has_point(point):
		return 4.0
	var key := point.snapped(Vector3.ONE * 0.001)
	if not _distances.has(key):
		var mouth := _into_mouth * point
		var distance := _cave.shape.around(point).distance(point)
		# End the cut at the entrance. A small overlap seats the skin against the terrain.
		_distances[key] = maxf(distance + 0.12, mouth.z - 1.5)
	return _distances[key]
