@tool
class_name FacetBuilder
extends RefCounted
## Collects triangles and turns them into a flat-shaded, low-poly mesh.
## Faces that point up get the top colour, everything else the side colour.

const ROCK := Color(0.40, 0.48, 0.66)
const SNOW := Color(0.90, 0.93, 0.99)

var side_color := ROCK
var top_color := SNOW

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _rng := RandomNumberGenerator.new()


func _init(random_seed: int) -> void:
	_rng.seed = random_seed


## Adds a triangle. `outward` is any vector pointing roughly out of the rock,
## so callers never have to think about winding order.
func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-8:
		return
	if n.dot(outward) < 0.0:
		n = -n
		var swap := b
		b = c
		c = swap
	n = n.normalized()
	var color := (top_color if n.y > 0.7 else side_color) * _rng.randf_range(0.9, 1.06)
	color.a = 1.0
	for v: Vector3 in [a, b, c]:
		_verts.append(v)
		_normals.append(n)
		_colors.append(color)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	tri(a, b, c, outward)
	tri(a, c, d, outward)


## Adds a flat, convex piece just as it is, with its corners in the order of a triangle
## from a finished mesh.
func face(points: PackedVector3Array, normal: Vector3, color: Color) -> void:
	for i in range(1, points.size() - 1):
		if (points[i] - points[0]).cross(points[i + 1] - points[0]).length_squared() < 1e-9:
			continue
		for v: Vector3 in [points[0], points[i], points[i + 1]]:
			_verts.append(v)
			_normals.append(normal)
			_colors.append(color)


## Adds a box, for beams and posts.
func box(at: Transform3D, size: Vector3) -> void:
	for axis in 3:
		for direction: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = direction * size[axis] / 2.0
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = size[(axis + 1) % 3] / 2.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = size[(axis + 2) % 3] / 2.0
			quad(at * (n - u - v), at * (n + u - v), at * (n + u + v), at * (n - u + v), at.basis * n)


func to_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	_add_rounded(arrays)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			| Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return mesh


func material() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	return paint


## Replaces the generated mesh and collision under `parent`.
func commit(parent: Node3D, layer := 1) -> void:
	var mesh := to_mesh()
	var body := parent.get_node_or_null(^"Generated") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Generated"
		body.add_child(MeshInstance3D.new())
		body.add_child(CollisionShape3D.new())
		parent.add_child(body, false, Node.INTERNAL_MODE_BACK)
	body.collision_layer = layer
	(body.get_child(0) as MeshInstance3D).mesh = mesh
	# Leave it alone on a rebuild: the current look may have put its own there.
	if (body.get_child(0) as MeshInstance3D).material_override == null:
		(body.get_child(0) as MeshInstance3D).material_override = material()
	(body.get_child(1) as CollisionShape3D).shape = mesh.create_trimesh_shape()


## Normals and colours averaged over all faces that share a corner, for looks that
## round the facets off. Kept next to the flat ones; the normal look ignores them.
func _add_rounded(arrays: Array) -> void:
	var normal_sums := {}
	var color_sums := {}
	for i in _verts.size():
		var corner := _verts[i].snappedf(0.001)
		normal_sums[corner] = normal_sums.get(corner, Vector3.ZERO) + _normals[i]
		color_sums[corner] = color_sums.get(corner, Color(0, 0, 0, 0)) + _colors[i]
	var normals := PackedFloat32Array()
	var colors := PackedFloat32Array()
	for v in _verts:
		var corner := v.snappedf(0.001)
		var n: Vector3 = normal_sums[corner].normalized()
		var c: Color = color_sums[corner] / color_sums[corner].a
		normals.append_array([n.x, n.y, n.z])
		colors.append_array([c.r, c.g, c.b])
	arrays[Mesh.ARRAY_CUSTOM0] = normals
	arrays[Mesh.ARRAY_CUSTOM1] = colors
