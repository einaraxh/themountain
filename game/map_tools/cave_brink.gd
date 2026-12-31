@tool
class_name CaveBrink
extends Path3D
## Where the floor of a CaveRoom breaks off into a pit. Put it under the room (kind FLOOR) and draw the
## edge, straight from point to point, with the pit on the far side of it from the room's middle. The
## first and last point stay a little out from the walls of the pit: from there it goes on into the rock.

## Metres the wall below the edge goes down.
@export var height := 45.0

## The edge once the floor has been laid, on the map.
var row := PackedVector3Array()


func _corners() -> PackedVector3Array:
	var room: CaveRoom = get_parent()
	var found := PackedVector3Array()
	for i in curve.point_count:
		var p := room.transform * (transform * curve.get_point_position(i))
		found.append(Vector3(p.x, room.low(), p.z))
	return found


func _lengthened(shape: CaveShape, down: float) -> PackedVector3Array:
	var line := _corners()
	var last := line.size() - 1
	for ends: Vector2i in [Vector2i(0, 1), Vector2i(last, last - 1)]:
		var p := line[ends.x]
		var way := (p - line[ends.y]).normalized()
		var close := shape.near(p + Vector3.DOWN * down, CaveFloor.MOST)
		line[ends.x] = p + way * close.into_rock(p + Vector3.DOWN * down, way, CaveFloor.margin_in(shape), CaveFloor.MOST)
	return line


func lay(shape: CaveShape, spacing: float) -> void:
	row = _divide(_lengthened(shape, 0.0), _pieces(shape, spacing))


func _pieces(shape: CaveShape, spacing: float) -> PackedInt32Array:
	var line := _lengthened(shape, 0.0)
	var many := PackedInt32Array()
	for i in range(1, line.size()):
		many.append(maxi(roundi(line[i].distance_to(line[i - 1]) / spacing), 1))
	return many


func _divide(line: PackedVector3Array, pieces: PackedInt32Array) -> PackedVector3Array:
	var found := PackedVector3Array([line[0]])
	for i in pieces.size():
		for k in range(1, pieces[i] + 1):
			found.append(line[i].lerp(line[i + 1], float(k) / pieces[i]))
	return found


## Metres from the middle of the floor to the edge, level and in one direction, or INF.
func far(centre: Vector3, way: Vector3) -> float:
	var from := Vector2(centre.x, centre.z)
	var to := from + Vector2(way.x, way.z) * 1000.0
	var best := INF
	for i in range(1, row.size()):
		var hit: Variant = Geometry2D.segment_intersects_segment(from, to, Vector2(row[i - 1].x, row[i - 1].z), Vector2(row[i].x, row[i].z))
		if hit != null:
			best = minf(best, from.distance_to(hit))
	return best


func build(shape: CaveShape, spacing: float) -> CavePart:
	var part := CavePart.new(shape)
	var room: CaveRoom = get_parent()
	var pieces := _pieces(shape, spacing)
	var rows := maxi(roundi(height / spacing), 1)
	var before := row
	var relief: CaveShape.Hollow
	if room.roughness > 0.0:
		relief = CaveShape.Hollow.new()
		relief.roughen(room.roughness, room.chance + 5, room._large())
	for k in range(1, rows + 1):
		var down := height * k / rows
		var line := _divide(_lengthened(shape, down), pieces)
		for i in line.size():
			line[i].y -= down
		if relief:
			var moved := line.duplicate()
			for i in line.size():
				var out := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).cross(Vector3.UP).normalized()
				if out.dot(line[i] - room.position) < 0.0:
					out = -out
				moved[i] += out * relief.bulge(line[i]) * smoothstep(0.0, 3.0, down)
			line = moved
		for i in range(1, line.size()):
			var out := (line[i] - line[i - 1]).cross(Vector3.UP)
			if out.dot(line[i] - room.position) < 0.0:
				out = -out
			part.quad(before[i - 1], before[i], line[i], line[i - 1], out)
		before = line
	if relief:
		part.round_off(relief)
	return part


func state() -> Array:
	return [transform, height, curve.get_baked_points() if curve else null]


func _get_configuration_warnings() -> PackedStringArray:
	return [] if get_parent() is CaveRoom else PackedStringArray(["A brink belongs under a CaveRoom, whose floor ends at it."])
