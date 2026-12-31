class_name BasinPlants
extends Node3D
## Everything that grows in act 1: tall pines on the bluff, a few old oaks in the basin,
## golden larches on the terraces, and grass, flowers and heather in between.

## The trees in the basin. Too thick for a scrap axe.
const OAKS: Array[Vector3] = [Vector3(30, -46, 1.1), Vector3(-2, -66, 1.0), Vector3(-72, -44, 1.15), Vector3(-84, -40, 0.95), Vector3(-6, -24, 0.8), Vector3(56, -80, 0.95), Vector3(-44, -76, 0.8), Vector3(62, -16, 0.9), Vector3(38, -76, 0.75)]
const LARCHES: Array[Vector3] = [Vector3(56, -57, 0.9), Vector3(64.5, -47.5, 0.75), Vector3(56, -41, 0.62), Vector3(92, -61, 0.9), Vector3(105, -40, 1.0), Vector3(95, -36, 0.7), Vector3(100, -72, 0.6), Vector3(138, -34, 0.7), Vector3(131, -70, 0.85), Vector3(130, -31, 0.5), Vector3(31, -16, 0.55), Vector3(122, 20, 0.5), Vector3(-97, 8, 0.6)]
const CHUNK := 44.0

var land: BasinLand
## Where the trees that can be felled stand; nothing else grows there.
var keep_clear: Array[Vector2] = []

var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 21
	add_to_group(&"no_climb")
	_plant_pines()
	for oak in OAKS:
		_plant_oak(oak)
	for larch in LARCHES:
		_plant_single(_larch(int(larch.x)), Vector2(larch.x, larch.y), larch.z, 0.3)
	_grow_grass()


# --- Trees -----------------------------------------------------------------------------

static func pine(seed_value: int, tall: float, wide: float, green: Color, bare := 0.18) -> ArrayMesh:
	var tree := BasinBuilder.new(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	tree.use(BasinPaint.WOOD, Color(0.36, 0.25, 0.18))
	tree.round_beam(Vector3.DOWN * 1.0, Vector3.UP * tall * 0.8, wide * 0.115, wide * 0.05, 6)
	var tiers := 6
	for k in tiers:
		var share := float(k) / tiers
		var low := tall * lerpf(bare, 0.84, share)
		var high := low + tall * lerpf(0.26, 0.17, share)
		var reach := wide * lerpf(1.0, 0.26, pow(share, 0.9)) * rng.randf_range(0.9, 1.1)
		var turn := rng.randf() * TAU
		var tip := Vector3(rng.randf_range(-0.05, 0.05) * wide, high, rng.randf_range(-0.05, 0.05) * wide)
		var count := 8
		var under := Vector3(0, low + (high - low) * 0.22, 0)
		for i in count:
			var a := Vector3(reach, 0, 0).rotated(Vector3.UP, turn + TAU * i / count) * (1.0 if i % 2 else 0.74) + Vector3(0, low - (0.05 * tall if i % 2 else 0.0), 0)
			var b := Vector3(reach, 0, 0).rotated(Vector3.UP, turn + TAU * (i + 1) / count) * (0.74 if i % 2 else 1.0) + Vector3(0, low - (0.0 if i % 2 else 0.05 * tall), 0)
			var tone := green.lerp(green.lightened(0.22), share * 0.7 + rng.randf() * 0.3)
			tree.use(BasinPaint.GRASS, tone, tone)
			tree.open = lerpf(0.55, 1.0, share)
			tree.tri(tip, a, b, a + b + Vector3.UP * reach)
			tree.use(BasinPaint.GRASS, green.darkened(0.45), green.darkened(0.45))
			tree.open = 0.4
			tree.tri(under, a, b, Vector3.DOWN)
	return tree.to_mesh()


func _larch(seed_value: int) -> ArrayMesh:
	return pine(seed_value, 12.0, 2.9, Color(0.86, 0.60, 0.16).lerp(Color(0.80, 0.42, 0.13), _rng.randf()), 0.24)


func _plant_pines() -> void:
	var kinds: Array[ArrayMesh] = []
	for i in 4:
		kinds.append(pine(i + 1, [19.0, 23.0, 16.0, 26.0][i], [3.5, 3.9, 3.3, 4.2][i], [Color(0.17, 0.33, 0.22), Color(0.20, 0.37, 0.22), Color(0.24, 0.40, 0.20), Color(0.15, 0.30, 0.23)][i], [0.16, 0.24, 0.12, 0.28][i]))
	var spots := {}
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	var taken: Array[Vector2] = []
	for i in 5200:
		var p := Vector2(_rng.randf_range(-190, 118), _rng.randf_range(-300, 30))
		var block := land.block_at(p)
		if block.is_empty() or block.name != "Bluff" or land.to_cliff(p) < 3.0:
			continue
		var river := BasinPlan.to_line(BasinPlan.RIVER, p)
		var wild := BasinPlan.beyond_river(p)
		if river < (7.0 if wild else 10.0) or BasinPlan.HALL.grow(2.0).has_point(p) and p.y > -100.0:
			continue
		# On the near side they stand apart, so that he can walk between them.
		var apart := (4.6 if river < 60.0 else 6.4) if wild else 9.5
		if keep_clear.any(func(c: Vector2) -> bool: return c.distance_to(p) < 7.0) or taken.any(func(c: Vector2) -> bool: return absf(c.x - p.x) < apart and absf(c.y - p.y) < apart and c.distance_to(p) < apart):
			continue
		if not wild and _climb_near(p):
			continue
		taken.append(p)
		var at := land.on(p.x, p.y, -0.2)
		var size := _rng.randf_range(0.72, 1.15)
		var kind := _rng.randi() % 4
		var place := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.9, 1.15), size)), at)
		spots.get_or_add([kind, floori(p.x / 80.0), floori(p.y / 80.0)], []).append(place)
		if not wild:
			_trunk(solid, at, 0.42 * size, 8.0)
	add_child(solid)
	solid.add_to_group(&"no_climb")
	for key: Array in spots:
		_many(kinds[key[0]], spots[key], BasinPaint.land(), 0.0)


static func _climb_near(p: Vector2) -> bool:
	for block in BasinPlan.BLOCKS:
		for spot: Vector3 in block.get("climb", []):
			if p.distance_to(Vector2(spot.x, spot.y)) < spot.z + 3.0:
				return true
	return false


func _trunk(solid: StaticBody3D, at: Vector3, radius: float, tall: float) -> void:
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = radius
	round_shape.height = tall
	shape.shape = round_shape
	shape.position = at + Vector3.UP * tall / 2.0
	solid.add_child(shape)


## A thick, crooked trunk under a crown of big lumps.
func _plant_oak(oak: Vector3) -> void:
	var at := land.on(oak.x, oak.y, -0.3)
	var size := oak.z
	var wood := BasinBuilder.new(int(oak.x))
	var crown := BasinBuilder.new(int(oak.y))
	wood.use(BasinPaint.WOOD, Color(0.42, 0.31, 0.23))
	var fork := Vector3(_rng.randf_range(-0.5, 0.5), 4.6, _rng.randf_range(-0.5, 0.5))
	wood.open = 0.75
	wood.round_beam(Vector3.ZERO, Vector3(fork.x * 0.3, 1.2, fork.z * 0.3), 1.75, 1.12, 9)
	wood.round_beam(Vector3(fork.x * 0.3, 1.2, fork.z * 0.3), fork, 1.12, 0.9, 9)
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0 + _rng.randf_range(-0.3, 0.3))
		wood.round_beam(way * 0.9 + Vector3.UP * 0.5, way * 2.5 + Vector3.DOWN * 0.3, 0.42, 0.16, 5)
		var limb := fork + way * _rng.randf_range(2.6, 4.2) + Vector3.UP * _rng.randf_range(2.0, 3.6)
		wood.round_beam(fork - Vector3.UP * 0.3, limb, 0.52, 0.26, 6)
		_leaves(crown, limb + way * 1.2 + Vector3.UP * 0.6, _rng.randf_range(2.6, 3.4))
	_leaves(crown, fork + Vector3.UP * 5.4, 3.9)
	_leaves(crown, fork + Vector3(1.6, 3.9, -1.2), 3.4)
	var tree := Node3D.new()
	tree.name = "Oak"
	tree.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), at)
	add_child(tree)
	var trunk := wood.finish(tree, "Trunk", 0)
	trunk.add_to_group(&"too_thick")
	var top := MeshInstance3D.new()
	top.mesh = crown.to_mesh()
	top.material_override = BasinPaint.leaf(0.0, 0.0)
	top.set_meta(&"no_look", true)
	tree.add_child(top)
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.add_to_group(&"no_climb")
	solid.add_to_group(&"too_thick")
	add_child(solid)
	_trunk(solid, at, 1.05 * size, 6.0)


func _leaves(crown: BasinBuilder, at: Vector3, size: float) -> void:
	var green := Color(0.34, 0.50, 0.17).lerp(Color(0.48, 0.56, 0.18), _rng.randf())
	var rings: Array[PackedVector3Array] = []
	for level: Array in [[-0.42, 0.68], [0.0, 1.05], [0.42, 0.86], [0.74, 0.42]]:
		var ring := PackedVector3Array()
		for i in 8:
			ring.append(at + (Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * level[1] * _rng.randf_range(0.84, 1.16) + Vector3.UP * (level[0] + _rng.randf_range(-0.09, 0.09))) * size)
		rings.append(ring)
	for k in 3:
		for i in 8:
			var j := (i + 1) % 8
			var tone := green.lightened(0.05 * k + _rng.randf_range(-0.04, 0.05))
			crown.use(BasinPaint.GRASS, tone, tone)
			crown.open = [0.5, 0.75, 1.0][k]
			crown.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], (rings[k][i] + rings[k + 1][j]) / 2.0 - at)
	for i in 8:
		crown.tri(rings[3][i], rings[3][(i + 1) % 8], at + Vector3.UP * size * 0.9, Vector3.UP)
		crown.use(BasinPaint.GRASS, green.darkened(0.4), green.darkened(0.4))
		crown.open = 0.45
		crown.tri(rings[0][i], rings[0][(i + 1) % 8], at + Vector3.DOWN * size * 0.4, Vector3.DOWN)
		crown.use(BasinPaint.GRASS, green.lightened(0.14), green.lightened(0.14))
		crown.open = 1.0


func _plant_single(mesh: ArrayMesh, p: Vector2, size: float, thick: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = BasinPaint.land()
	part.set_meta(&"no_look", true)
	part.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), land.on(p.x, p.y, -0.2))
	add_child(part)
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.add_to_group(&"no_climb")
	solid.add_to_group(&"too_thick")
	add_child(solid)
	_trunk(solid, part.position, thick * size, 5.0)


# --- Low plants --------------------------------------------------------------------------

func _grow_grass() -> void:
	var kinds := {
		"grass": _tuft(1, 7, 0.55, 0.05, 0.3), "tall": _tuft(2, 9, 0.95, 0.06, 0.45), "reed": _tuft(3, 7, 1.9, 0.07, 0.35),
		"heather": _tuft(4, 9, 0.42, 0.10, 0.5), "flower": _flowers(Color(0.98, 0.95, 0.86), 5), "gold": _flowers(Color(1.0, 0.78, 0.2), 6), "violet": _flowers(Color(0.60, 0.46, 0.86), 7),
		"fern": _tuft(8, 8, 0.8, 0.16, 0.75)}
	var spots := {}
	var colors := {}
	for i in 30000:
		var p := Vector2(_rng.randf_range(-128, 150), _rng.randf_range(-165, 12))
		var block := land.block_at(p)
		var kind := ""
		var color := Color.WHITE
		var clumps := BasinPlan.noise(p.x * 4.0 + 200.0, p.y * 4.0)
		if block.is_empty():
			var stream := minf(BasinPlan.to_line(BasinPlan.STREAM, p) - 3.4, p.distance_to(Vector2(BasinPlan.POOL.x, BasinPlan.POOL.y)) - BasinPlan.POOL.z)
			var inland := BasinPlan.inland(p.x, p.y)
			if BasinPlan.HALL.grow(3.0).has_point(p) or inland < 9.0 or stream < 0.0 or BasinPlan.to_path(p) < 1.7:
				continue
			if stream < 1.8 and _rng.randf() < 0.7:
				kind = "reed"
				color = Color(0.42, 0.54, 0.22)
			elif p.distance_to(BasinPlan.YARD) < 19.0:
				if clumps < 0.12:
					continue
				kind = "tall"
			elif clumps < -0.12 and _rng.randf() < 0.75:
				continue
			else:
				kind = "tall" if clumps > 0.2 else "grass"
				if _rng.randf() < 0.055 and clumps > 0.0:
					kind = ["flower", "gold", "violet"][int(absf(BasinPlan.noise(p.x * 1.5, p.y * 1.5 + 90.0)) * 11.0) % 3]
			if color == Color.WHITE and not kind in ["flower", "gold", "violet"]:
				color = BasinPlan.grass(clampf((p.x - 30.0) / 190.0, 0.0, 0.4) + _rng.randf_range(0.0, 0.14)).lightened(0.07)
		elif block.name == "Bluff":
			if BasinPlan.beyond_river(p) or BasinPlan.to_line(BasinPlan.RIVER, p) < 6.5 or land.to_cliff(p) < 0.6 or _rng.randf() < 0.3:
				continue
			kind = "fern" if p.y < -108.0 and clumps > -0.05 else "grass"
			color = Color(0.28, 0.46, 0.18).lerp(Color(0.45, 0.50, 0.2), _rng.randf())
		elif block.name.begins_with("Foot"):
			continue
		else:
			if land.to_cliff(p) < 0.5 or _rng.randf() < block.dry * 0.55 or BasinLand.pale_at(block, p) > 0.4:
				continue
			kind = "heather" if block.dry > 0.3 and clumps > -0.05 and _rng.randf() < 0.75 else "grass"
			color = BasinPlan.grass(block.dry * 0.9 + _rng.randf_range(-0.08, 0.12))
			if kind == "heather":
				color = Color(0.62, 0.30, 0.42).lerp(Color(0.80, 0.42, 0.20), _rng.randf()) if block.dry < 0.9 else Color(0.62, 0.52, 0.42)
		if land.normal_at(p.x, p.y).y < 0.72:
			continue
		var size := _rng.randf_range(0.7, 1.35)
		var key := [kind, floori(p.x / CHUNK), floori(p.y / CHUNK)]
		spots.get_or_add(key, []).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.8, 1.2), size)), land.on(p.x, p.y, -0.04)))
		colors.get_or_add(key, []).append(color)
	var paint := BasinPaint.leaf(0.11)
	for key: Array in spots:
		_many(kinds[key[0]], spots[key], paint, 85.0, colors[key])


## Blades that lean out from one point.
func _tuft(seed_value: int, blades: int, tall: float, wide: float, spread: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / blades + rng.randf_range(-0.4, 0.4))
		var root := way * rng.randf_range(0.02, spread * 0.45)
		var tip := root + way * spread * rng.randf_range(0.4, 1.0) + Vector3.UP * tall * rng.randf_range(0.65, 1.1)
		var side := way.cross(Vector3.UP) * wide
		_leaf_corner(tool, root - side, 0.62, 0.0)
		_leaf_corner(tool, root + side, 0.62, 0.0)
		_leaf_corner(tool, tip, 1.12, 1.0)
	return tool.commit()


func _leaf_corner(tool: SurfaceTool, at: Vector3, shade: float, high: float, color := Color.WHITE) -> void:
	tool.set_color(Color(color.r * shade, color.g * shade, color.b * shade, lerpf(0.7, 1.0, high)))
	tool.set_normal(Vector3.UP)
	tool.set_uv(Vector2(0, high))
	tool.add_vertex(at)


func _flowers(color: Color, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var root := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45))
		var head := root + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.3, 0.55), rng.randf_range(-0.1, 0.1))
		_leaf_corner(tool, root + Vector3(0.02, 0, 0), 1.0, 0.0, Color(0.32, 0.46, 0.16))
		_leaf_corner(tool, root - Vector3(0.02, 0, 0), 1.0, 0.0, Color(0.32, 0.46, 0.16))
		_leaf_corner(tool, head, 1.0, 0.9, Color(0.36, 0.5, 0.18))
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
		for k in 4:
			_leaf_corner(tool, head, 0.9, 1.0, color)
			_leaf_corner(tool, head + lean * Vector3(0.085, 0.03, 0).rotated(Vector3.UP, TAU * k / 4.0), 1.0, 1.0, color)
			_leaf_corner(tool, head + lean * Vector3(0.085, 0.03, 0).rotated(Vector3.UP, TAU * (k + 0.8) / 4.0), 1.0, 1.0, color)
	return tool.commit()


func _many(mesh: Mesh, places: Array, paint: Material, seen_from: float, colors: Array = []) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = not colors.is_empty()
	many.mesh = mesh
	many.instance_count = places.size()
	var middle := Vector3.ZERO
	for place: Transform3D in places:
		middle += place.origin / places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i].translated(-middle))
		if not colors.is_empty():
			many.set_instance_color(i, colors[i])
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	part.material_override = paint
	part.position = middle
	part.set_meta(&"no_look", true)
	if seen_from > 0.0:
		part.visibility_range_end = seen_from
		part.visibility_range_end_margin = 12.0
		part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
