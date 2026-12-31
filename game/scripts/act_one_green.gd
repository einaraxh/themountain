class_name ActOneGreen
extends Node3D
## Draws what ActOneKit has noted down as plants: a few different ones of each kind, repeated
## all over in patches, so that hundreds cost little. Small ones are not drawn far away.

const PATCH := 36.0
## How many different ones there are, how far they are seen, and how thick the trunk is.
const KINDS := {
	"tuft": [4, 75.0, 0.0], "fern": [2, 85.0, 0.0], "bush": [2, 160.0, 0.0], "flowers": [3, 60.0, 0.0],
	"spruce": [3, 0.0, 0.42], "oak": [3, 0.0, 0.6], "birch": [3, 0.0, 0.24], "wood": [3, 0.0, 0.0],
}


static func grow(into: Node3D, plants: Dictionary) -> void:
	for what: String in plants:
		var kind: Array = KINDS[what]
		var shapes: Array[Mesh] = []
		for i in kind[0]:
			shapes.append(_one(what, i))
		var patches := {}
		var count := 0
		for at: Transform3D in plants[what]:
			var key := Vector3i(floori(at.origin.x / PATCH), floori(at.origin.z / PATCH), count % shapes.size())
			patches.get_or_add(key, []).append(at)
			count += 1
		for key: Vector3i in patches:
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = shapes[key.z]
			many.instance_count = patches[key].size()
			for i in many.instance_count:
				many.set_instance_transform(i, patches[key][i])
			var shown := MultiMeshInstance3D.new()
			shown.name = "%s_%d_%d_%d" % [what, key.x, key.y, key.z]
			shown.multimesh = many
			shown.material_override = TilePaint.surface()
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shown.visibility_range_end = kind[1]
			into.add_child(shown)
		if kind[2] > 0.0:
			var trunks := StaticBody3D.new()
			trunks.name = "Trunks_" + what
			trunks.set_meta(&"trunk", true)
			trunks.add_to_group(&"no_climb", true)
			for at: Transform3D in plants[what]:
				var shape := CollisionShape3D.new()
				var pole := CylinderShape3D.new()
				pole.radius = kind[2] * at.basis.get_scale().x
				pole.height = 4.0
				shape.shape = pole
				shape.position = at.origin + Vector3.UP * 1.9
				trunks.add_child(shape)
			into.add_child(trunks)


## One plant at the origin, in one mesh.
static func _one(what: String, which: int) -> Mesh:
	var kit := TileKit.new()
	kit.rng.seed = 20 + which
	for part: TileBuilder in [kit.b, kit.loose, kit.crowns]:
		part._rng.seed = 40 + which
	match what:
		"tuft": kit.loose.tuft(Vector3.ZERO, 1.0)
		"fern": kit.loose.fern(Vector3.ZERO, 1.0)
		"bush": kit.loose.bush(Vector3.ZERO, 1.0)
		"flowers": kit.loose.flowers(Vector3.ZERO, [Color(0.86, 0.83, 0.74), Color(0.52, 0.50, 0.74), Color(0.80, 0.66, 0.34)][which])
		"oak": kit.oak(Vector3.ZERO)
		"birch": kit.birch(Vector3.ZERO)
		"wood": _simple_spruce(kit.loose, which)
		_: kit.spruce(Vector3.ZERO)
	var all := TileBuilder.new(1)
	for part: TileBuilder in [kit.b, kit.loose, kit.crowns]:
		all._verts.append_array(part._verts)
		all._normals.append_array(part._normals)
		all._colors.append_array(part._colors)
		all._uvs.append_array(part._uvs)
		all._what.append_array(part._what)
		all._more.append_array(part._more)
	return all.to_mesh()


## For the woods far away: three skirts and a trunk.
static func _simple_spruce(b: TileBuilder, which: int) -> void:
	b.use(TilePaint.BARK)
	var ring := PackedVector2Array([Vector2(0.4, 0), Vector2(0, 0.4), Vector2(-0.4, 0), Vector2(0, -0.4)])
	b.bar(Vector3(0, -0.5, 0), Vector3(0, 3, 0), ring)
	for k in 3:
		var low := 1.8 + k * 2.6
		var wide := 2.7 - k * 0.72
		b.use(TilePaint.NEEDLES, Color.WHITE * (0.82 + 0.16 * k))
		for i in 7:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0 + k + which)
			var c := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 7.0 + k + which)
			var hem := Vector3.UP * (low - 0.45 * float(i % 2))
			b.tri(a * wide + hem, c * wide + Vector3.UP * (low - 0.45 * float((i + 1) % 7 % 2)), Vector3.UP * (low + 4.4), a + c + Vector3.UP)
