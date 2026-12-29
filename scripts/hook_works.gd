class_name HookWorks
extends RefCounted
## Plain shapes for the machinery of the quarry, all in the matte paint of the map.


static func paint(color: Color) -> ShaderMaterial:
	return MapPlatform.matte(color, color.darkened(0.18))


static func _put(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = paint(color)
	part.set_meta(&"no_look", true)
	parent.add_child(part)
	return part


static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _put(parent, mesh, at, color)


static func drum(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, sides := 14) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return _put(parent, mesh, at, color)


## A straight beam from one place to another.
static func beam(parent: Node3D, from: Vector3, to: Vector3, thick: float, color: Color) -> MeshInstance3D:
	var part := box(parent, Vector3.ZERO, Vector3(1, 1, 1), color)
	stretch(part, from, to, thick)
	return part


## For cables, that change all the time.
static func stretch(part: MeshInstance3D, from: Vector3, to: Vector3, thick: float) -> void:
	var way := to - from
	if way.length() < 0.01:
		return
	var turn := Basis.looking_at(way.normalized(), Vector3.RIGHT if absf(way.normalized().y) > 0.95 else Vector3.UP)
	part.transform = Transform3D(turn * Basis.from_scale(Vector3(thick, thick, way.length())), (from + to) / 2.0)


## Lying down, with `teeth` of twelve.
static func cog(parent: Node3D, radius: float, thick: float, color: Color, teeth := 12) -> void:
	drum(parent, Vector3.ZERO, radius * 0.86, thick, color)
	drum(parent, Vector3.ZERO, radius * 0.25, thick + 0.2, color.darkened(0.4))
	for i in teeth:
		var turn := Basis(Vector3.UP, TAU * (i + 1) / 12.0)
		var tooth := box(parent, turn * Vector3(radius, 0, 0), Vector3(0.55, thick, 0.42), color.darkened(0.12))
		tooth.basis = turn


static func solid(parent: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position = at
	parent.add_child(shape)


## A box to stand on or walk into.
static func block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.add_to_group(&"no_climb")
	solid(body, Vector3.ZERO, size)
	box(body, Vector3.ZERO, size, color)
	parent.add_child(body)
	return body


## A deck that moves, its top at the body's own height.
static func deck(parent: Node3D, at: Vector3, size: Vector2, color: Color) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.position = at
	body.add_to_group(&"no_climb")
	solid(body, Vector3.DOWN * 0.3, Vector3(size.x, 0.6, size.y))
	for i in 5:
		box(body, Vector3((i - 2) * size.x / 5.0, -0.3, 0), Vector3(size.x / 5.0 - 0.12, 0.6, size.y), color.darkened(0.1 * (i % 2)))
	parent.add_child(body)
	return body


## A sheet of falling water. Turns up its flat side towards the pit.
static func fall(parent: Node3D, from: Vector3, to: Vector3, width: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (to - from).cross(Vector3.BACK).normalized() * width / 2.0
	var long := from.distance_to(to)
	var corners := [[from - side, 0.0, 0.0], [from + side, 1.0, 0.0], [to + side, 1.0, long], [to - side, 0.0, long]]
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_uv(Vector2(corners[i][1] * width, corners[i][2]))
		tool.set_uv2(Vector2(corners[i][1], 0))
		tool.set_normal(Vector3.BACK)
		tool.add_vertex(corners[i][0])
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/waterfall.gdshader")
	water.set_shader_parameter(&"pixel", 0.3)
	part.material_override = water
	part.set_meta(&"no_look", true)
	parent.add_child(part)
	return part
