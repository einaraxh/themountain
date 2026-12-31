extends SceneTree
## From the game folder: godot --headless -s map_tools/bake_act_1_stage_2.gd

const SOURCE := preload("res://maps/act_1_stage_2.tscn")
const EDITABLE_LAND := preload("res://scripts/layer_land.gd")
const BAKED_LAND := preload("res://scripts/baked_layer_land.gd")
const CaveJoin := preload("res://map_tools/bake_cave_join.gd")
const OUTPUT := "res://maps/act_1_stage_2_baked.scn"

var _join: CaveJoin
var _cave_ropes: Node3D
var _terrain_meshes := {}


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	print("Building the Stage 1 terrain layout and Spider Cave meshes")
	var map: PlatformMap = SOURCE.instantiate()
	root.add_child(map)
	# The base ropes and the CSG water finish after the terrain.
	await process_frame
	var bases: BaseRopes = map.get_node("BaseRopes")
	while bases.get_child_count(true) == 0:
		await process_frame

	var cave: CaveMap = map.get_node("SpiderCave")
	print("Joining Spider Cave to the Stage 2 terrain")
	_join = CaveJoin.new(cave)
	_join.add_threshold(map)
	_cave_ropes = cave.ropes
	for body in cave.climbs:
		body.add_to_group(&"climbable", true)
	for body in cave.solids:
		body.add_to_group(&"no_climb", true)
		body.add_to_group(&"walkable", true)
	for body in cave.grounds:
		body.add_to_group(&"cave_floor", true)

	var baked := Node3D.new()
	baked.name = "Land"
	baked.set_script(BAKED_LAND)
	var names := {}
	for mark: Marker3D in map.get_node("Names").get_children():
		var height := map.ground(mark.position.x, mark.position.z)
		names["%s, %d m" % [mark.name, roundi(height)]] = Vector3(mark.position.x, height + 5.0, mark.position.z)
	for mark: Marker3D in cave.get_node("Names").get_children():
		names[String(mark.name)] = cave.transform * mark.position
	baked.set(&"names", names)
	baked.set(&"cave_to_world", cave.transform)
	baked.set(&"cave_bounds", (cave.skin_body.get_child(0) as MeshInstance3D).get_aabb())
	baked.set(&"starting_surface", map.ground(0, -3))
	var marks := Node3D.new()
	marks.name = "Marks"
	baked.add_child(marks)
	marks.owner = baked
	for child: Node3D in map.get_children(true):
		if child is MapPlatform and child.skin and child.skin.mesh is ArrayMesh:
			_terrain_meshes[child.skin] = _join.cut(child.skin.mesh, child.skin.global_transform)
	for child: Node3D in map.get_children(true):
		if child == cave:
			_copy(cave, baked, baked)
			var cave_marks := Node3D.new()
			cave_marks.name = "SpiderCave"
			cave_marks.transform = cave.transform
			marks.add_child(cave_marks)
			cave_marks.owner = baked
			_copy(cave.ropes, cave_marks, baked)
		elif child is LedgeRopes or child is BaseRopes or child is RuleMarks:
			_copy(child, marks, baked)
		else:
			_copy(child, baked, baked)
	var scene := PackedScene.new()
	var result := scene.pack(baked)
	if result == OK:
		result = ResourceSaver.save(scene, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	baked.free()
	if result != OK:
		push_error("Act 1 stage 2 bake failed: %s" % error_string(result))
	else:
		print("Baked Act 1 stage 2 to ", OUTPUT)
	quit(result)


func _copy(source: Node3D, parent: Node3D, owner_node: Node3D) -> void:
	if not source.visible or source is CollisionShape3D and source.disabled:
		return
	if source == _cave_ropes and owner_node.get_node_or_null("Marks/SpiderCave") != parent:
		return
	var piece: Node3D
	if source is CSGShape3D and not source is MapArea and not (source is MapPlatform and source.solid):
		var mesh: ArrayMesh = source.bake_static_mesh()
		if mesh and mesh.get_surface_count() > 0:
			var visual := MeshInstance3D.new()
			visual.mesh = mesh
			piece = visual
	elif source is MeshInstance3D and source.mesh or source is CollisionShape3D and source.shape or source is StaticBody3D or source is Label3D:
		piece = source.duplicate(0)
		for child in piece.get_children(true):
			child.free()
	if piece == null:
		piece = Node3D.new()
	if source is MeshInstance3D and _terrain_meshes.has(source):
		piece.mesh = _terrain_meshes[source]
	elif source is CollisionShape3D and source.shape is ConcavePolygonShape3D:
		var platform := source.get_parent().get_parent() as MapPlatform
		if platform and _terrain_meshes.has(platform.skin):
			var cut_mesh: ArrayMesh = _terrain_meshes[platform.skin]
			if cut_mesh != platform.skin.mesh:
				if cut_mesh.get_surface_count() == 0:
					piece.free()
					return
				var shape := cut_mesh.create_trimesh_shape()
				shape.backface_collision = source.shape.backface_collision
				piece.shape = shape
	piece.name = source.name
	piece.transform = source.transform
	if piece is GeometryInstance3D:
		piece.set_meta(&"no_look", true)
		var parent_node := source.get_parent()
		if parent_node is StaticBody3D and parent_node.get_parent() is MapClimb:
			var climb := parent_node.get_parent() as MapClimb
			if climb.loose and source == climb.skin():
				piece.set_meta(&"loose_climb_foot", EDITABLE_LAND.climb_foot(climb.get_parent().get_parent(), climb))
	parent.add_child(piece, true)
	piece.owner = owner_node
	if piece is StaticBody3D:
		for group in source.get_groups():
			if not String(group).begins_with("_"):
				piece.add_to_group(group, true)
		var source_parent := source.get_parent()
		if source_parent is MapClimb:
			piece.add_to_group(&"climbable", true)
		elif source_parent is MapPlatform or source_parent is MapArea or source_parent is MapSlopes:
			piece.add_to_group(&"no_climb", true)
			piece.add_to_group(&"walkable", true)
	for child in source.get_children(true):
		# The rough CSG builders and editor handles are replaced by the generated
		# mesh and collision. Only their sibling geometry should be copied.
		if child is Node3D and not (child is CSGShape3D and source is CSGShape3D):
			_copy(child, piece, owner_node)
	if piece.get_class() == "Node3D" and piece.get_child_count() == 0:
		piece.free()
