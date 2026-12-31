class_name WallBasket
extends Node3D
## A basket that hangs from a trolley on a cable between two places on the wall. This is
## only the basket: what moves it is a WallHoist or the WallScales.

const HEAD := 4.3
const ROPE := 2.2

## Where its floor is at the lower and the upper end.
var low := Vector3.ZERO
var high := Vector3.ZERO
## 0 at the lower end, 1 at the upper.
var share := 0.0
var seat := LoadSeat.new()

var _floor := Node3D.new()
var _hanger: MeshInstance3D
var _moved := 0.0


## `rag` is the colour that tells what belongs together.
func build(from: Vector3, to: Vector3, rag: Color, start := 0.0) -> void:
	low = from
	high = to
	add_child(seat)
	seat.add_child(_floor)
	seat.holder = _floor
	var woven := Color(0.72, 0.50, 0.28)
	var made := FacetBuilder.new(7)
	for one: Array in [[Vector3(0, 0.06, 0), Vector3(1.5, 0.12, 1.5), woven], [Vector3(0.7, 0.34, 0), Vector3(0.1, 0.5, 1.5), woven], [Vector3(-0.7, 0.34, 0), Vector3(0.1, 0.5, 1.5), woven],
			[Vector3(0, 0.34, 0.7), Vector3(1.5, 0.5, 0.1), woven], [Vector3(0, 0.34, -0.7), Vector3(1.5, 0.5, 0.1), woven],
			[Vector3(-0.77, 0.36, 0), Vector3(0.05, 0.44, 0.6), rag], [Vector3(0, 0.36, 0.77), Vector3(0.6, 0.44, 0.05), rag], [Vector3(0, 0.36, -0.77), Vector3(0.6, 0.44, 0.05), rag]]:
		_color(made, one[2])
		made.box(Transform3D(Basis.IDENTITY, one[0]), one[1])
	_color(made, HighBasinLand.TIMBER)
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.7, 0.7]:
			var a := Vector3(x, 0.5, z)
			var b := Vector3(0, ROPE, 0)
			made.box(Transform3D(Basis.looking_at(b - a), (a + b) / 2.0), Vector3(0.05, 0.05, a.distance_to(b)))
	_show(made, _floor)
	_hanger = Drawbridge.link(self)
	# The cable it runs along, and an arm of timber at each end that has room for one.
	var cable := FacetBuilder.new(8)
	_color(cable, Drawbridge.IRON)
	var up := Vector3.UP * HEAD
	if ((to - from) * Vector3(1, 0, 1)).length() > 4.0:
		cable.box(Transform3D(Basis.looking_at(to - from), (from + to) / 2.0 + up), Vector3(0.08, 0.08, from.distance_to(to)))
		_arm(cable, from)
	_arm(cable, to)
	_show(cable, self)
	set_share(start)


static func _color(made: FacetBuilder, color: Color) -> void:
	made.side_color = color
	made.top_color = color.lightened(0.08)


static func _show(made: FacetBuilder, parent: Node3D) -> void:
	var part := MeshInstance3D.new()
	part.mesh = made.to_mesh()
	part.material_override = made.material()
	parent.add_child(part)


## Stands on the ledge behind the place where the basket stops, and holds the cable.
func _arm(made: FacetBuilder, stop: Vector3) -> void:
	_color(made, HighBasinLand.TIMBER)
	var foot := stop + Vector3(1.7, 0, -1.15)
	var head := stop + Vector3.UP * HEAD
	made.box(Transform3D(Basis.IDENTITY, foot + Vector3.UP * (HEAD + 0.1) / 2.0), Vector3(0.3, HEAD + 0.7, 0.3))
	for pair: Array in [[foot + Vector3.UP * (HEAD + 0.2), head + Vector3(-0.3, 0.2, 0.2)], [foot + Vector3.UP * 2.6, head + Vector3(0.7, 0.1, -0.5)]]:
		made.box(Transform3D(Basis.looking_at(pair[1] - pair[0]), (pair[0] + pair[1]) / 2.0), Vector3(0.24, 0.24, pair[0].distance_to(pair[1])))


func length() -> float:
	return low.distance_to(high)


func is_low() -> bool:
	return share <= 0.0


func is_high() -> bool:
	return share >= 1.0


func set_share(value: float) -> void:
	var before := share
	share = clampf(value, 0.0, 1.0)
	seat.position = low.lerp(high, share)
	seat.locked = not (is_low() or is_high())
	_moved += absf(share - before) * length()
	if _moved > 0.8:
		_moved = 0.0
		Effects.play(get_parent(), seat.global_position, Effects.click(), 0.6, 2.0)
	if before != share and (is_low() or is_high()):
		Effects.play(get_parent(), seat.global_position, Effects.bonk(), 0.7)
	var top := low.lerp(high, share) + Vector3.UP * HEAD
	if absf(low.x - high.x) + absf(low.z - high.z) < 4.0:
		top = high + Vector3.UP * HEAD
	if is_inside_tree():
		Drawbridge.stretch(_hanger, to_global(top), seat.to_global(Vector3.UP * ROPE))
