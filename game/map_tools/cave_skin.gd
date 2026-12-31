class_name CaveSkin
extends RefCounted
## One skin of even triangles round all of a CaveShape, seen and stood on from the inside. It is
## cut off flat where the mouth opens, and `rim` is that cut, for the wall outside to meet point
## for point.

const BLOCK := 8

var points := PackedVector3Array()
var lights := PackedFloat32Array()
var order := PackedInt32Array()
## The cut at the mouth, all the way round, on the map.
var rim := PackedVector3Array()

var _shape: CaveShape
var _spacing: float


## A cube of BLOCK cells each way, worked out on a thread of its own.
class Block:
	var shape: CaveShape
	var at: Vector3i
	var spacing: float
	## Cells that the skin goes through, with a point and its light in each.
	var cells: Array[Vector3i] = []
	var points := PackedVector3Array()
	var lights := PackedFloat32Array()
	## Four cells for each piece.
	var quads: Array[Vector3i] = []

	func make() -> void:
		const N := BLOCK + 2
		var values := PackedFloat32Array()
		values.resize(N * N * N)
		var i := 0
		for x in N:
			for y in N:
				for z in N:
					values[i] = shape.distance(Vector3(at + Vector3i(x - 1, y - 1, z - 1)) * spacing)
					i += 1
		for x in N - 1:
			for y in N - 1:
				for z in N - 1:
					_cell(values, Vector3i(x, y, z))
		for x in range(1, N - 1):
			for y in range(1, N - 1):
				for z in range(1, N - 1):
					var here := values[(x * N + y) * N + z] < 0.0
					var p := at + Vector3i(x - 1, y - 1, z - 1)
					if here != (values[((x + 1) * N + y) * N + z] < 0.0):
						_quad(p, Vector3i(0, 1, 0), Vector3i(0, 0, 1), here)
					if here != (values[(x * N + y + 1) * N + z] < 0.0):
						_quad(p, Vector3i(0, 0, 1), Vector3i(1, 0, 0), here)
					if here != (values[(x * N + y) * N + z + 1] < 0.0):
						_quad(p, Vector3i(1, 0, 0), Vector3i(0, 1, 0), here)

	func _quad(p: Vector3i, a: Vector3i, b: Vector3i, turned: bool) -> void:
		if turned:
			quads.append_array([p - a - b, p - b, p, p - a])
		else:
			quads.append_array([p - a - b, p - a, p, p - b])

	func _cell(values: PackedFloat32Array, c: Vector3i) -> void:
		const N := BLOCK + 2
		var corner := PackedFloat32Array()
		var open := 0
		for k in 8:
			var v := values[((c.x + (k & 1)) * N + c.y + (k >> 1 & 1)) * N + c.z + (k >> 2)]
			corner.append(v)
			open += int(v < 0.0)
		if open == 0 or open == 8:
			return
		var sum := Vector3.ZERO
		var many := 0
		for k in 8:
			for axis in 3:
				var other := k | 1 << axis
				if other != k and (corner[k] < 0.0) != (corner[other] < 0.0):
					var place := Vector3(k & 1, k >> 1 & 1, k >> 2)
					place[axis] = corner[k] / (corner[k] - corner[other])
					sum += place
					many += 1
		var cell := at + c - Vector3i.ONE
		var p := (Vector3(cell) + sum / many) * spacing
		# Right onto the round shape, so that it stays smooth with large pieces.
		var out := shape.normal(p)
		for again in 2:
			p += (out * shape.distance(p)).limit_length(spacing * 0.4)
		cells.append(cell)
		points.append(p)
		lights.append(shape.light(p, shape.normal(p)))


func _init(shape: CaveShape, spacing: float) -> void:
	_shape = shape
	_spacing = spacing


func make() -> void:
	var blocks := _blocks()
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: blocks[i].make(), blocks.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var numbers := {}
	for block in blocks:
		for i in block.cells.size():
			if not numbers.has(block.cells[i]):
				numbers[block.cells[i]] = points.size()
				points.append(block.points[i])
				lights.append(block.lights[i])
	for block in blocks:
		for i in range(0, block.quads.size(), 4):
			var a: int = numbers[block.quads[i]]
			var b: int = numbers[block.quads[i + 1]]
			var c: int = numbers[block.quads[i + 2]]
			var d: int = numbers[block.quads[i + 3]]
			# Across the shorter way.
			if points[a].distance_squared_to(points[c]) < points[b].distance_squared_to(points[d]):
				order.append_array([a, b, c, a, c, d])
			else:
				order.append_array([a, b, d, b, c, d])
	if not _shape.mouth.is_empty():
		_cut()


## Rock that lies almost flat and just about as high as a floor goes down under it. Otherwise it would
## come up through the floor here and there, as thin slivers.
func settle(floors: PackedVector3Array, whole: CaveShape) -> void:
	const NEAR := 0.45
	const UNDER := 0.4
	var cells := {}
	for i in points.size():
		var cell := Vector2i(floori(points[i].x), floori(points[i].z))
		if not cells.has(cell):
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	for i in range(0, floors.size(), 3):
		var a := floors[i]
		var b := floors[i + 1]
		var c := floors[i + 2]
		var facing := (c - a).cross(b - a).normalized()
		if facing.y < 0.5:
			continue
		var least := a.min(b).min(c)
		var most := a.max(b).max(c)
		for x in range(floori(least.x), floori(most.x) + 1):
			for z in range(floori(least.z), floori(most.z) + 1):
				for k: int in cells.get(Vector2i(x, z), PackedInt32Array()):
					var p := points[k]
					if p.y < least.y - UNDER or p.y > most.y + NEAR:
						continue
					if not Geometry2D.point_is_inside_triangle(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
						continue
					var level := a.y - (facing.x * (p.x - a.x) + facing.z * (p.z - a.z)) / facing.y
					if p.y > level - UNDER and p.y < level + NEAR and whole.around(p).normal(p).y > 0.7:
						points[k].y = level - UNDER


## The blocks that the skin may go through.
func _blocks() -> Array[Block]:
	var box := AABB()
	for one in _shape.hollows:
		for i in one.from.size():
			for end: Array in [[one.from[i], one.from_size[i]], [one.to[i], one.to_size[i]]]:
				var widest: float = end[1][end[1].max_axis_index()]
				var its := AABB(end[0], Vector3.ZERO)
				if one.roof > 0.0:
					its = its.expand(end[0] + Vector3.UP * one.upright.x).expand(end[0] + Vector3.UP * (one.upright.y + one.roof))
				its = its.grow(widest + _shape.blend + _spacing + _shape.roughness())
				box = box.merge(its) if box.has_volume() else its
	var out_of_mouth := _shape.into_mouth.affine_inverse()
	for p in _shape.mouth:
		box = box.expand(out_of_mouth * Vector3(p.x, p.y, 0.0)).grow(_spacing * 0.1)
	var size := BLOCK * _spacing
	var found: Array[Block] = []
	var first := Vector3i((box.position / size).floor())
	var last := Vector3i((box.end / size).floor())
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			for z in range(first.z, last.z + 1):
				var middle := (Vector3(x, y, z) + Vector3.ONE * 0.5) * size
				# All of it outside the wall.
				if not _shape.mouth.is_empty() and (_shape.into_mouth * middle).z > size:
					continue
				var part := _shape.near(middle, size)
				if part.hollows.is_empty() and part.mouth.is_empty() or absf(part.distance(middle)) > size * 1.15 + part.roughness() * 1.5:
					continue
				var block := Block.new()
				block.shape = part
				block.at = Vector3i(x, y, z) * BLOCK
				block.spacing = _spacing
				found.append(block)
	return found


## Takes away everything outside the wall, along a clean edge.
func _cut() -> void:
	var out_of := _shape.into_mouth.affine_inverse()
	var outside := PackedFloat32Array()
	for i in points.size():
		var q := _shape.into_mouth * points[i]
		# What lies almost on the wall is moved onto it, or there would be slivers.
		if absf(q.z) < _spacing * 0.35:
			q.z = 0.0
			points[i] = out_of * q
		outside.append(q.z)
	var kept := PackedInt32Array()
	var between := {}
	for i in range(0, order.size(), 3):
		var piece := PackedInt32Array()
		for k in 3:
			var a := order[i + k]
			var b := order[i + (k + 1) % 3]
			if outside[a] <= 0.0:
				piece.append(a)
			if outside[a] * outside[b] < 0.0:
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not between.has(key):
					var t := outside[key.x] / (outside[key.x] - outside[key.y])
					between[key] = points.size()
					points.append(points[key.x].lerp(points[key.y], t))
					lights.append(lerpf(lights[key.x], lights[key.y], t))
					outside.append(0.0)
				piece.append(between[key])
		for k in range(2, piece.size()):
			if outside[piece[0]] < 0.0 or outside[piece[k - 1]] < 0.0 or outside[piece[k]] < 0.0:
				kept.append_array([piece[0], piece[k - 1], piece[k]])
	order = kept
	var next := {}
	for i in range(0, order.size(), 3):
		for k in 3:
			var a := order[i + k]
			var b := order[i + (k + 1) % 3]
			if outside[a] == 0.0 and outside[b] == 0.0:
				next[a] = b
	if next.is_empty():
		return
	# The longest way round. Anything else would be a crumb.
	while not next.is_empty():
		var line := PackedVector3Array()
		var i: int = next.keys()[0]
		while next.has(i):
			line.append(points[i])
			var after: int = next[i]
			next.erase(i)
			i = after
		if line.size() > rim.size():
			rim = line


## Three corners for every triangle, and a light for each corner.
func corners() -> PackedVector3Array:
	var found := PackedVector3Array()
	for i in order:
		found.append(points[i])
	return found


func corner_lights() -> PackedFloat32Array:
	var found := PackedFloat32Array()
	for i in order:
		found.append(lights[i])
	return found
