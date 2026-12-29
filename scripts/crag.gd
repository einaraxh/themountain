class_name Crag
extends RefCounted
## The shape of a large wall, thought out from the biggest to the smallest:
##
## 1. A few huge masses, placed by hand: prows, slabs, shoulders, clefts between them.
## 2. What has broken off them: large angular bites, that change the outline and the broad faces.
##
## The wall is told laid out flat: `s` is metres along it from its first corner, `y` the height
## over its foot, and what comes out is how far the rock stands out there. All faces are flat.
## CragKit makes the mesh.

## Kinds of faces.
enum { FACE, SHOULDER, ROUND, CLIMB }

## No side there: the bite goes on until the rock ends.
const OPEN := Vector3(INF, 0, 0)
const ROUNDING := 0.9
## Faces of bites are numbered from here.
const BITES := 1000

var long := 0.0
## An area to climb: {"at": s, "wide": m, "mass": which, "top": m}. It goes from the foot to where the front
## of that mass ends, at `top`.
var climb := {}

## Each is a few planes, and the rock lies behind all of them: x per metre along, y per metre up,
## z at the start, and the kind of face.
var _masses: Array[Array] = []
## Each is a few planes too, and the rock lies behind at least one of them.
var _bites: Array[Array] = []
## Which masses each has been taken from.
var _from: Array[Array] = []


func _init(length: float) -> void:
	long = length


## A mass round `middle`, reaching `out` metres. Its front falls back by `back` for each metre up
## (or hangs over, if that is less than nothing) and turns by `turn`. `left` and `right` are where
## it ends, how steeply its sides go in there, and how far
## that edge leans over for each metre up. At `top` it bends back into a shoulder, `flat`
## metres in for each metre up, round enough for a rope.
func mass(middle: float, out: float, back: float, turn: float, left: Vector3, right: Vector3, top := 999.0, flat := 4.0) -> Crag:
	var planes := [[turn, -back, out - turn * middle, FACE], [left.y, -left.y * left.z - back * 0.5, -left.y * left.x, FACE], [-right.y, right.y * right.z - back * 0.5, right.y * right.x, FACE]]
	if top < 900.0:
		var at_edge := out - back * top
		# The middle of the rounding: as far behind both faces.
		var one := Vector2(1.0, back).normalized()
		var two := Vector2(1.0, flat).normalized()
		var middle_ := Vector2(at_edge, top) - (one + two).normalized() * ROUNDING / cos(one.angle_to(two) / 2.0)
		planes.append([turn, -flat, at_edge + top * flat - turn * middle, SHOULDER])
		for k in range(1, 3):
			var way := one.rotated(one.angle_to(two) * k / 3.0)
			planes.append([turn, -way.y / way.x, (ROUNDING + way.dot(middle_)) / way.x - turn * middle, ROUND])
	_masses.append(planes)
	return self


## One more face on the latest mass, that cuts something off it. It goes through a place on the
## wall, `out` metres out there, and changes by `along` and `up` for each metre.
func cut(s: float, y: float, out: float, along: float, up: float) -> Crag:
	_masses[-1].append([along, up, out - along * s - up * y, FACE])
	return self


## A piece broken out of the rock, down to a face that lies `out` metres out at a place on the
## wall and changes by `along` and `up` for each metre. Each side says where it is, how steeply
## the rock comes out again there, and how much it leans for each metre (up along the left and the
## right one, sideways along the floor and the roof).
## Only the masses in `from` lose anything, counted in the order they were made.
func bite(from: Array, s: float, y: float, out: float, along: float, up: float, left := OPEN, right := OPEN, bottom := OPEN, roof := OPEN) -> Crag:
	var planes := [[along, up, out - along * s - up * y, FACE]]
	if left != OPEN:
		planes.append([-left.y, left.y * left.z, out + left.y * (left.x - left.z * y), FACE])
	if right != OPEN:
		planes.append([right.y, -right.y * right.z, out - right.y * (right.x - right.z * y), FACE])
	if bottom != OPEN:
		planes.append([bottom.y * bottom.z, -bottom.y, out + bottom.y * (bottom.x - bottom.z * s), SHOULDER if bottom.y >= 2.5 else FACE])
	if roof != OPEN:
		planes.append([-roof.y * roof.z, roof.y, out - roof.y * (roof.x - roof.z * s), FACE])
	_bites.append(planes)
	_from.append(from)
	return self


## How far the rock stands out: x. A number for the face: y.
func bold(s: float, y: float) -> Vector2:
	var most := -INF
	var which := 0
	for m in _masses.size():
		var least := INF
		var face := 0
		var planes := _masses[m]
		for k in planes.size():
			var plane: Array = planes[k]
			var out: float = plane[0] * s + plane[1] * y + plane[2]
			if out < least:
				least = out
				face = k
		var id := m * 10 + face
		for n in _bites.size():
			if m in _from[n]:
				var far := -INF
				var on := 0
				var sides := _bites[n]
				for k in sides.size():
					var plane: Array = sides[k]
					var out: float = plane[0] * s + plane[1] * y + plane[2]
					if out > far:
						far = out
						on = k
				if far < least:
					least = far
					id = BITES + n * 10 + on
		if least > most:
			most = least
			which = id
	return Vector2(most, which)


func _plane(id: int) -> Array:
	return _bites[(id - BITES) / 10][id % 10] if id >= BITES else _masses[id / 10][id % 10]


func kind(id: int) -> int:
	return CLIMB if id < 0 else _plane(id)[3]


## Where it stands, with the way up sunk in: x, and a number for the face it belongs
## to: y. Faces with different numbers meet in an edge.
func at(s: float, y: float) -> Vector2:
	var big := bold(s, y)
	var which := int(big.y)
	if climb and which / 10 == climb.mass and y < climb.top + 1.0 and absf(s - climb.at - 0.45 * sin(y * 0.55) - 0.2 * sin(y * 1.7 + 2.0)) < climb.wide / 2.0:
		# Sunk in, but level with the rest where he comes up.
		var deep := smoothstep(0.4, 3.0, climb.top - y)
		return Vector2(big.x - (TileKit.SUNK + 0.25 - 0.12 * sin(s * 1.1 + y * 0.5) - 0.1 * sin(y * 0.9)) * deep, -1 - which % 10)
	return big


## The way the great face there looks, laid out flat: x along, y up, z out.
func faces(s: float, y: float) -> Vector3:
	var plane := _plane(int(bold(s, y).y))
	return Vector3(-plane[0], -plane[1], 1.0).normalized()


# --- Edges ------------------------------------------------------------------------------------

## Every edge between two faces up to height `high`, as pairs of places on the wall.
func seams(high: float) -> PackedVector2Array:
	var whole := PackedVector2Array([Vector2(0, -1), Vector2(long, -1), Vector2(long, high), Vector2(0, high)])
	# Convex pieces of the wall, each with the plane it lies in.
	var pieces := []
	for m in _masses.size():
		var own := _parts(whole, _masses[m], 1.0)
		for n in _bites.size():
			if m in _from[n]:
				own = _merge(own, _parts(whole, _bites[n], -1.0), -1.0)
		pieces = _merge(pieces, own, 1.0) if pieces else own
	var found := PackedVector2Array()
	for piece: Array in pieces:
		var around: PackedVector2Array = piece[0]
		for i in around.size():
			var a := around[i]
			var c := around[(i + 1) % around.size()]
			if a.distance_squared_to(c) < 0.0004:
				continue
			# Only where the faces really differ, and not at the ends of the wall.
			var middle := (a + c) / 2.0
			var off := (c - a).normalized().orthogonal() * 0.02
			if middle.x > 0.05 and middle.x < long - 0.05 and bold(middle.x + off.x, middle.y + off.y).y != bold(middle.x - off.x, middle.y - off.y).y:
				found.append_array([a, c])
	return found


## Where each plane of a mass is the one that counts: the furthest in, or with -1 the furthest out.
static func _parts(whole: PackedVector2Array, planes: Array, way: float) -> Array:
	var parts := []
	for one: Array in planes:
		var left := whole
		for other: Array in planes:
			if other != one:
				left = _half(left, (other[0] - one[0]) * way, (other[1] - one[1]) * way, (other[2] - one[2]) * way)
		if left.size() > 2:
			parts.append([left, one])
	return parts


## Two of those laid over each other, where the further out counts, or with -1 the further in.
static func _merge(under: Array, over: Array, way: float) -> Array:
	var merged := []
	for one: Array in under:
		for two: Array in over:
			var both: PackedVector2Array = one[0]
			for i in two[0].size():
				var a: Vector2 = two[0][i]
				var side: Vector2 = two[0][(i + 1) % two[0].size()] - a
				both = _half(both, -side.y, side.x, side.y * a.x - side.x * a.y)
			if both.size() < 3:
				continue
			var d := [(one[1][0] - two[1][0]) * way, (one[1][1] - two[1][1]) * way, (one[1][2] - two[1][2]) * way]
			for part: Array in [[_half(both, d[0], d[1], d[2]), one[1]], [_half(both, -d[0], -d[1], -d[2]), two[1]]]:
				if part[0].size() > 2:
					merged.append(part)
	return merged


## The part of a convex shape where a * x + b * y + c is not less than nothing.
static func _half(shape: PackedVector2Array, a: float, b: float, c: float) -> PackedVector2Array:
	var left := PackedVector2Array()
	for i in shape.size():
		var p := shape[i]
		var q := shape[(i + 1) % shape.size()]
		var here := a * p.x + b * p.y + c
		var there := a * q.x + b * q.y + c
		if here >= 0.0:
			left.append(p)
		if (here > 0.0 and there < 0.0) or (here < 0.0 and there > 0.0):
			left.append(p.lerp(q, here / (here - there)))
	return left
