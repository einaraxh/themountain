class_name Triangles
extends RefCounted
## Delaunay triangles, as Geometry2D.triangulate_delaunay() gives them, but reckoned with twice
## the digits. That one lays triangles over each other when many points are in straight lines.

var _x := PackedFloat64Array()
var _y := PackedFloat64Array()
## Three corners to a triangle, the right way round, and the neighbour across from each.
var _corner := PackedInt32Array()
var _next := PackedInt32Array()


static func over(points: PackedVector2Array) -> PackedInt32Array:
	return Triangles.new()._run(points)


func _run(points: PackedVector2Array) -> PackedInt32Array:
	var count := points.size()
	var area := Rect2(points[0], Vector2.ZERO)
	for p in points:
		area = area.expand(p)
		_x.append(p.x)
		_y.append(p.y)
	# One triangle round everything.
	var middle := area.get_center()
	var far := maxf(area.size.x, area.size.y) * 40.0 + 1.0
	_x.append_array([middle.x - far, middle.x + far, middle.x])
	_y.append_array([middle.y - far, middle.y - far, middle.y + far])
	_corner = PackedInt32Array([count, count + 1, count + 2])
	_next = PackedInt32Array([-1, -1, -1])
	# Row by row, back and forth, so that each point is close to the one before.
	var order := range(count)
	order.sort_custom(func(a: int, c: int) -> bool:
		var one := floori(points[a].y / 3.0)
		var two := floori(points[c].y / 3.0)
		if one != two:
			return one < two
		return points[a].x < points[c].x if one % 2 else points[a].x > points[c].x)
	var here := 0
	for i: int in order:
		here = _insert(i, _find(i, here))
	var found := PackedInt32Array()
	for t in range(0, _corner.size(), 3):
		if _corner[t] < count and _corner[t + 1] < count and _corner[t + 2] < count:
			found.append_array([_corner[t], _corner[t + 1], _corner[t + 2]])
	return found


## More than nothing if c lies to the left of the way from a to b.
func _side(a: int, b: int, c: int) -> float:
	return (_x[b] - _x[a]) * (_y[c] - _y[a]) - (_y[b] - _y[a]) * (_x[c] - _x[a])


func _find(p: int, t: int) -> int:
	for tries in 100000:
		var out := -1
		var most := -1e-12
		for k in 3:
			var off := _side(_corner[t * 3 + (k + 1) % 3], _corner[t * 3 + (k + 2) % 3], p)
			if off < most and _next[t * 3 + k] >= 0:
				most = off
				out = _next[t * 3 + k]
		if out < 0:
			return t
		t = out
	return t


func _insert(p: int, t: int) -> int:
	var a := _corner[t * 3]
	var b := _corner[t * 3 + 1]
	var c := _corner[t * 3 + 2]
	var na := _next[t * 3]
	var nb := _next[t * 3 + 1]
	var nc := _next[t * 3 + 2]
	var two := _corner.size() / 3
	var three := two + 1
	# The new point is always the first corner.
	_put(t, p, b, c, na, two, three)
	_corner.append_array([p, c, a, p, a, b])
	_next.append_array([nb, three, t, nc, t, two])
	_tell(nb, t, two)
	_tell(nc, t, three)
	var look := [t, two, three]
	while not look.is_empty():
		var one: int = look.pop_back()
		var other := _next[one * 3]
		if other < 0:
			continue
		var k := 0
		while _next[other * 3 + k] != one:
			k += 1
		var d := _corner[other * 3 + k]
		b = _corner[one * 3 + 1]
		c = _corner[one * 3 + 2]
		if not _in_circle(p, b, c, d):
			continue
		# Turn the edge between them the other way: p b d and p d c.
		var beside_c := _next[one * 3 + 1]
		var beside_b := _next[one * 3 + 2]
		var over_b := _next[other * 3 + (k + 1) % 3]
		var over_c := _next[other * 3 + (k + 2) % 3]
		# In the other one the corners after d are c and b.
		_put(one, p, b, d, over_b, other, beside_b)
		_put(other, p, d, c, over_c, beside_c, one)
		_tell(over_b, other, one)
		_tell(beside_c, one, other)
		look.append(one)
		look.append(other)
	return t


func _put(t: int, a: int, b: int, c: int, na: int, nb: int, nc: int) -> void:
	_corner[t * 3] = a
	_corner[t * 3 + 1] = b
	_corner[t * 3 + 2] = c
	_next[t * 3] = na
	_next[t * 3 + 1] = nb
	_next[t * 3 + 2] = nc


## Its neighbour is another one now.
func _tell(t: int, before: int, after: int) -> void:
	if t < 0:
		return
	for k in 3:
		if _next[t * 3 + k] == before:
			_next[t * 3 + k] = after
			return


func _in_circle(a: int, b: int, c: int, d: int) -> bool:
	var ax := _x[a] - _x[d]
	var ay := _y[a] - _y[d]
	var bx := _x[b] - _x[d]
	var by := _y[b] - _y[d]
	var cx := _x[c] - _x[d]
	var cy := _y[c] - _y[d]
	return (ax * ax + ay * ay) * (bx * cy - cx * by) - (bx * bx + by * by) * (ax * cy - cx * ay) + (cx * cx + cy * cy) * (ax * by - bx * ay) > 1e-9
