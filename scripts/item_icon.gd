class_name ItemIcon
extends RefCounted
## Pictures of things for the bar and the pack, made from their own 3D models: seen
## from the side without perspective, with a black line around every part. A new or
## changed model gets a new picture by itself.

const PIXELS := 192
## Width of the black line, as a share of the picture.
const LINE := 0.026
const MARGIN := 0.03
## Turned a little towards the viewer, and long things lie across the corners.
const TURN := 24.0
const TIP := 16.0
const LEAN := 40.0

static var _made := {}


## `model` is called for the model the first time. If that is not part of the game world,
## it is thrown away afterwards.
static func of(title: String, model: Callable) -> Texture2D:
	if not _made.has(title):
		var blank := Image.create_empty(PIXELS, PIXELS, true, Image.FORMAT_RGBA8)
		_made[title] = ImageTexture.create_from_image(blank)
		_render(_made[title], model.call())
	return _made[title]


static func _render(into: ImageTexture, model: Node3D) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if not model.is_inside_tree():
		# Some models build themselves when they enter the tree.
		model.visible = false
		tree.root.add_child(model)
		_photograph(into, model, tree)
		model.queue_free()
	else:
		_photograph(into, model, tree)


static func _photograph(into: ImageTexture, model: Node3D, tree: SceneTree) -> void:
	var parts: Array[Dictionary] = []
	_collect(model, Transform3D.IDENTITY, parts)
	var size := _bounds(parts, Basis.IDENTITY).size
	var turn := Basis(Vector3.RIGHT, deg_to_rad(TIP)) * Basis(Vector3.UP, deg_to_rad(TURN - 90.0))
	if size.z > size.y * 1.5:
		turn = Basis(Vector3.BACK, deg_to_rad(LEAN)) * turn
	elif size.y > maxf(size.x, size.z) * 1.7:
		turn = Basis(Vector3.BACK, deg_to_rad(-LEAN)) * turn
	var box := _bounds(parts, turn)
	var whole := maxf(box.size.x, box.size.y) / (1.0 - 2.0 * (LINE + MARGIN))

	var studio := SubViewport.new()
	studio.size = Vector2i(PIXELS, PIXELS)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	var stand := Node3D.new()
	stand.basis = turn
	studio.add_child(stand)
	for part in parts:
		_add(stand, part.mesh, part.at, part.paint)
		_add(stand, _outline(part.mesh, part.at, whole * LINE), Transform3D.IDENTITY, _ink())
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = whole
	camera.position = box.get_center() + Vector3.BACK * (box.size.z / 2.0 + 1.0)
	camera.far = box.size.z + 2.0
	var air := Environment.new()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.8, 0.86, 1.0)
	air.ambient_light_energy = 0.75
	camera.environment = air
	studio.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.5, 0.0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.85)
	studio.add_child(sun)
	tree.root.add_child.call_deferred(studio)

	# The picture is there once the next frame or two have been drawn.
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := studio.get_texture().get_image()
	studio.queue_free()
	if picture and not picture.is_empty():
		picture.convert(Image.FORMAT_RGBA8)
		picture.fix_alpha_edges()
		picture.generate_mipmaps()
		into.update(picture)


## Every solid part of the model with its colour, placed from the model's own middle.
static func _collect(node: Node, at: Transform3D, parts: Array[Dictionary]) -> void:
	var solid := node as MeshInstance3D
	if solid and solid.mesh:
		var look := solid.material_override
		if solid.has_meta(&"normal_material"):
			look = solid.get_meta(&"normal_material") # The graphics style has painted it over.
		for surface in solid.mesh.get_surface_count():
			var plain := (look if look else solid.get_active_material(surface)) as StandardMaterial3D
			if plain and plain.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				parts.append({"mesh": _one_surface(solid.mesh, surface), "at": at, "paint": _paint(plain)})
	for child in node.get_children():
		var body := child as Node3D
		if body and body.visible and not body.top_level and not body is Tool:
			_collect(body, at * body.transform, parts)


static func _one_surface(mesh: Mesh, surface: int) -> ArrayMesh:
	var all := mesh.surface_get_arrays(surface)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
		shape[kind] = all[kind]
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape)
	return one


static func _paint(plain: StandardMaterial3D) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	# A little brighter than in the game, or dark iron would drown in the black lines.
	paint.albedo_color = plain.albedo_color.lightened(0.12)
	paint.vertex_color_use_as_albedo = plain.vertex_color_use_as_albedo
	paint.vertex_color_is_srgb = plain.vertex_color_is_srgb
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	paint.emission_enabled = plain.emission_enabled
	paint.emission = plain.emission
	paint.emission_energy_multiplier = plain.emission_energy_multiplier
	return paint


static func _ink() -> StandardMaterial3D:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color.BLACK
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	return ink


static func _add(stand: Node3D, mesh: Mesh, at: Transform3D, paint: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = at
	part.material_override = paint
	part.set_meta(&"no_look", true)
	stand.add_child(part)


static func _bounds(parts: Array[Dictionary], turn: Basis) -> AABB:
	var box := AABB()
	var first := true
	for part in parts:
		for point: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var spot: Vector3 = turn * (part.at * point)
			box = AABB(spot, Vector3.ZERO) if first else box.expand(spot)
			first = false
	return box


## The same shape, a little fatter, of which only the far side is drawn: that leaves a
## line around it. Corners move as one, or the line would break at sharp edges.
static func _outline(mesh: Mesh, at: Transform3D, width: float) -> ArrayMesh:
	var shape := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
	var order := PackedInt32Array()
	if shape[Mesh.ARRAY_INDEX] != null:
		order = shape[Mesh.ARRAY_INDEX]
	if order.is_empty():
		order = PackedInt32Array(range(points.size()))
	var sides := {} # The different ways the faces around each corner look.
	var corners := PackedVector3Array()
	for i in range(0, order.size() - 2, 3):
		var three := PackedVector3Array()
		for k in 3:
			three.append((at * points[order[i + k]]).snappedf(0.0001))
		var out := (three[2] - three[0]).cross(three[1] - three[0]).normalized()
		if out == Vector3.ZERO:
			continue
		for spot in three:
			corners.append(spot)
			var known: Array = sides.get_or_add(spot, [])
			if not known.any(func(way: Vector3) -> bool: return way.dot(out) > 0.98):
				known.append(out)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot in corners:
		var way := Vector3.ZERO
		for out: Vector3 in sides[spot]:
			way += out
		way = way.normalized()
		var least := 1.0
		for out: Vector3 in sides[spot]:
			least = minf(least, way.dot(out))
		tool.add_vertex(spot + way * width / maxf(least, 0.55))
	return tool.commit()
