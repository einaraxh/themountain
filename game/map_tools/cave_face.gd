@tool
class_name CaveFace
extends Node3D
## The flat outside of a CaveMap: level ground, and a wall that stands on it with the cave's mouth in
## it. This node is where the two meet, and its blue arrow (Z) points out of the wall. The mouth is a
## CaveOpening under it. In a real map a bluff takes its place.

@export var width := 60.0
@export var height := 20.0
## Metres of ground in front of the wall. Use zero to meet a terrain edge at the mouth.
@export var ground := 40.0
## Metres of bluff behind it. It is only an empty shell, so let it reach past the whole cave: nothing of
## it may cross a tunnel.
@export var depth := 170.0

const UNDER := 4.0
const GROUND := CavePart.FLOOR


func opening() -> CaveOpening:
	for one in get_children():
		if one is CaveOpening and one.visible:
			return one
	return null


## The edge that the first floor of the cave begins at.
func edge() -> CaveFloor.Edge:
	return CaveFloor.Edge.new(transform * Vector3(opening().position.x, 0, 0), transform.basis.x.normalized())


## The wall with a hole in it. `rim` is the edge of the cave's skin, on the map.
func build_wall(rim: PackedVector3Array, spacing: float) -> CavePart:
	var hole := PackedVector2Array()
	var into := transform.affine_inverse()
	for p in rim:
		var q := into * p
		hole.append(Vector2(q.x, q.y))
	# A hair uneven: Godot leaves triangles out of a perfect grid.
	var chance := RandomNumberGenerator.new()
	chance.seed = 1
	var points := hole.duplicate()
	var columns := roundi(width / spacing)
	var rows := roundi((height + UNDER) / spacing)
	for x in columns + 1:
		for y in rows + 1:
			var p := Vector2(lerpf(-width / 2.0, width / 2.0, float(x) / columns), lerpf(-UNDER, height, float(y) / rows))
			var hair := Vector2(chance.randf_range(-0.03, 0.03), chance.randf_range(-0.03, 0.03)) * spacing
			p += Vector2(hair.x if x > 0 and x < columns else 0.0, hair.y if y > 0 and y < rows else 0.0)
			if hole.is_empty() or not Geometry2D.is_point_in_polygon(p, hole) and far(p, hole) > spacing * 0.5:
				points.append(p)
	var part := CavePart.new()
	part.color = CavePart.ROCK
	var order := Geometry2D.triangulate_delaunay(points)
	for i in range(0, order.size(), 3):
		var a := points[order[i]]
		var b := points[order[i + 1]]
		var c := points[order[i + 2]]
		if not hole.is_empty() and Geometry2D.is_point_in_polygon((a + b + c) / 3.0, hole):
			continue
		part.tri(_on_map(a), _on_map(b), _on_map(c), transform.basis.z)
	return part


func _on_map(p: Vector2) -> Vector3:
	return transform * Vector3(p.x, p.y, 0.0)


static func far(p: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for i in line.size():
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i]).distance_to(p))
	return best


func build_ground(spacing: float) -> CavePart:
	var part := CavePart.new()
	part.color = GROUND
	part.sheet(_grid(Vector3(-width / 2.0, 0, 0), Vector3(width, 0, 0), Vector3(0, 0, ground), spacing), transform.basis.y)
	return part


## Its top, sides and back.
func build_bluff(spacing: float) -> CavePart:
	var part := CavePart.new()
	part.color = GROUND
	var half := width / 2.0
	# A shell above the ground only.
	part.sheet(_grid(Vector3(-half, height, 0), Vector3(width, 0, 0), Vector3(0, 0, -depth), spacing), transform.basis.y)
	part.color = CavePart.ROCK
	for side: float in [-half, half]:
		part.sheet(_grid(Vector3(side, 0, 0), Vector3(0, 0, -depth), Vector3(0, height, 0), spacing), transform.basis.x * side)
	part.sheet(_grid(Vector3(-half, 0, -depth), Vector3(width, 0, 0), Vector3(0, height, 0), spacing), -transform.basis.z)
	return part


func _grid(corner: Vector3, one: Vector3, other: Vector3, spacing: float) -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	var many := maxi(roundi(one.length() / spacing), 1)
	var rows := maxi(roundi(other.length() / spacing), 1)
	for i in rows + 1:
		var line := PackedVector3Array()
		for k in many + 1:
			line.append(transform * (corner + other * i / rows + one * k / many))
		lines.append(line)
	return lines


func state() -> Array:
	return [transform, width, height, ground, depth, opening().state() if opening() else []]
