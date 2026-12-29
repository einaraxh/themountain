class_name Boulders
extends RefCounted
## Builds large rock out of a handful of boulders, turned, stretched and sunk into each other.
##
## A boulder is one to three bodies of flat faces, in a box one metre wide, high and deep, with
## its front towards -Z. Where boulders meet, both get darker, as in a real crack.

enum { BLADE, LOAF, PROW, ANVIL, SPLIT, STAIR }

## Longest side of a triangle. The dark in the cracks needs points to go between.
const FINE := 3.2

var kit: CragKit
## {planes, box}, in the world: every body placed.
var _bodies: Array[Dictionary] = []
## What to draw: [corners, way out, which body, shade]
var _faces: Array[Array] = []
var _rng := RandomNumberGenerator.new()

static var _shapes: Array[Array] = []


func _init(for_kit: CragKit) -> void:
	kit = for_kit
	_rng.seed = 12
	if _shapes.is_empty():
		_shapes = _design()


# --- The boulders themselves ---------------------------------------------------------------

## A body: faces as [way out, how far from the middle].
static func _body(faces: Array) -> Array[Plane]:
	var planes: Array[Plane] = []
	for one: Array in faces:
		planes.append(Plane((one[0] as Vector3).normalized(), one[1]))
	return planes


static func _design() -> Array[Array]:
	var all: Array[Array] = []
	all.resize(6)
	# Tall and thin, with the top broken off aslant and a long narrow face along one side.
	all[BLADE] = [_body([[Vector3(0.1, 0.02, -1), 0.4], [Vector3(-0.75, 0.05, -0.6), 0.42], [Vector3(-1, 0.06, 0.1), 0.45], [Vector3(1, 0.1, -0.15), 0.44], [Vector3(0.75, 0.55, -0.35), 0.42],
			[Vector3(0, 0, 1), 0.5], [Vector3(-0.35, 1, 0.1), 0.45], [Vector3(-0.2, 0.5, -0.8), 0.46], [Vector3.DOWN, 0.5]])]
	# Low and broad, worn into large facets.
	all[LOAF] = [_body([[Vector3(-0.25, 0.25, -1), 0.4], [Vector3(0.55, 0.12, -0.8), 0.43], [Vector3(-1, 0.3, -0.25), 0.42], [Vector3(1, 0.2, 0.1), 0.45], [Vector3(0.1, 0.8, -0.6), 0.42],
			[Vector3(0.18, 1, 0.12), 0.4], [Vector3(-0.6, 0.8, 0.1), 0.43], [Vector3(0, 0.1, 1), 0.5], [Vector3.DOWN, 0.5]])]
	# Two broad faces that meet in an edge.
	all[PROW] = [_body([[Vector3(0.62, 0.1, -0.8), 0.34], [Vector3(-0.5, 0.16, -0.85), 0.36], [Vector3(-1, 0.12, 0.05), 0.45], [Vector3(1, 0.05, 0.1), 0.46], [Vector3(0.3, 0.75, -0.6), 0.41],
			[Vector3(-0.2, 1, 0.05), 0.42], [Vector3(-0.65, 0.7, -0.2), 0.43], [Vector3(0, 0, 1), 0.5], [Vector3.DOWN, 0.5]])]
	# Narrower at the foot: it hangs out over whoever stands there.
	all[ANVIL] = [_body([[Vector3(0.1, -0.4, -1), 0.3], [Vector3(-0.1, 0.35, -1), 0.4], [Vector3(-0.85, -0.25, -0.4), 0.36], [Vector3(0.9, -0.12, -0.3), 0.38], [Vector3(-1, 0.3, 0.2), 0.42],
			[Vector3(0.12, 1, -0.1), 0.42], [Vector3(0.7, 0.7, 0.0), 0.44], [Vector3(0, 0, 1), 0.5], [Vector3.DOWN, 0.5]])]
	# One that has cracked: the halves have moved apart.
	all[SPLIT] = [
		_body([[Vector3(0.12, 0.05, -1), 0.42], [Vector3(-1, 0.08, -0.1), 0.46], [Vector3(1, -0.12, 0.05), 0.02], [Vector3(-0.6, 0.1, -0.8), 0.44], [Vector3(-0.25, 1, -0.1), 0.45], [Vector3(0, 0, 1), 0.5], [Vector3.DOWN, 0.5]]),
		_body([[Vector3(-0.1, 0.1, -1), 0.3], [Vector3(-1, 0.12, 0.0), 0.0], [Vector3(1, 0.1, -0.2), 0.45], [Vector3(0.6, 0.3, -0.75), 0.36], [Vector3(0.3, 1, -0.2), 0.3], [Vector3(0, 0, 1), 0.5], [Vector3.DOWN, 0.5]])]
	# Broken off in steps, down to one side.
	all[STAIR] = [
		_body([[Vector3(0.08, 0.08, -1), 0.3], [Vector3(-1, 0.05, -0.12), 0.45], [Vector3(1, 0.1, -0.05), -0.08], [Vector3(-0.2, 1, -0.1), 0.45], [Vector3(-0.5, 0.35, -0.8), 0.38], [Vector3(0, 0, 1), 0.5], [Vector3.DOWN, 0.5]]),
		_body([[Vector3(0.15, 0.05, -1), 0.37], [Vector3(-1, 0.05, 0.0), 0.3], [Vector3(1, 0.12, -0.08), 0.18], [Vector3(-0.12, 1, -0.15), 0.18], [Vector3(0, 0, 1), 0.5], [Vector3.DOWN, 0.5]]),
		_body([[Vector3(-0.08, 0.1, -1), 0.44], [Vector3(-1, 0.1, 0.0), 0.12], [Vector3(1, 0.15, -0.1), 0.44], [Vector3(0.5, 0.2, -0.85), 0.43], [Vector3(-0.1, 1, -0.2), -0.1], [Vector3(0, 0, 1), 0.5], [Vector3.DOWN, 0.5]])]
	return all


## The faces of a body, each as its corners.
static func _corners(planes: Array[Plane]) -> Array[PackedVector3Array]:
	var faces: Array[PackedVector3Array] = []
	for plane in planes:
		var across := plane.normal.cross(Vector3.UP if absf(plane.normal.y) < 0.9 else Vector3.RIGHT).normalized() * 4.0
		var over := plane.normal.cross(across)
		var middle := plane.normal * plane.d
		var face := PackedVector3Array([middle + across + over, middle - across + over, middle - across - over, middle + across - over])
		for other in planes:
			if other != plane and face.size() > 2:
				face = Geometry3D.clip_polygon(face, other)
		faces.append(face)
	return faces


# --- Placing them ----------------------------------------------------------------------------

## Puts a boulder down: its middle, how large it is, which way it faces (0 is -Z), and how it
## leans, forward and to the side.
func put(which: int, at: Vector3, size: Vector3, turn: float, forward := 0.0, side := 0.0) -> void:
	var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -forward) * Basis(Vector3.BACK, side)
	var into := Transform3D(basis * Basis.from_scale(size), at)
	var normals := into.basis.inverse().transposed()
	for body: Array[Plane] in _shapes[which]:
		var planes: Array[Plane] = []
		var box := AABB()
		var faces := _corners(body)
		for i in body.size():
			var n := (normals * body[i].normal).normalized()
			planes.append(Plane(n, n.dot(into * (body[i].normal * body[i].d))))
			var corners := PackedVector3Array()
			for p in faces[i]:
				corners.append(into * p)
				box = AABB(into * p, Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(into * p)
			if corners.size() > 2:
				_faces.append([corners, n, _bodies.size(), _rng.randf_range(0.97, 1.03)])
		_bodies.append({"planes": planes, "box": box})


## How deep a place lies in another body than its own, or how far it is from the nearest one,
## as less than nothing.
func depth(p: Vector3, own := -1) -> float:
	var most := -6.0
	for i in _bodies.size():
		if i == own or not (_bodies[i].box as AABB).grow(6.0).has_point(p):
			continue
		var least := INF
		for plane: Plane in _bodies[i].planes:
			least = minf(least, -plane.distance_to(p))
			if least < most:
				break
		most = maxf(most, least)
	return most


## Makes the mesh. `ground` gives the height of the land at a place, which darkens nothing but
## hides what lies under it.
func build(ground: Callable) -> void:
	for face: Array in _faces:
		var corners: PackedVector3Array = face[0]
		var n: Vector3 = face[1]
		if n.y < -0.95:
			continue
		var middle := Vector3.ZERO
		for p in corners:
			middle += p / corners.size()
		var green := n.y > 0.86
		var tone: float = face[3] * (0.9 if green else CragKit.light(Vector3(-n.x, n.y, maxf(-n.z, 0.0)), BigCliff.CORNER.y - middle.z, 9.0))
		var lit := Vector3(n.x, maxf(n.y, -0.35), n.z).normalized()
		kit.b.use(TilePaint.GRASS if green else TilePaint.DARK_ROCK)
		for i in range(1, corners.size() - 1):
			_lay([corners[0], corners[i], corners[i + 1]], n, face[2], tone, lit, ground)


func _lay(three: Array, n: Vector3, own: int, tone: float, lit: Vector3, ground: Callable) -> void:
	var longest := 0
	var long := 0.0
	for k in 3:
		var here: float = (three[k] as Vector3).distance_to(three[(k + 1) % 3])
		if here > long:
			long = here
			longest = k
	if long > FINE:
		var a: Vector3 = three[longest]
		var b: Vector3 = three[(longest + 1) % 3]
		var c: Vector3 = three[(longest + 2) % 3]
		# Always from the same end, so that both sides of an edge get the same point.
		var m := (a + b) / 2.0
		_lay([a, m, c], n, own, tone, lit, ground)
		_lay([m, b, c], n, own, tone, lit, ground)
		return
	var hidden := true
	for p: Vector3 in three:
		if depth(p, own) < 0.3 and p.y > ground.call(Vector2(p.x, p.z)) - 0.5:
			hidden = false
	if hidden:
		return
	var open := PackedFloat32Array()
	for p: Vector3 in three:
		# Out from the face, how close is the next rock?
		var near := smoothstep(-1.6, 0.6, depth(p + n * 0.8, own))
		var wide := smoothstep(-2.5, 1.5, depth(p + n * 3.0, own))
		open.append(1.0 - 0.38 * near - 0.3 * wide)
	var first := kit.b._verts.size()
	var none := Vector4(9, 0, 0, 0)
	kit.b.put(three, n, TileBuilder.Face.PLAIN, [none, none, none], tone, Vector3.ONE * kit.b.kind, [], lit)
	for k in range(first, kit.b._verts.size()):
		var which := 0
		for i in 3:
			if (three[i] as Vector3).is_equal_approx(kit.b._verts[k]):
				which = i
		kit.b._what[k * 4 + 3] = open[which]
