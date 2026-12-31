@tool
class_name ModelLand
extends Node3D
## The land of a map in the model viewer (scripts/shore.gd). A new map is a script that
## extends this one, a scene like scenes/shore.tscn with that script on Land, and a line
## in MAPS in the viewer.

const LEAVES := Color(0.20, 0.42, 0.26)
const WOOD := Color(0.50, 0.33, 0.20)

## Shown together with the names: the way through and the like. Not every map has it.
var marks: Node3D

var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


# --- What the viewer asks for -------------------------------------------------------

## The highest ground or rock at a point.
func surface(_x: float, _z: float) -> float:
	return 0.0


## How deep a point is under a river, 0 when it is not.
func river_depth(_p: Vector3) -> float:
	return 0.0


## Names to show on the model, and where.
func places() -> Dictionary:
	return {}


## A few lines about the map, for the corner of the screen.
func about() -> String:
	return ""


func on(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, surface(p.x, p.y) + up, p.y)


func _from_above(faces: TriangleMesh, x: float, z: float) -> float:
	var hit := faces.intersect_ray(Vector3(x, 500, z), Vector3.DOWN)
	return -INF if hit.is_empty() else hit.position.y


## Rounds the corners of a line and puts a point every few metres.
func _smooth(points: PackedVector2Array, every: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	var last := points.size() - 1
	for i in last:
		var a := points[i]
		var b := points[i + 1]
		var pieces := maxi(roundi(a.distance_to(b) / every), 1)
		for k in pieces:
			line.append(a.cubic_interpolate(b, points[i - 1] if i > 0 else a * 2.0 - b, points[i + 2] if i + 2 <= last else b * 2.0 - a, float(k) / pieces))
	line.append(points[last])
	return line


# --- Pieces to build with ------------------------------------------------------------

func _ribbon(title: String, points: PackedVector3Array, width: float, speed: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var gone := 0.0
	for i in points.size():
		if i > 0:
			gone += points[i].distance_to(points[i - 1])
		var along := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side := Vector3(-along.z, 0, along.x).normalized() * width / 2.0
		for s: float in [-1.0, 1.0]:
			tool.set_uv(Vector2((s + 1.0) / 2.0 * width, gone))
			tool.set_uv2(Vector2((s + 1.0) / 2.0, 0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(points[i] + side * s)
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/waterfall.gdshader")
	water.set_shader_parameter(&"speed", speed)
	water.set_shader_parameter(&"pixel", 0.5)
	var part := _mesh_part(title)
	part.mesh = tool.commit()
	part.material_override = water


func _tree(wood: FacetBuilder, foot: Vector3, size: float) -> void:
	wood.side_color = WOOD
	wood.top_color = WOOD
	wood.box(Transform3D(Basis.IDENTITY, foot + Vector3.UP * 1.6 * size), Vector3(0.45, 3.2, 0.45) * size)
	wood.side_color = LEAVES * _rng.randf_range(0.85, 1.25)
	wood.top_color = wood.side_color
	for cone: Vector3 in [Vector3(2.5, 2.1, 6.2), Vector3(1.8, 4.6, 8.8)]: # Radius, from and to.
		var turn := _rng.randf() * TAU
		for i in 6:
			var a := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / 6.0) * cone.x
			var b := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (i + 1) / 6.0) * cone.x
			var under := foot + Vector3.UP * cone.y * size
			wood.tri(under + a * size, under + b * size, foot + Vector3.UP * cone.z * size, a + b)
			wood.tri(under + a * size, under + b * size, under, Vector3.DOWN)


func _cable(lift: FacetBuilder, from: Vector3, to: Vector3, sag: float) -> void:
	var before := from
	for i in range(1, 9):
		var t := i / 8.0
		var p := from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		lift.box(Transform3D(Basis.looking_at(p - before), (p + before) / 2.0), Vector3(0.35, 0.35, p.distance_to(before)))
		before = p


func _part(title: String) -> Node3D:
	var part := get_node_or_null(title) as Node3D
	if part == null:
		part = Node3D.new()
		part.name = title
		add_child(part)
	return part


func _mesh_part(title: String) -> MeshInstance3D:
	var part := get_node_or_null(title) as MeshInstance3D
	if part == null:
		part = MeshInstance3D.new()
		part.name = title
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_meta(&"no_look", true)
		add_child(part)
	return part
