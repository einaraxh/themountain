class_name OutlineWalk
extends RefCounted
## Finds the way along a closed outline: a place on it is how many metres it is from the first
## corner.

var line: PackedVector2Array
var length := 0.0
## Where each corner is.
var corners := PackedFloat64Array()
## 1 or -1, to turn a direction along the line into one that points out.
var _out := 1.0


func _init(outline: PackedVector2Array) -> void:
	line = outline
	for i in line.size():
		corners.append(length)
		length += line[i].distance_to(line[(i + 1) % line.size()])
	_out = -1.0 if Geometry2D.is_polygon_clockwise(line) else 1.0


func nearest(p: Vector2) -> float:
	var best := INF
	var found := 0.0
	for i in line.size():
		var on := Geometry2D.get_closest_point_to_segment(p, line[i], line[(i + 1) % line.size()])
		if on.distance_squared_to(p) < best:
			best = on.distance_squared_to(p)
			found = corners[i] + line[i].distance_to(on)
	return found


## The place of the corner nearest to another place.
func nearest_corner(place: float) -> float:
	var best := INF
	var found := 0.0
	for corner in corners:
		var far := absf(wrapf(corner - place, -length / 2.0, length / 2.0))
		if far < best:
			best = far
			found = corner
	return found


func at(place: float) -> Vector2:
	var s := fposmod(place, length)
	var i := maxi(corners.bsearch(s, false) - 1, 0)
	return line[i].move_toward(line[(i + 1) % line.size()], s - corners[i])


## Straight out from the outline. Corners are evened out over `soft` metres to each side.
func outwards(place: float, soft: float) -> Vector2:
	return (at(place + soft) - at(place - soft)).orthogonal().normalized() * _out


## The places from one to another, a step apart, with every corner between them. With a step
## of INF there are only the corners and the two ends.
func places(from: float, to: float, step := 0.5) -> PackedFloat64Array:
	var way := signf(to - from)
	var far := absf(to - from)
	var found := PackedFloat64Array()
	var pieces := maxi(ceili(far / step), 1) if step < INF else 1
	for i in pieces + 1:
		found.append(far * i / pieces)
	for corner in corners:
		var off := fposmod((corner - from) * way, length)
		if off < far:
			found.append(off)
	found.sort()
	var kept := PackedFloat64Array()
	for off in found:
		if kept.is_empty() or off - kept[-1] > (0.02 if step < INF else 0.35):
			kept.append(off)
	kept[-1] = far
	for i in kept.size():
		kept[i] = from + way * kept[i]
	return kept
