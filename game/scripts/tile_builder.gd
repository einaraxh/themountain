class_name TileBuilder
extends ConceptBuilder
## The shapes of ConceptBuilder, finished: every face has a painted texture, worn edges, and
## knows how open it lies to the sky. Colours of ConceptWorks stand for materials here, so
## that its structures can be built as they are.
##
## First commit() everything, wait for the physics to know the shapes, then call shade().

enum Face { PLAIN, GROUND, FRINGE }

## Colour -> material and tint.
static var _materials := {
	ConceptWorks.STONE: [TilePaint.CUT_STONE, Color(1, 1, 1)], ConceptWorks.STONE_TOP: [TilePaint.CUT_STONE, Color(1.1, 1.1, 1.05)],
	ConceptWorks.TIMBER: [TilePaint.TIMBER, Color(0.70, 0.68, 0.70)], ConceptWorks.FRESH: [TilePaint.TIMBER, Color(1.35, 1.32, 1.3)],
	ConceptWorks.GRAY_WOOD: [TilePaint.SILVER, Color(1, 1, 1)], ConceptWorks.BARK: [TilePaint.BARK, Color(1, 1, 1)],
	ConceptWorks.IRON: [TilePaint.IRON, Color(1.1, 1.1, 1.1)], ConceptWorks.ROPE: [TilePaint.ROPE, Color(1, 1, 1)],
	ConceptWorks.HIDE: [TilePaint.HIDE, Color(1, 1, 1)], ConceptWorks.BONE: [TilePaint.BONE, Color(1, 1, 1)],
	ConceptWorks.RUST: [TilePaint.IRON, Color(1.9, 1.15, 0.75)], ConceptWorks.STEEL: [TilePaint.STEEL, Color(1, 1, 1)],
	ConceptWorks.EARTH: [TilePaint.FLOOR, Color(1, 1, 1)], ConceptWorks.WEB: [TilePaint.PLAIN, Color(1.8, 1.8, 1.85)],
	ConceptWorks.MOSS: [TilePaint.HANGING, Color(0.95, 0.95, 0.95)], ConceptWorks.DARK: [TilePaint.PLAIN, Color(0.13, 0.13, 0.16)],
	ConceptWorks.RED: [TilePaint.RED, Color(1.1, 1.1, 1.1)], ConceptWorks.POLE: [TilePaint.BARK, Color(1.2, 1.15, 1.1)],
}

var kind := TilePaint.CUT_STONE
var top_kind := TilePaint.CUT_STONE
var tint := Color.WHITE
var top_tint := Color.WHITE
## Solid things stop the dwarf. Turf that hangs over an edge does not.
var solid_faces := true
## True while the faces laid are rock he can climb. They get a body of their own, in the group
## "climbable".
var climbable := false

var _grain := Vector3.ZERO
var _slide := Vector2.ZERO
var _uvs := PackedVector2Array()
var _what := PackedFloat32Array()
var _more := PackedFloat32Array()
var _bumps := PackedVector3Array()
var _holds := PackedVector3Array()
var _mesh: MeshInstance3D


# --- What it is made of -------------------------------------------------------------------

func use(what: int, colored := Color.WHITE, top := -1, top_shade := Color(0, 0, 0, 0)) -> TileBuilder:
	kind = what
	tint = colored
	top_kind = top if top >= 0 else what
	top_tint = top_shade if top_shade.a > 0.0 else colored
	return self


func paint(color: Color, top := Color(0, 0, 0, 0)) -> void:
	super(color, top)
	var side := _material_for(side_color)
	var above := _material_for(top_color)
	use(side[0], side[1], above[0], above[1])


## A shade of a known colour is the same material, lighter or darker.
static func _material_for(color: Color) -> Array:
	var best: Color = ConceptWorks.STONE
	var least := INF
	for known: Color in _materials:
		var share := color.get_luminance() / known.get_luminance()
		var off := absf(known.r * share - color.r) + absf(known.g * share - color.g) + absf(known.b * share - color.b) + absf(log(share)) * 0.12
		if off < least:
			least = off
			best = known
	var light := pow(color.get_luminance() / best.get_luminance(), 2.0)
	var found: Array = _materials[best]
	var colored: Color = found[1] * light
	colored.a = 1.0
	return [found[0], colored]


# --- Faces ------------------------------------------------------------------------------------

func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	flat(PackedVector3Array([a, b, c]), outward)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	flat(PackedVector3Array([a, b, c, d]), outward)


## A fan round the middle, so that each point knows how far it is to the edge.
func flat(points: PackedVector3Array, outward: Vector3) -> void:
	var middle := Vector3.ZERO
	for p in points:
		middle += p / points.size()
	middle = frame * middle
	outward = frame.basis * outward
	var tone := _rng.randf_range(1.0 - wobble, 1.0 + wobble)
	for i in points.size():
		var a := frame * points[i]
		var b := frame * points[(i + 1) % points.size()]
		var way := b - a
		if way.length_squared() < 1e-6:
			continue
		var high := (middle - a).slide(way.normalized()).length()
		var edge := 0.0 if high > 0.11 else 1.0
		put([a, b, middle], outward, Face.PLAIN, [Vector4(edge, 0, 0, 0), Vector4(edge, 0, 0, 0), Vector4(high + edge, 0, 0, 0)], tone)


## One triangle, in the measures of the world. `lit` is a normal for the light, if it is to
## be lit another way than it faces.
func put(points: Array, outward: Vector3, face: Face, more: Array, tone := 1.0, kinds := Vector3(-1, 0, 0), uvs := [], lit := Vector3.ZERO) -> void:
	var a: Vector3 = points[0]
	var n: Vector3 = (points[2] - a).cross(points[1] - a)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	var order := [0, 1, 2]
	if n.dot(outward) < 0.0:
		n = -n
		order = [0, 2, 1]
	var up := n.y > top_from
	if kinds.x < 0.0:
		kinds = Vector3.ONE * (top_kind if up else kind)
	var along := (Vector3.UP.cross(n) if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
	if _grain != Vector3.ZERO and absf(_grain.dot(n)) < 0.9:
		along = _grain.slide(n).normalized()
	var over := n.cross(along)
	var painted := (top_tint if up else tint) * tone * 0.5
	painted.a = 0.0 if face == Face.PLAIN else 0.5 if face == Face.GROUND else 1.0
	for i: int in order:
		var v: Vector3 = points[i]
		_verts.append(v)
		_normals.append(lit if lit != Vector3.ZERO else n)
		_colors.append(painted)
		_uvs.append(uvs[i] if uvs else Vector2(v.dot(along), -v.dot(over)) / TilePaint.METRES + _slide)
		_what.append_array([kinds.x, kinds.y, kinds.z, 1.0])
		var m: Vector4 = more[i]
		_more.append_array([m.x, m.y, m.z, m.w])
		if solid_faces and face != Face.FRINGE:
			if climbable:
				_holds.append(v)
			else:
				_bumps.append(v)


# --- Green things, in three dimensions ---------------------------------------------------

## A leaf or a blade, folded along its rib, from `foot` out over `way` (where its tip would be
## if it were straight) and bending down by `bend`.
func blade(foot: Vector3, way: Vector3, wide: float, bend: float, pieces := 3) -> void:
	var side := way.cross(UP).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var lit := (UP * 1.4 + way.normalized() * 0.4).normalized()
	var none := Vector4(9, 0, 0, 0)
	var ribs := PackedVector3Array()
	for i in pieces + 1:
		var t := float(i) / pieces
		ribs.append(foot + way * t - UP * bend * t * t)
	_grain = way.normalized()
	for i in pieces:
		var tone := lerpf(0.78, 1.18, (i + 0.5) / pieces) * _rng.randf_range(0.96, 1.04)
		var from := wide * 0.5 * (0.75 if i == 0 else 1.0 - 0.75 * pow(float(i) / pieces, 2.0))
		var to := 0.0 if i == pieces - 1 else wide * 0.5 * (1.0 - 0.75 * pow(float(i + 1) / pieces, 2.0))
		for s: float in [-1.0, 1.0]:
			# The halves lift from the rib, and one of them has the sun.
			var a := ribs[i] + side * s * from + UP * from * 0.5
			var b := ribs[i + 1] + side * s * to + UP * to * 0.5
			put([ribs[i], ribs[i + 1], b], lit, Face.PLAIN, [none, none, none], tone * (1.0 + s * 0.07), Vector3.ONE * kind, [], lit)
			if from > 0.0:
				put([ribs[i], b, a], lit, Face.PLAIN, [none, none, none], tone * (1.0 + s * 0.07), Vector3.ONE * kind, [], lit)
	_grain = Vector3.ZERO


## A thick tuft of grass, about half a metre at size 1.
func tuft(foot: Vector3, size := 1.0) -> void:
	use(TilePaint.HANGING, Color(1.12, 1.12, 1.0))
	var turn := _rng.randf() * TAU
	for i in 9:
		var inner := i >= 6
		var out := Vector3.RIGHT.rotated(UP, turn + TAU * i / (3.0 if inner else 6.0) + _rng.randf_range(-0.25, 0.25))
		var tall := _rng.randf_range(0.5, 0.68) if inner else _rng.randf_range(0.34, 0.5)
		blade(foot + out * 0.06 * size, (out * (0.16 if inner else 0.42) + UP * tall) * size, 0.15 * size, (0.05 if inner else 0.16) * size)


## A fern with broad fronds.
func fern(foot: Vector3, size := 1.0) -> void:
	use(TilePaint.LEAVES, Color(0.95, 1.05, 0.95))
	var turn := _rng.randf() * TAU
	for i in 7:
		var out := Vector3.RIGHT.rotated(UP, turn + TAU * i / 7.0 + _rng.randf_range(-0.2, 0.2))
		blade(foot, (out * _rng.randf_range(0.75, 0.95) + UP * _rng.randf_range(0.85, 1.05)) * size, 0.34 * size, 0.62 * size, 4)


## A round bush of a few clumps.
func bush(foot: Vector3, size := 1.0) -> void:
	use(TilePaint.LEAVES, Color(0.82, 0.86, 0.82), TilePaint.LEAVES, Color(1.1, 1.1, 1.0))
	var before := [top_from, wobble]
	top_from = 0.35
	wobble = 0.09
	var turn := _rng.randf() * TAU
	stone(foot + UP * 0.55 * size, Vector3(0.85, 0.72, 0.85) * size, 16)
	for i in 3:
		var out := Vector3.RIGHT.rotated(UP, turn + TAU * i / 3.0 + _rng.randf_range(-0.3, 0.3))
		var part := _rng.randf_range(0.5, 0.66) * size
		stone(foot + out * 0.72 * size + UP * part * (0.5 + i * 0.03), Vector3(part, part * 0.85, part), 13)
	top_from = before[0]
	wobble = before[1]
	# Leaves that stick out, so that it does not look cut from a block.
	for i in 34:
		var y := 1.0 - 0.95 * (i + 0.5) / 34.0
		var out := Vector3(cos(i * 2.4) * sqrt(1.0 - y * y), y, sin(i * 2.4) * sqrt(1.0 - y * y))
		var bright := _rng.randf_range(0.85, 1.2)
		use(TilePaint.LEAVES, Color(bright, bright, bright * 0.95))
		var along := (out + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.0, 0.5), _rng.randf_range(-0.5, 0.5))).normalized()
		blade(foot + UP * 0.45 * size + out * Vector3(0.98, 0.68, 0.98) * size * _rng.randf_range(0.72, 0.95), along * 0.42 * size, 0.3 * size, 0.12 * size, 2)


## A tuft with a few flowers standing over it.
func flowers(foot: Vector3, petals: Color) -> void:
	tuft(foot, 0.7)
	for i in 4:
		var out := Vector3.RIGHT.rotated(UP, TAU * i / 4.0 + _rng.randf_range(-0.5, 0.5)) * _rng.randf_range(0.1, 0.26)
		var top := foot + out + UP * _rng.randf_range(0.42, 0.62)
		use(TilePaint.HANGING)
		blade(foot, top - foot, 0.05, 0.0, 1)
		use(TilePaint.PLAIN, petals * 2.8)
		stone(top, Vector3(0.085, 0.07, 0.085), 7)


# --- Wood runs along its beam ---------------------------------------------------------------------

func _is_wood() -> bool:
	return kind in [TilePaint.TIMBER, TilePaint.SILVER, TilePaint.BARK, TilePaint.BIRCH]


## Each beam is cut from another part of the texture, by whole pixels.
func _new_piece(grain: Vector3) -> void:
	_grain = (frame.basis * grain).normalized()
	_slide = Vector2(_rng.randi_range(0, 127), _rng.randi_range(0, 127)) / 128.0


func _end(points: PackedVector3Array, out: Vector3) -> void:
	if not _is_wood():
		flat(points, out)
		return
	var before := [kind, top_kind, tint, top_tint, _slide]
	use(TilePaint.LOG_END, Color(0.72, 0.68, 0.64) if kind == TilePaint.SILVER else tint)
	var middle := Vector3.ZERO
	for p in points:
		middle += p / points.size()
	middle = frame * middle
	var n := (frame.basis * out).normalized()
	var along := (Vector3.UP.cross(n) if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
	_slide = Vector2(0.5, 0.5) - Vector2(middle.dot(along), -middle.dot(n.cross(along))) / TilePaint.METRES
	_grain = Vector3.ZERO
	flat(points, out)
	use(before[0], before[2], before[1], before[3])
	_slide = before[4]


func bar(a: Vector3, b: Vector3, section: PackedVector2Array, narrow := 1.0, _ends := Color(0, 0, 0, 0)) -> void:
	var way := (b - a).normalized()
	var turned_to := Basis.looking_at(b - a, UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var from := PackedVector3Array()
	var to := PackedVector3Array()
	for p in section:
		from.append(a + turned_to * Vector3(p.x, p.y, 0))
		to.append(b + turned_to * Vector3(p.x, p.y, 0) * narrow)
	_new_piece(way)
	for i in section.size():
		var next := (i + 1) % section.size()
		quad(from[i], from[next], to[next], to[i], from[i] + from[next] - a * 2.0)
	_end(from, -way)
	_end(to, way)
	_grain = Vector3.ZERO
	_slide = Vector2.ZERO


func box(at: Transform3D, size: Vector3) -> void:
	var long := size.max_axis_index()
	_new_piece(at.basis[long] if _is_wood() else Vector3.ZERO)
	var grain := _grain
	for axis in 3:
		for direction: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = direction * size[axis] / 2.0
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = size[(axis + 1) % 3] / 2.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = size[(axis + 2) % 3] / 2.0
			var points := PackedVector3Array([at * (n - u - v), at * (n + u - v), at * (n + u + v), at * (n - u + v)])
			if axis == long:
				_end(points, at.basis * n)
				_grain = grain
			else:
				quad(points[0], points[1], points[2], points[3], at.basis * n)
	_grain = Vector3.ZERO
	_slide = Vector2.ZERO


## Rim, spokes and hub, joined so that no two faces share a place.
func wheel(at: Transform3D, radius: float, wide: float, thick: float, pieces := 12, spokes := 4) -> void:
	var round_at := func(i: int, r: float, x: float) -> Vector3: return at * Vector3(x, cos(TAU * i / pieces) * r, sin(TAU * i / pieces) * r)
	var x := wide / 2.0
	for i in pieces:
		var middle := at.basis * Vector3(0, cos(TAU * (i + 0.5) / pieces), sin(TAU * (i + 0.5) / pieces))
		_new_piece(middle.cross(at.basis.x))
		for side: float in [-1.0, 1.0]:
			quad(round_at.call(i, radius, x * side), round_at.call(i + 1, radius, x * side), round_at.call(i + 1, radius - thick, x * side), round_at.call(i, radius - thick, x * side), at.basis.x * side)
			var r := radius if side > 0.0 else radius - thick
			quad(round_at.call(i, r, -x), round_at.call(i + 1, r, -x), round_at.call(i + 1, r, x), round_at.call(i, r, x), middle * side)
	_grain = Vector3.ZERO
	_slide = Vector2.ZERO
	var hub := thick * 1.25
	for i in spokes * 2:
		var out := Vector3(0, cos(PI * i / spokes), sin(PI * i / spokes))
		var from := at * (out * hub * 0.8)
		var to := at * (out * (radius - thick * 0.9))
		var turned_to := at.basis * Basis(Vector3.RIGHT, PI * i / spokes)
		_box_between(from, to, turned_to, Vector2(wide * 0.6, thick * 0.8))
	var section := PackedVector2Array()
	for i in 8:
		section.append(Vector2.from_angle(TAU * (i + 0.5) / 8.0) * hub)
	bar(at * Vector3(-wide * 0.85, 0, 0), at * Vector3(wide * 0.85, 0, 0), section)


func _box_between(from: Vector3, to: Vector3, turned_to: Basis, size: Vector2) -> void:
	box(Transform3D(turned_to, (from + to) / 2.0), Vector3(size.x, from.distance_to(to), size.y))


# --- Mesh ----------------------------------------------------------------------------------------------

func to_mesh() -> ArrayMesh:
	if _verts.is_empty():
		return ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_CUSTOM0] = _what
	arrays[Mesh.ARRAY_CUSTOM1] = _more
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			| Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return mesh


func commit(parent: Node3D, layer := 1) -> void:
	var body := StaticBody3D.new()
	body.name = "Generated"
	body.collision_layer = layer
	fill(body)
	parent.add_child(body)
	if not _holds.is_empty():
		var wall := StaticBody3D.new()
		wall.name = "Climbable"
		wall.collision_layer = layer
		wall.add_to_group(&"climbable")
		_add_shape(wall, _holds)
		parent.add_child(wall)


## Gives a body of any kind, such as one that moves, its shape and its looks.
func fill(body: Node3D) -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = to_mesh()
	_mesh.material_override = TilePaint.surface()
	body.add_child(_mesh)
	if body is CollisionObject3D:
		_add_shape(body, _bumps)


func _add_shape(body: CollisionObject3D, faces: PackedVector3Array) -> void:
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var bumps := CollisionShape3D.new()
	bumps.shape = shape
	body.add_child(bumps)


## Works out how open each point lies: nooks and the feet of walls are darker.
func shade(space: PhysicsDirectSpaceState3D) -> void:
	var known := {}
	var ray := PhysicsRayQueryParameters3D.new()
	for i in _verts.size():
		var third := i - i % 3
		var n := _normals[i]
		var middle := (_verts[third] + _verts[third + 1] + _verts[third + 2]) / 3.0
		var at := _verts[i] + (middle - _verts[i]).limit_length(0.15) + n * 0.08
		var key := [at.snappedf(0.12), n.snappedf(0.25)]
		if not known.has(key):
			known[key] = _openness(space, ray, at, n)
		_what[i * 4 + 3] = known[key]
	_mesh.mesh = to_mesh()


static func _openness(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, at: Vector3, n: Vector3) -> float:
	const REACH := 3.2
	var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var blocked := 0.0
	ray.from = at
	for i in 8:
		# Half of them close to the surface, half further out from it.
		ray.to = at + (n * (0.45 if i % 2 else 1.3) + side.rotated(n, TAU * i / 8.0)).normalized() * REACH
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			blocked += 1.0 - at.distance_to(hit.position) / REACH
	return 1.0 - minf(1.15 * blocked / 8.0, 1.0)
