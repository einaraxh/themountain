@tool
class_name CaveTunnel
extends Path3D
## A tunnel along a curve, for a CaveMap. Drag the points of the curve. Where Sizes grow it widens
## into a chamber. For a real room, let it run through a CaveRoom. Its floor comes by itself (CaveFloor)
## and goes from edge to edge: it joins the floor of every room on the way. Put a CaveDrop under it
## where it plunges, and a CaveLedge where it opens into a pit.

## Metres between the ellipsoids it is made of.
const STEP := 0.5

## Full width and height in metres, one for each point of the curve, in order. If there are too few,
## the last one goes on.
@export var sizes: PackedVector2Array = [Vector2(6, 5.5)]
## How far below the middle the floor lies, as a share of the height. 0.5 is the very bottom.
@export_range(0.0, 0.5, 0.01) var floor_share := 0.3

## Off for a window: only a hole from one hollow to another, with no floor of its own.
@export var floored := true

@export_group("Irregular (stage 2)")
## How far it strays from the curve, in metres: straight stretches of uneven length with bends between
## them. It keeps to the curve at both ends, at drops and at ledges.
@export_range(0.0, 6.0, 0.1) var wander := 0.0
## How unevenly wide and high it is, apart from Sizes.
@export_range(0.0, 1.0, 0.05) var squeeze := 0.0
## How far the rock bulges in and out: long swells, and slabs with cracks between them. Beside drops
## and ledges it stays smooth.
@export_range(0.0, 2.0, 0.05) var roughness := 0.0
## Niches in the walls: how many for every 100 metres.
@export_range(0.0, 12.0, 0.5) var niches := 0.0
## Loose rocks along the walls. 1 is a fair amount.
@export_range(0.0, 3.0, 0.1) var rubble := 0.0
## Another number is another tunnel along the same curve.
@export var chance := 1

## Metres before a drop, a ledge or an end where it begins to come back to the curve.
const BACK := 12.0
## Narrower or lower than this it never gets by itself: he and the camera need room.
const LEAST := Vector2(4.2, 4.0)

var _made_for := 0
## Along the curve: where, how far to the right, how far up, and how much wider and higher.
var _knots: Array[Array] = []
## Places along the curve where it may not stray.
var _exact := PackedFloat32Array()

## What is wrong with its floor, told by the map.
var trouble := PackedStringArray():
	set(value):
		if trouble != value:
			trouble = value
			update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	return trouble


func is_uneven() -> bool:
	return wander > 0.0 or squeeze > 0.0


## Works out where it strays, when something has changed.
func _plan() -> void:
	var key := [curve.get_baked_points(), wander, squeeze, chance, get_children().map(func(one: Node) -> Variant: return one.get(&"transform"))].hash()
	if key == _made_for:
		return
	_made_for = key
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(chance * 7919)
	var length := curve.get_baked_length()
	_exact = [0.0, length]
	for one in drops() + ledges():
		_exact.append(curve.get_closest_offset(one.position))
	_knots = [[0.0, 0.0, 0.0, 1.0, 1.0]]
	var s := 0.0
	var side := 1.0 if dice.randf() < 0.5 else -1.0
	while s < length:
		# Short and long stretches, never evenly.
		s += lerpf(5.0, 17.0, pow(dice.randf(), 1.4))
		# Mostly to the other side, or it would only be a wave around the curve.
		side = -side if dice.randf() < 0.7 else side
		_knots.append([s, side * dice.randf_range(0.25, 1.0), dice.randf_range(-1.0, 1.0) * 0.3,
				1.0 + squeeze * dice.randf_range(-0.45, 0.7), 1.0 + squeeze * dice.randf_range(-0.35, 0.75)])


## One of the numbers in _knots. Nearly straight between them, with the corners only just rounded.
func _uneven(s: float, what: int) -> float:
	const ROUND := 1.8
	var sum := 0.0
	for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var at_ := maxf(s + k * ROUND, 0.0)
		var i := 1
		while i < _knots.size() - 1 and _knots[i][0] < at_:
			i += 1
		sum += lerpf(_knots[i - 1][what], _knots[i][what], clampf((at_ - _knots[i - 1][0]) / (_knots[i][0] - _knots[i - 1][0]), 0.0, 1.0))
	return sum / 5.0


## 0 where it has to keep to the curve, 1 where it is free.
func _free(s: float) -> float:
	var free := 1.0
	for one in _exact:
		free = minf(free, smoothstep(2.0, BACK, absf(s - one)))
	return free


## Width and height at a distance along the curve.
func size_at(offset: float) -> Vector2:
	var plain := plain_size(offset)
	if squeeze <= 0.0 or curve == null:
		return plain
	_plan()
	var free := _free(offset)
	var its := plain * Vector2(lerpf(1.0, _uneven(offset, 3), free), lerpf(1.0, _uneven(offset, 4), free))
	return its.max(LEAST.min(plain))


## The same as Sizes say.
func plain_size(offset: float) -> Vector2:
	if sizes.is_empty():
		return Vector2(6, 5.5)
	var before := 0.0
	for i in range(1, curve.point_count):
		var after := curve.get_closest_offset(curve.get_point_position(i)) if i < curve.point_count - 1 else curve.get_baked_length()
		if offset <= after:
			var t := smoothstep(before, after, offset) if after > before else 1.0
			return _size(i - 1).lerp(_size(i), t)
		before = after
	return _size(curve.point_count - 1)


func _size(i: int) -> Vector2:
	return sizes[mini(i, sizes.size() - 1)].max(Vector2(1.0, 1.0))


## Where the middle is, on the map.
func at(offset: float) -> Vector3:
	var p := curve.sample_baked(offset, true)
	if wander > 0.0:
		_plan()
		var way := curve.sample_baked(offset + 1.0, true) - curve.sample_baked(offset - 1.0, true)
		way.y = 0.0
		var free := _free(offset) * wander
		p += way.normalized().cross(Vector3.UP) * _uneven(offset, 1) * free + Vector3.UP * _uneven(offset, 2) * free
	return transform * p


## The level of its floor.
func floor_at(offset: float) -> float:
	return at(offset).y - plain_size(offset).y * floor_share


## Hollows beside it that make its walls less even, as places and half sizes on the map.
func niche_places() -> Array[Array]:
	var found: Array[Array] = []
	if niches <= 0.0 or curve == null or curve.point_count < 2:
		return found
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(chance * 104729)
	var length := curve.get_baked_length()
	var s := dice.randf_range(6.0, 14.0)
	while s < length - 8.0:
		var way := at(s + 1.0) - at(s - 1.0)
		way.y = 0.0
		var side := way.normalized().cross(Vector3.UP) * (1.0 if dice.randf() < 0.5 else -1.0)
		var size := size_at(s) / 2.0
		var half := Vector3(dice.randf_range(1.6, 3.0), dice.randf_range(1.3, 2.4), dice.randf_range(1.6, 3.0))
		# Some at the floor, some high up under the roof.
		var up := dice.randf_range(-0.2, 0.55) * size.y
		var where := at(s) + side * size.x * dice.randf_range(0.75, 1.0) + Vector3.UP * up
		if _exact.is_empty() or _free(s) > 0.9:
			found.append([where, half])
		s += 100.0 / niches * dice.randf_range(0.5, 1.5)
	return found


func niche_hollow() -> CaveShape.Hollow:
	var made := CaveShape.Hollow.new()
	for one in niche_places():
		made.add(one[0], one[0], one[1], one[1])
	_roughen(made)
	return made


func _roughen(made: CaveShape.Hollow) -> void:
	if roughness > 0.0:
		made.roughen(roughness, chance)


func hollow() -> CaveShape.Hollow:
	var made := CaveShape.Hollow.new()
	if curve == null or curve.point_count < 2:
		return made
	var length := curve.get_baked_length()
	var many := maxi(ceili(length / STEP), 1)
	var before := at(0.0)
	var before_size := _half(size_at(0.0))
	for i in range(1, many + 1):
		var here := at(length * i / many)
		var its := _half(size_at(length * i / many))
		made.add(before, here, before_size, its)
		before = here
		before_size = its
	_roughen(made)
	if floored:
		made.floor_from = -2.0 * floor_share
	return made


func _half(size: Vector2) -> Vector3:
	return Vector3(size.x, size.y, size.x) / 2.0


func drops() -> Array[CaveDrop]:
	var found: Array[CaveDrop] = []
	for one in get_children():
		if one is CaveDrop and one.visible:
			found.append(one)
	return found


func ledges() -> Array[CaveLedge]:
	var found: Array[CaveLedge] = []
	for one in get_children():
		if one is CaveLedge and one.visible:
			found.append(one)
	return found


func state() -> Array:
	var found := [transform, floored, sizes, floor_share, wander, squeeze, roughness, niches, rubble, chance, curve.get_baked_points() if curve else null]
	for one in get_children():
		if one is CaveDrop or one is CaveLedge:
			found.append(one.state())
	return found
