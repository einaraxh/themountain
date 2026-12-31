class_name BasinBuilder
extends FacetBuilder
## A FacetBuilder for the basin: every face also has a texture and says how open it lies
## to the sky. Lit by the real sun, so nothing has to be baked.

const METRES := 5.0

## What the next faces are made of, see BasinPaint. Faces that point up get `top_kind`.
var kind := BasinPaint.ROCK
var top_kind := BasinPaint.ROCK
## 1 under the open sky, less in nooks and halls.
var open := 1.0
## If set, how open a corner lies, instead of `open`: takes a place, gives 0 to 1.
var open_at := Callable()

## The grain of what is built runs this way. Zero: sideways and up.
var _grain := Vector3.ZERO
var _uvs := PackedVector2Array()
var _kinds := PackedVector2Array()


func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var from := _verts.size()
	super(a, b, c, outward)
	if _verts.size() == from:
		return
	var n := _normals[from]
	var along := (Vector3.UP.cross(n) if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
	if _grain != Vector3.ZERO and absf(_grain.dot(n)) < 0.9:
		along = _grain.slide(n).normalized()
	var up := n.cross(along)
	var made_of := Vector2(top_kind if n.y > 0.7 else kind, 0)
	for i in range(from, from + 3):
		_uvs.append(Vector2(_verts[i].dot(along), -_verts[i].dot(up)) / METRES)
		_kinds.append(made_of)
		_colors[i].a = open_at.call(_verts[i]) if open_at.is_valid() else open


## A beam or a block. Wood runs along its longest side.
func box(at: Transform3D, size: Vector3) -> void:
	_grain = at.basis[size.max_axis_index()].normalized() if kind == BasinPaint.WOOD else Vector3.ZERO
	super(at, size)
	_grain = Vector3.ZERO


## Paints what comes next.
func use(what: int, color: Color, top := Color.TRANSPARENT, top_what := -1) -> BasinBuilder:
	kind = what
	side_color = color
	top_kind = top_what if top_what >= 0 else what
	top_color = top if top.a > 0.0 else color.lightened(0.08)
	return self


func block(at: Vector3, size: Vector3, turn := 0.0) -> void:
	box(Transform3D(Basis(Vector3.UP, turn), at), size)


func beam(from: Vector3, to: Vector3, thick: float, high := 0.0) -> void:
	var way := to - from
	var up := Vector3.RIGHT if absf(way.normalized().y) > 0.98 else Vector3.UP
	box(Transform3D(Basis.looking_at(way, up), (from + to) / 2.0), Vector3(thick, high if high > 0.0 else thick, way.length()))


## A round thing along a line, thinner or thicker along the way: logs, posts, trunks.
func round_beam(from: Vector3, to: Vector3, r0: float, r1: float, sides := 8, ends := Color.TRANSPARENT) -> void:
	var way := (to - from).normalized()
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	_grain = way
	for i in sides:
		var a := side.rotated(way, TAU * i / sides)
		var b := side.rotated(way, TAU * (i + 1) / sides)
		quad(from + a * r0, from + b * r0, to + b * r1, to + a * r1, a + b)
	_grain = Vector3.ZERO
	var before := [side_color, top_color]
	if ends.a > 0.0:
		side_color = ends
		top_color = ends
	for i in sides:
		var a := side.rotated(way, TAU * i / sides)
		var b := side.rotated(way, TAU * (i + 1) / sides)
		tri(from, from + a * r0, from + b * r0, -way)
		tri(to, to + a * r1, to + b * r1, way)
	side_color = before[0]
	top_color = before[1]


## A boulder with flat sides.
func lump(at: Vector3, size: Vector3, turn := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var basis := Basis(Vector3.UP, turn)
	for level: Array in [[-0.5, 0.85], [0.05, 1.05], [0.62, 0.72]]:
		var ring := PackedVector3Array()
		for i in 6:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
			ring.append(at + basis * ((way * level[1] * _rng.randf_range(0.8, 1.15) + Vector3.UP * (level[0] + _rng.randf_range(-0.1, 0.1))) * size))
		rings.append(ring)
	for k in 2:
		for i in 6:
			var j := (i + 1) % 6
			quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], (rings[k][i] + rings[k + 1][j]) / 2.0 - at)
	var peak := at + Vector3(0, size.y * 0.8, 0)
	for i in 6:
		tri(rings[2][i], rings[2][(i + 1) % 6], peak, Vector3.UP + (rings[2][i] - at))


func to_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _kinds
	var mesh := ArrayMesh.new()
	if not _verts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Mesh and collision as a new node under `parent`. Layer 0 is only for show. Rock that
## can be climbed says so; it is then in the group climbable, everything else in no_climb.
func finish(parent: Node3D, title: String, layer := 1, climbable := false) -> Node3D:
	var holder := Node3D.new()
	holder.name = title
	parent.add_child(holder)
	if _verts.is_empty():
		return holder
	holder.add_to_group(&"climbable" if climbable else &"no_climb")
	var part := MeshInstance3D.new()
	part.mesh = to_mesh()
	part.material_override = BasinPaint.land()
	part.set_meta(&"no_look", true)
	holder.add_child(part)
	if layer:
		var body := StaticBody3D.new()
		body.collision_layer = layer
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var solid := ConcavePolygonShape3D.new()
		solid.set_faces(_verts)
		shape.shape = solid
		body.add_child(shape)
		holder.add_child(body)
	return holder


## Only the mesh, for things that move about.
func part(parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.mesh = to_mesh()
	one.material_override = BasinPaint.land()
	one.set_meta(&"no_look", true)
	one.position = at
	parent.add_child(one)
	return one


## Solid boxes that go with it: each a middle and a size. Layer 4 is timber, which the
## camera looks past.
static func solid(parent: Node3D, boxes: Array, layer := 4) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.add_to_group(&"no_climb")
	for one: Array in boxes:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = one[1]
		shape.position = one[0]
		body.add_child(shape)
	parent.add_child(body)
	parent.add_to_group(&"no_climb")
	return body


## A crossbow bolt that points along -Z.
func part_of_bolt() -> MeshInstance3D:
	round_beam(Vector3(0, 0, 0.3), Vector3(0, 0, -0.26), 0.022, 0.022, 5)
	use(BasinPaint.PALE, Color(0.66, 0.68, 0.75))
	round_beam(Vector3(0, 0, -0.24), Vector3(0, 0, -0.42), 0.045, 0.004, 4)
	use(BasinPaint.PALE, Color(0.78, 0.22, 0.16))
	box(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.24)), Vector3(0.12, 0.012, 0.12))
	var one := MeshInstance3D.new()
	one.mesh = to_mesh()
	one.material_override = material()
	return one
