@tool
class_name FacetFigure
extends Node3D
## Shapes for figures built from simple faceted parts, such as the dwarf and his son.
## Set _joint to the node a part should turn with, then add shapes. Positions are always
## given from the middle of the figure, facing -Z, in metres.

var _joint: Node3D
var _paints := {}


## Takes away every part, for building the figure again. The joints stay.
func _clear() -> void:
	_paints.clear()
	for part: Node in find_children("*", "MeshInstance3D", true, false):
		part.free()


## Flat rings on top of each other, from the bottom up: [middle, half width, half depth].
func _stack(color: Color, sides: int, rings: Array) -> void:
	var loops: Array[PackedVector3Array] = []
	for ring: Array in rings:
		loops.append(_loop(ring[0], Vector3.RIGHT * ring[1], Vector3.BACK * ring[2], sides))
	_skin_over(color, loops)


## Round rings along a bent line: [middle, radius].
func _tube(color: Color, sides: int, rings: Array) -> void:
	var loops: Array[PackedVector3Array] = []
	for i in rings.size():
		var way: Vector3 = (rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		var across := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.UP).normalized()
		loops.append(_loop(rings[i][0], across * rings[i][1], way.cross(across) * rings[i][1], sides))
	_skin_over(color, loops)


## A flat band that follows the points, lying against the body.
func _strap(color: Color, width: float, points: Array[Vector3]) -> void:
	var loops: Array[PackedVector3Array] = []
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := Vector3.RIGHT * width / 2.0
		var out := way.cross(Vector3.RIGHT).normalized() * 0.022
		loops.append(PackedVector3Array([points[i] - side - out, points[i] + side - out, points[i] + side + out, points[i] - side + out]))
	_skin_over(color, loops)


func _box(color: Color, middle: Vector3, size: Vector3) -> void:
	var builder := FacetBuilder.new(1)
	builder.box(Transform3D(Basis.IDENTITY, middle - _origin()), size)
	_add(color, builder)


func _loop(middle: Vector3, across: Vector3, along: Vector3, sides: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in sides:
		# Half a step round, so that a flat side faces forwards.
		var turn := TAU * (i + 0.5) / sides + PI / 2.0
		points.append(middle + across * cos(turn) + along * sin(turn))
	return points


func _skin_over(color: Color, loops: Array[PackedVector3Array]) -> void:
	var builder := FacetBuilder.new(1)
	var origin := _origin()
	var middles: Array[Vector3] = []
	for loop in loops:
		var sum := Vector3.ZERO
		for point in loop:
			sum += point
		middles.append(sum / loop.size() - origin)
	for k in loops.size() - 1:
		var core := (middles[k] + middles[k + 1]) / 2.0
		for i in loops[k].size():
			var j := (i + 1) % loops[k].size()
			var a := loops[k][i] - origin
			var b := loops[k][j] - origin
			var c := loops[k + 1][j] - origin
			var d := loops[k + 1][i] - origin
			builder.quad(a, b, c, d, (a + b + c + d) / 4.0 - core)
	for k: int in [0, loops.size() - 1]:
		var out := middles[k] - middles[1 if k == 0 else k - 1]
		for i in loops[k].size():
			builder.tri(middles[k], loops[k][i] - origin, loops[k][(i + 1) % loops[k].size()] - origin, out)
	_add(color, builder)


## Where the joint is, seen from the middle of the figure.
func _origin() -> Vector3:
	var at := Vector3.ZERO
	var node := _joint
	while node != self:
		at += node.position
		node = node.get_parent()
	return at


func _add(color: Color, builder: FacetBuilder) -> void:
	# One plain colour per part. Colours in the corners would make the painted look
	# treat the figure as rock and bake light into it.
	if not _paints.has(color):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.roughness = 1.0
		_paints[color] = paint
	var part := MeshInstance3D.new()
	part.mesh = builder.to_mesh()
	part.material_override = _paints[color]
	_joint.add_child(part)
