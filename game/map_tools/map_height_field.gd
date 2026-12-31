class_name MapHeightField
extends RefCounted
## Triangles that know how high they are at a place. Once filled it can be asked from anywhere.

const SQUARE := 2.0

var _corners := PackedVector3Array()
var _by_square := {}


func add(a: Vector3, b: Vector3, c: Vector3) -> void:
	var first := _corners.size()
	_corners.append_array([a, b, c])
	var box := Rect2(a.x, a.z, 0, 0).expand(Vector2(b.x, b.z)).expand(Vector2(c.x, c.z))
	for x in range(floori(box.position.x / SQUARE), floori(box.end.x / SQUARE) + 1):
		for z in range(floori(box.position.y / SQUARE), floori(box.end.y / SQUARE) + 1):
			_by_square.get_or_add(Vector2i(x, z), PackedInt32Array()).append(first)


## The highest there is at a place, or -INF where there is nothing.
func at(x: float, z: float) -> float:
	var best := -INF
	for first: int in _by_square.get(Vector2i(floori(x / SQUARE), floori(z / SQUARE)), PackedInt32Array()):
		best = maxf(best, _on_triangle(first, Vector2(x, z)))
	return best


func _on_triangle(first: int, p: Vector2) -> float:
	var a := _corners[first]
	var b := _corners[first + 1]
	var c := _corners[first + 2]
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ac := Vector2(c.x - a.x, c.z - a.z)
	var ap := p - Vector2(a.x, a.z)
	var area := ab.cross(ac)
	if absf(area) < 0.0001:
		return -INF
	var v := ap.cross(ac) / area
	var w := ab.cross(ap) / area
	if v < -0.001 or w < -0.001 or v + w > 1.001:
		return -INF
	return a.y + v * (b.y - a.y) + w * (c.y - a.y)
