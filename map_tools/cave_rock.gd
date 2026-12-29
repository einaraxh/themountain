@tool
class_name CaveRock
extends Path3D
## A rock of its own inside a CaveMap: a pillar out of a pit, a bridge, a boulder, or one that hangs from
## the roof. The curve is its closed outline seen from above, and this node is the level he stands on.
## Hanging, this node is the lowest face. Let it reach into the rock where it meets a wall or a roof.

## Its sides, from the outline and on: metres away from the level of this node, and how large it is there
## as a share of the outline. Below 1 first and then more gives an overhanging lip.
@export var sides: PackedVector2Array = [Vector2(2, 0.92), Vector2(6, 0.8), Vector2(45, 0.9)]
@export var hangs := false
@export var color := CavePart.LEDGE
## The colour of what he walks on, if it is not the same.
@export var top_color := Color(0, 0, 0, 0)
## How uneven it is, in metres: the outline a little, and the sides with swells and slabs. The level he
## stands on stays flat.
@export_range(0.0, 3.0, 0.05) var roughness := 0.0
@export var chance := 1
## A rope round the edge, as on a ledge.
@export var roped := true


## The outline on the map, evenly divided.
func outline(spacing: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	if curve == null or curve.point_count < 3:
		return found
	var length := curve.get_baked_length()
	var many := maxi(roundi(length / spacing), 8)
	var middle := _middle()
	var relief := _relief()
	for i in many:
		var p := transform * curve.sample_baked(length * i / many, true)
		p.y = position.y
		if relief:
			p += middle.direction_to(p) * clampf(relief.bulge(p * Vector3(1, 0, 1)), -1.0, 1.0) * 0.8
		found.append(p)
	return found


func _middle() -> Vector3:
	var sum := Vector3.ZERO
	for i in curve.point_count - 1:
		sum += transform * curve.get_point_position(i)
	sum /= curve.point_count - 1
	return Vector3(sum.x, position.y, sum.z)


func _relief() -> CaveShape.Hollow:
	if roughness <= 0.0:
		return null
	var made := CaveShape.Hollow.new()
	made.roughen(roughness, chance, clampf(curve.get_baked_length() / 40.0, 0.5, 1.6))
	return made


## Whether a place lies on it, as seen from above.
func covers(p: Vector3) -> bool:
	var edge := PackedVector2Array()
	for q in outline(CaveMap.SIZE):
		edge.append(Vector2(q.x, q.z))
	return edge.size() > 2 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), edge)


func build(shape: CaveShape, spacing: float) -> CavePart:
	var part := CavePart.new(shape)
	part.color = color
	var line := outline(spacing)
	if line.is_empty():
		return part
	var middle := Vector3.ZERO
	for p in line:
		middle += p / line.size()
	var away := Vector3.UP if hangs else Vector3.DOWN
	var relief := _relief()
	if top_color.a > 0.0:
		part.color = top_color
	_face(part, line, -away, spacing)
	part.color = color
	var before := line
	var from := Vector2(0, 1)
	for side in sides:
		var rows := maxi(roundi((side.x - from.x) / spacing), 1)
		for k in range(1, rows + 1):
			var at := from.lerp(side, float(k) / rows)
			var ring := PackedVector3Array()
			for p in line:
				var q := middle + (p - middle) * at.y + away * at.x
				if relief:
					q += middle.direction_to(p) * relief.bulge(q) * smoothstep(0.0, 2.0, at.x)
				ring.append(q)
			for i in line.size():
				var out := (before[i] + before[i - 1]) / 2.0 - middle
				out.y = 0.0
				part.quad(before[i - 1], before[i], ring[i], ring[i - 1], out)
			before = ring
		from = side
	if relief:
		part.round_off(relief)
	return part


func _face(part: CavePart, line: PackedVector3Array, out: Vector3, spacing: float) -> void:
	var edge := PackedVector2Array()
	for p in line:
		edge.append(Vector2(p.x, p.z))
	CaveFloor.fill(part, edge, position.y, spacing, out)


func state() -> Array:
	return [transform, sides, hangs, color, top_color, roughness, chance, roped, curve.get_baked_points() if curve else null]
