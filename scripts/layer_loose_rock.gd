class_name LayerLooseRock
extends TileLooseRock
## A cracked, weak climb in a map made with map_tools/. It gets worse the longer he stays, comes
## down, and grows back, like all loose rock. The whole climb falls apart into its stones, in the
## matte colours of the map.

## How much deeper or paler one stone may be than another.
const TONE := 0.16

var _climb: MapClimb
var _ground := 0.0
var _paint: ShaderMaterial


## `ground` is how high the ground at its foot is: what lies below that stays where it is.
func _init(climb: MapClimb = null, ground := 0.0) -> void:
	_climb = climb
	_ground = ground


func _ready() -> void:
	rock_color = MapClimb.LOOSE
	stream = 3.0
	rubble = 45
	_paint = MapPlatform.matte(rock_color, rock_color)
	_paint.set_shader_parameter(&"painted", true)
	_all.append(self)
	tree_exiting.connect(func() -> void: _all.erase(self))
	# Rays can only find the wall once the physics has run.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_build()


func _build() -> void:
	for stone in _stones:
		stone.node.free()
	_stones.clear()
	if has_node(^"Hole"):
		get_node(^"Hole").free()
	_rng.seed = shape_seed
	var skin := _climb.skin()
	var faces := skin.global_transform * skin.mesh.get_faces()
	var seen := PackedVector3Array()
	var middle := Vector3.ZERO
	var out := Vector3.ZERO
	for i in range(0, faces.size(), 3):
		if maxf(faces[i].y, maxf(faces[i + 1].y, faces[i + 2].y)) < _ground - 0.1:
			continue
		for k in 3:
			seen.append(faces[i + k])
			middle += faces[i + k]
		out += (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
	if seen.is_empty():
		return
	out.y = 0.0
	global_transform = Transform3D(Basis(Vector3.UP.cross(out.normalized()), Vector3.UP, out.normalized()), middle / seen.size())
	_front = global_transform.affine_inverse() * seen
	_box = Rect2(_flat(_front[0]), Vector2.ZERO)
	for p in _front:
		_box = _box.expand(_flat(p))
	size = _box.size
	for step: Callable in [_divide, _split]:
		_cells.clear()
		step.call()
		for i in range(0, _front.size(), 3):
			_share_out(i, (_front[i + 2] - _front[i]).cross(_front[i + 1] - _front[i]).normalized())
		if step == _divide:
			_make_hole()
	for cell in _cells:
		if cell.faces:
			_add_block(cell)
	_add_rubble()
	_shrink_wrap()
	# The body stays, for the rays.
	skin.hide()


func _share_out(i: int, normal: Vector3) -> void:
	var triangle := _front.slice(i, i + 3)
	var flat := Rect2(_flat(triangle[0]), Vector2.ZERO).expand(_flat(triangle[1])).expand(_flat(triangle[2]))
	for cell in _cells:
		if not flat.intersects(cell.box):
			continue
		var part := triangle
		for edge in cell.outline.size():
			part = _clip(part, cell.outline[edge], cell.outline[(edge + 1) % cell.outline.size()], 1.0)
		if part.size() >= 3:
			cell.faces.append({"points": part, "normal": normal})


func _color(tone: float) -> Color:
	return Color(rock_color.r * tone, rock_color.g * tone, rock_color.b * tone).srgb_to_linear()


## The fresh rock behind the stones, dark, and flush with the wall at the edge.
func _make_hole() -> void:
	var whole := []
	for i in range(0, _front.size(), 3):
		whole.append({"points": _front.slice(i, i + 3)})
	var rim := _border(whole)
	var builder := FacetBuilder.new(shape_seed)
	for cell in _cells:
		for face: Dictionary in cell.faces:
			var deep := PackedVector3Array()
			for point: Vector3 in face.points:
				var to_rim := HOLE
				for edge in rim:
					to_rim = minf(to_rim, _flat(point).distance_to(Geometry2D.get_closest_point_to_segment(_flat(point), _flat(edge[0]), _flat(edge[1]))))
				# The same roughness for everyone who asks about the same spot.
				var rough := 0.75 + 0.5 * absf(sin(snappedf(point.x, 0.01) * 12.9 + snappedf(point.y, 0.01) * 78.2))
				deep.append(point + Vector3.FORWARD * minf(to_rim * 2.0, HOLE) * rough)
			for k in range(1, deep.size() - 1):
				_put(builder, [deep[0], deep[k], deep[k + 1]], Vector3.BACK, 0.5)
	var hole := _shown(builder.to_mesh())
	hole.name = "Hole"
	add_child(hole)


## A flat piece, turned the way of `out`.
func _put(builder: FacetBuilder, points: PackedVector3Array, out: Vector3, tone: float) -> void:
	var normal := (points[2] - points[0]).cross(points[1] - points[0])
	if normal.length_squared() < 0.000001:
		return
	if normal.dot(out) < 0.0:
		points.reverse()
		normal = -normal
	builder.face(points, normal.normalized(), _color(tone))


func _shown(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _paint
	node.set_meta(&"no_look", true)
	return node


## One stone: its front is a piece of the wall, a crack narrower than its place. It gets smaller
## towards the back.
func _add_block(cell: Dictionary) -> void:
	var middle := Vector3.ZERO
	var count := 0
	for face: Dictionary in cell.faces:
		for point: Vector3 in face.points:
			middle += point
			count += 1
	middle /= count
	var builder := FacetBuilder.new(0)
	var tone := 1.0 + _rng.randf_range(-TONE, TONE)
	var inward := Vector3.FORWARD * _rng.randf_range(0.4, 0.75)
	var front := func(point: Vector3) -> Vector3:
		var off := point - middle
		return off * (1.0 - minf(CRACK / maxf(Vector2(off.x, off.y).length(), 0.01), 0.3))
	var back := func(point: Vector3) -> Vector3: return (point - middle) * 0.72 + inward
	for face: Dictionary in cell.faces:
		var near := PackedVector3Array()
		var far := PackedVector3Array()
		for point: Vector3 in face.points:
			near.append(front.call(point))
			far.append(back.call(point))
		_put(builder, near, Vector3.BACK, tone)
		_put(builder, far, Vector3.FORWARD, tone * 0.6)
	for edge in _border(cell.faces):
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		var out := Vector3(b.y - a.y, a.x - b.x, 0.0)
		if out.dot((a + b) / 2.0 - middle) < 0.0:
			out = -out
		_put(builder, PackedVector3Array([front.call(a), front.call(b), back.call(b)]), out, tone * 0.6)
		_put(builder, PackedVector3Array([front.call(a), back.call(b), back.call(a)]), out, tone * 0.6)
	var home := middle + Vector3.BACK * _rng.randf_range(-UNEVEN, UNEVEN)
	_wear(_add_stone(builder.to_mesh(), home, true))


func _wear(node: MeshInstance3D) -> void:
	node.material_override = _paint
	node.set_meta(&"no_look", true)


func _add_rubble() -> void:
	var paint := MapPlatform.matte(rock_color.darkened(0.1), rock_color.darkened(0.1))
	var shapes: Array[Mesh] = []
	for i in 4:
		var stone := SphereMesh.new()
		stone.radial_segments = 5
		stone.rings = 2
		stone.radius = 0.16 + 0.07 * i
		stone.height = stone.radius * 1.5
		shapes.append(stone)
	var blocks := _stones.size()
	for i in rubble if blocks > 0 else 0:
		# Just in front of one of the blocks, or it would start inside the wall.
		var home: Vector3 = _stones[_rng.randi() % blocks].home
		home += Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.6), 0.4)
		var node := _add_stone(shapes[i % 4], home, false)
		_wear(node)
		node.material_override = paint
