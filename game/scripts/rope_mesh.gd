class_name RopeMesh
extends RefCounted
## Turns a line of points into a low-poly tube.

static func tube(points: PackedVector3Array, radius: float, sides := 5) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.size() < 2:
		return mesh
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in points.size():
		var along := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		along = along.normalized() if along.length() > 0.0001 else Vector3.DOWN
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var over := side.cross(along)
		for k in sides:
			var a := TAU * k / sides
			var n := side * cos(a) + over * sin(a)
			verts.append(points[i] + n * radius)
			normals.append(n)
			if i > 0:
				var here := i * sides + k
				var next := i * sides + (k + 1) % sides
				indices.append_array([here, here - sides, next, next, here - sides, next - sides])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func material(color: Color, see_through := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if see_through:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
