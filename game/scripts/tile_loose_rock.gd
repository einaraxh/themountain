class_name TileLooseRock
extends LooseRock
## Loose rock in a cliff of the tileset. It behaves as on the ledge: it gets worse the longer he
## stays, comes down, and grows back. But it is not cut out of the rock by a box: the whole
## weak area, made by TileKit with an outline of its own, falls apart into its stones.

## How large the stones are, in square metres, how much narrower each is than its place, and how
## far some stand out or lie deeper than the others.
const SMALL := 0.5
const LARGE := 3.0
const CRACK := 0.05
const UNEVEN := 0.05

## The faces of the weak area, which the rays go on finding after it has come down.
var wall := TileBuilder.new(31)

## The same faces seen from the front, three corners each.
var _front := PackedVector3Array()
var _box := Rect2()


func _ready() -> void:
	rock_color = Color(0.53, 0.49, 0.44)
	stream = 3.0
	rubble = 45
	_all.append(self)
	tree_exiting.connect(func() -> void: _all.erase(self))


## Its stones are made once the light is worked out: the kit calls this.
func fall_apart() -> void:
	_build()


func holds(at: Vector3) -> bool:
	var there := to_local(at)
	var flat := Vector2(there.x, there.y)
	if absf(there.z) > RAY_FROM or not _box.has_point(flat):
		return false
	for i in range(0, _front.size(), 3):
		if Geometry2D.point_is_inside_triangle(flat, _flat(_front[i]), _flat(_front[i + 1]), _flat(_front[i + 2])):
			return true
	return false


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y)


func _build() -> void:
	if wall._mesh == null:
		return
	for stone in _stones:
		stone.node.free()
	_stones.clear()
	if has_node(^"Hole"):
		get_node(^"Hole").free()
	_rng.seed = shape_seed
	var here := global_transform.affine_inverse()
	_front = here * wall._verts
	_box = Rect2(_flat(_front[0]), Vector2.ZERO)
	for p in _front:
		_box = _box.expand(_flat(p))
	for step: Callable in [_divide, _split]:
		_cells.clear()
		step.call()
		for i in range(0, _front.size(), 3):
			_share_out(i, here.basis * wall._normals[i])
		if step == _divide:
			_make_hole()
	for cell in _cells:
		if cell.faces:
			_add_block(cell)
	_add_rubble()
	_shrink_wrap()
	wall._mesh.hide()


## For the stones: split and split again, mostly across the longest way and always aslant, as
## rock cracks.
func _split() -> void:
	var whole := _box.grow(0.1)
	var pieces: Array[PackedVector3Array] = [PackedVector3Array()]
	for corner in CORNERS:
		var p := whole.position + whole.size * Vector2(corner)
		pieces[0].append(Vector3(p.x, p.y, 0.0))
	while pieces:
		var piece: PackedVector3Array = pieces.pop_back()
		var outline := PackedVector2Array()
		var middle := Vector2.ZERO
		for p in piece:
			outline.append(_flat(p))
			middle += _flat(p) / piece.size()
		var area := 0.0
		var longest := Vector2.ZERO
		for i in outline.size():
			area += (outline[i] - middle).cross(outline[(i + 1) % outline.size()] - middle) / 2.0
			for j in i:
				if outline[i].distance_to(outline[j]) > longest.length():
					longest = outline[i] - outline[j]
		var slim := longest.length_squared() / maxf(area, 0.01)
		if area < SMALL * 2.0 or area < LARGE and slim < 4.5 and _rng.randf() < 0.55:
			_add_cell(outline, false)
			continue
		var through := middle + longest * _rng.randf_range(-0.16, 0.16)
		var way := longest.orthogonal().normalized().rotated(_rng.randf_range(-0.55, 0.55))
		for side: float in [1.0, -1.0]:
			var part := _clip(piece, through, through + way, side)
			if part.size() >= 3:
				pieces.append(part)


## For the hole behind them: cells round scattered points.
func _divide() -> void:
	const STONE := 1.15
	var across := maxi(2, roundi(_box.size.x / STONE))
	var down := maxi(2, roundi(_box.size.y / STONE))
	var seeds := PackedVector2Array()
	for j in down:
		for i in across:
			seeds.append(_box.position + _box.size * Vector2((i + 0.5 * (j % 2) + _rng.randf_range(0.0, 0.5)) / across, (j + _rng.randf_range(0.1, 0.9)) / down))
	var whole := _box.grow(0.1)
	for one in seeds:
		var outline := PackedVector3Array()
		for corner in CORNERS:
			var p := whole.position + whole.size * Vector2(corner)
			outline.append(Vector3(p.x, p.y, 0.0))
		for other in seeds:
			if other != one and outline.size() >= 3 and one.distance_to(other) < STONE * 4.0:
				var middle := (one + other) / 2.0
				outline = _clip(outline, middle, middle + (other - one).rotated(PI / 2.0), 1.0)
		if outline.size() >= 3:
			var flat := PackedVector2Array()
			for p in outline:
				flat.append(_flat(p))
			_add_cell(flat, false)


## Cuts one face up between the cells. Each part knows its texture and how open it lies.
func _share_out(i: int, normal: Vector3) -> void:
	var triangle := _front.slice(i, i + 3)
	var a := _flat(triangle[0])
	var b := _flat(triangle[1]) - a
	var c := _flat(triangle[2]) - a
	var area := b.cross(c)
	if absf(area) < 0.0001:
		return
	var flat := Rect2(a, Vector2.ZERO).expand(a + b).expand(a + c)
	for cell in _cells:
		if not flat.intersects(cell.box):
			continue
		var part := triangle
		for edge in cell.outline.size():
			part = _clip(part, cell.outline[edge], cell.outline[(edge + 1) % cell.outline.size()], 1.0)
		if part.size() < 3:
			continue
		var uvs := PackedVector2Array()
		var open := PackedFloat32Array()
		for p in part:
			var off := _flat(p) - a
			var u := off.cross(c) / area
			var v := b.cross(off) / area
			uvs.append(wall._uvs[i] * (1.0 - u - v) + wall._uvs[i + 1] * u + wall._uvs[i + 2] * v)
			open.append(wall._what[i * 4 + 3] * (1.0 - u - v) + wall._what[i * 4 + 7] * u + wall._what[i * 4 + 11] * v)
		cell.faces.append({"points": part, "normal": normal, "uvs": uvs, "open": open, "tone": wall._colors[i].g * 2.0})


## Lays a flat piece, corner by corner with its own light.
static func _lay(into: TileBuilder, points: PackedVector3Array, normal: Vector3, uvs: PackedVector2Array, open: PackedFloat32Array, tone: float) -> void:
	var none := Vector4(9, 0, 0, 0)
	for k in range(1, points.size() - 1):
		var three := [0, k, k + 1]
		var first := into._verts.size()
		into.put(three.map(func(i: int) -> Vector3: return points[i]), normal, TileBuilder.Face.PLAIN, [none, none, none], tone,
				Vector3.ONE * into.kind, three.map(func(i: int) -> Vector2: return uvs[i]) if uvs else [])
		for v in range(first, into._verts.size()):
			for i: int in three:
				if into._verts[v] == points[i]:
					into._what[v * 4 + 3] = open[i]


## The edges that only one of these faces has: [from, to] each.
static func _border(faces: Array) -> Array[Array]:
	var seen := {}
	for face: Dictionary in faces:
		var points: PackedVector3Array = face.points
		for i in points.size():
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			var ends := [a.snappedf(0.01), b.snappedf(0.01)]
			if ends[0] == ends[1]:
				continue
			if ends[1] < ends[0]:
				ends.reverse()
			if seen.has(ends):
				seen[ends] = []
			else:
				seen[ends] = [a, b]
	var border: Array[Array] = []
	for edge: Array in seen.values():
		if edge:
			border.append(edge)
	return border


## The fresh rock behind the stones, dark, and flush with the wall at the edge of the area.
func _make_hole() -> void:
	var whole := []
	for i in range(0, _front.size(), 3):
		whole.append({"points": _front.slice(i, i + 3)})
	var rim := _border(whole)
	var made := TileBuilder.new(shape_seed)
	made.use(TilePaint.LOOSE, Color(0.62, 0.6, 0.62))
	for cell in _cells:
		for face: Dictionary in cell.faces:
			var deep := PackedVector3Array()
			var open := PackedFloat32Array()
			for k in face.points.size():
				var point: Vector3 = face.points[k]
				var to_rim := HOLE
				for edge in rim:
					to_rim = minf(to_rim, _flat(point).distance_to(Geometry2D.get_closest_point_to_segment(_flat(point), _flat(edge[0]), _flat(edge[1]))))
				# The same roughness for everyone who asks about the same spot.
				var rough := 0.75 + 0.5 * absf(sin(snappedf(point.x, 0.01) * 12.9 + snappedf(point.y, 0.01) * 78.2))
				deep.append(point + Vector3.FORWARD * minf(to_rim * 2.0, HOLE) * rough)
				open.append(face.open[k] * lerpf(1.0, 0.45, minf(to_rim * 2.0 / HOLE, 1.0)))
			_lay(made, deep, Vector3.BACK, PackedVector2Array(), open, 1.0)
	var hole := MeshInstance3D.new()
	hole.name = "Hole"
	hole.mesh = made.to_mesh()
	hole.material_override = TilePaint.surface()
	add_child(hole)


func _add_block(cell: Dictionary) -> void:
	var middle := Vector3.ZERO
	var count := 0
	for face: Dictionary in cell.faces:
		for point: Vector3 in face.points:
			middle += point
			count += 1
	middle /= count
	var made := TileBuilder.new(_rng.randi())
	var tone := _rng.randf_range(0.9, 1.08)
	var inward := Vector3.FORWARD * _rng.randf_range(0.4, 0.75)
	var front := func(point: Vector3) -> Vector3:
		var off := point - middle
		var wide := Vector2(off.x, off.y).length()
		return off * (1.0 - minf(CRACK / maxf(wide, 0.01), 0.3))
	var back := func(point: Vector3) -> Vector3: return (point - middle) * 0.72 + inward
	for face: Dictionary in cell.faces:
		var near := PackedVector3Array()
		var far := PackedVector3Array()
		var dark := PackedFloat32Array()
		for point: Vector3 in face.points:
			near.append(front.call(point))
			far.append(back.call(point))
			dark.append(0.4)
		made.use(TilePaint.LOOSE)
		_lay(made, near, face.normal, face.uvs, face.open, face.tone * tone)
		made.use(TilePaint.LOOSE, Color(0.7, 0.68, 0.68))
		_lay(made, far, -face.normal, PackedVector2Array(), dark, tone)
	for edge in _border(cell.faces):
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		var out := Vector3(b.y - a.y, a.x - b.x, 0.0)
		if out.dot((a + b) / 2.0 - middle) < 0.0:
			out = -out
		_lay(made, PackedVector3Array([front.call(a), front.call(b), back.call(b), back.call(a)]), out, PackedVector2Array(), PackedFloat32Array([0.55, 0.55, 0.15, 0.15]), tone)
	var home := middle + Vector3.BACK * _rng.randf_range(-UNEVEN, UNEVEN)
	_add_stone(made.to_mesh(), home, true).material_override = TilePaint.surface()


func _add_rubble() -> void:
	var shapes: Array[Mesh] = []
	for i in 4:
		var made := TileBuilder.new(40 + i)
		made.use(TilePaint.LOOSE)
		made.stone(Vector3.ZERO, Vector3(1.0, 0.75, 0.85) * (0.16 + 0.07 * i), 8)
		shapes.append(made.to_mesh())
	var blocks := _stones.size()
	for i in rubble if blocks > 0 else 0:
		# Just in front of one of the blocks, or it would start inside the wall.
		var home: Vector3 = _stones[_rng.randi() % blocks].home
		home += Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.6), 0.4)
		_add_stone(shapes[i % 4], home, false).material_override = TilePaint.surface()
