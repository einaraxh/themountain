@tool
class_name ProfileMesh
extends MeshInstance3D
## A flat shape cut out of a plank, such as a gun stock. Draw its side view in `profile`:
## x is forwards and y is up, in metres.

@export var profile: PackedVector2Array = []:
	set(value):
		profile = value
		_build()
## How thick the plank is, in metres.
@export var thickness := 0.06:
	set(value):
		thickness = value
		_build()


func _build() -> void:
	mesh = null
	var corners := Geometry2D.triangulate_polygon(profile)
	if corners.is_empty():
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		for i in range(0, corners.size(), 3):
			_triangle(tool, _at(corners[i], side), _at(corners[i + 1], side), _at(corners[i + 2], side), Vector3(side, 0, 0))
	var clockwise := Geometry2D.is_polygon_clockwise(profile)
	for i in profile.size():
		var next := (i + 1) % profile.size()
		var along := profile[next] - profile[i]
		var out := Vector3(0, along.x, along.y).normalized() * (1.0 if clockwise else -1.0)
		_triangle(tool, _at(i, 1.0), _at(next, 1.0), _at(next, -1.0), out)
		_triangle(tool, _at(i, 1.0), _at(next, -1.0), _at(i, -1.0), out)
	mesh = tool.commit()


func _at(corner: int, side: float) -> Vector3:
	return Vector3(side * thickness / 2.0, profile[corner].y, -profile[corner].x)


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	# Godot shows the side from which the corners go clockwise.
	var points := [a, b, c] if (b - a).cross(c - a).dot(out) < 0.0 else [a, c, b]
	for point: Vector3 in points:
		tool.set_normal(out)
		tool.add_vertex(point)
