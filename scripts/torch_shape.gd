extends RefCounted
## The model of a torch: a wooden shaft, a head wrapped in tarred cloth, and fire cut like the
## one at the mountain gate. Its foot is the origin and it points up.

const LENGTH := 0.62
## Where the fire sits, from the foot.
const FIRE := 0.72

const WOOD := Color(0.40, 0.26, 0.15)
const CLOTH := Color(0.20, 0.15, 0.12)
const IRON := Color(0.24, 0.24, 0.27)


static func paint(color: Color) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.roughness = 1.0
	made.metallic_specular = 0.0
	return made


static func part(under: Node3D, mesh: Mesh, at: Transform3D, look: Material) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.transform = at
	made.material_override = look
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(made)
	return made


static func rod(low: float, high: float, tall: float, sides := 6) -> CylinderMesh:
	var made := CylinderMesh.new()
	made.bottom_radius = low
	made.top_radius = high
	made.height = tall
	made.radial_segments = sides
	made.rings = 0
	return made


static func box(size: Vector3) -> BoxMesh:
	var made := BoxMesh.new()
	made.size = size
	return made


## Shaft and head. `look` paints both in one material, for the outline.
static func stick(under: Node3D, look: Material = null) -> void:
	part(under, rod(0.032, 0.042, LENGTH), Transform3D(Basis.IDENTITY, Vector3.UP * LENGTH / 2.0), look if look else paint(WOOD))
	part(under, rod(0.055, 0.082, 0.19), Transform3D(Basis.IDENTITY, Vector3.UP * (LENGTH - 0.02)), look if look else paint(CLOTH))


## The iron that holds it to a wall. +Z is out from the rock, and the torch goes through `ring`.
static func bracket(under: Node3D, ring: Vector3, look: Material = null) -> void:
	var iron := look if look else paint(IRON)
	part(under, box(Vector3(0.14, 0.30, 0.17)), Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.05)), iron)
	part(under, box(Vector3(0.045, 0.045, ring.z)), Transform3D(Basis.IDENTITY, Vector3(0, ring.y, ring.z / 2.0)), iron)
	part(under, rod(0.07, 0.07, 0.06), Transform3D(Basis.IDENTITY, ring), iron)


## A few stones round its foot, on a floor.
static func stones(under: Node3D, look: Material = null) -> void:
	var grey := look if look else paint(Color(0.42, 0.41, 0.41))
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		var size := 0.15 + 0.03 * float(i % 3)
		part(under, box(Vector3(size, size * 0.8, size)), Transform3D(Basis.from_euler(Vector3(0.3 * i, 1.1 * i, 0.2)), way * 0.13 + Vector3.UP * 0.05), grey)


static func fire(under: Node3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Where each tongue stands, how wide and high it is, and its own time.
	for one: Array in [[Vector3(0, 0, 0), 0.085, 0.44, 0.13], [Vector3(0.05, 0, 0.02), 0.055, 0.30, 0.47],
			[Vector3(-0.04, 0, 0.04), 0.05, 0.27, 0.71], [Vector3(-0.01, 0, -0.05), 0.055, 0.32, 0.92]]:
		_tongue(tool, one[0], one[1], one[2], one[3])
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/flame.gdshader")
	var made := part(under, tool.commit(), Transform3D(Basis.IDENTITY, Vector3.UP * (LENGTH + 0.02)), look)
	made.set_meta(&"no_look", true)


static func _tongue(tool: SurfaceTool, at: Vector3, wide: float, high: float, own: float) -> void:
	const SIDES := 5
	# Narrow at the foot, widest low down, pointed at the tip.
	var rows := [Vector2(0.55, 0.0), Vector2(1.0, 0.28), Vector2(0.62, 0.62), Vector2(0.0, 1.0)]
	for side in SIDES:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * side / SIDES)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (side + 1) / SIDES)
		for row in rows.size() - 1:
			var low: Vector2 = rows[row]
			var top: Vector2 = rows[row + 1]
			for corner: Array in [[a, low], [b, low], [b, top], [a, low], [b, top], [a, top]]:
				tool.set_color(Color(own, clampf(high * 0.6, 0.0, 1.0), float(side % 2)))
				tool.set_uv(Vector2(0, corner[1].y))
				tool.add_vertex(at + corner[0] * wide * corner[1].x + Vector3.UP * high * corner[1].y)
