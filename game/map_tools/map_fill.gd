class_name MapFill
extends RefCounted
## Fills an area with ground. It gets the area as a line seen from above, and seams: lines with a
## height at every point, along the outline or inside. The ground is made of even triangles, meets
## every point of a seam exactly, and stretches softly from one seam to the next. Where the outline
## has no seam it ends inside a wall, and the two just cut each other.
##
## MapArea draws one by hand, MapSlope is one that comes out of a half layer.

enum Side { FOOT, BROW, WALL }

## Metres between points.
## Metres from where an area is done in squares, and their size.
const LARGE := 100.0
const SQUARE := 15.0
const SPACE := 1.8
const ROUNDS := 50
## An edge of the outline shorter than this many spacings is taken away, if it can be.
const SHORT := 0.6
const FIXED := 3
const UNEVEN := 0.004
## For an area drawn by hand: at most so many, or until nothing moves this much any more.
const MOST_ROUNDS := 400
const STILL := 0.0005
## So many times as gentle right at a seam, and how far that reaches, in spacings.
const GENTLE := 5.0
const REACH := 3.5
## Metres it goes on into the walls beside it, and how much it sinks on the way. They cut each
## other there, so no edge has to end exactly at the other's.
const INTO_WALLS := 1.5
## Rock can go in under its edge, and the ground has to follow.
const INTO_ROCK := 4.0
const SINK := 0.25
## With so much rock over it, nobody walks there.
const BURIED := 4.5

## Why there is nothing, if there is nothing.
var trouble := ""
var steepest := 0.0
var steepest_at := Vector2.ZERO
var region := PackedVector2Array()
var points := PackedVector2Array()
var heights := PackedFloat32Array()
var triangles := PackedInt32Array()
## The heights that are given, by point.
var given := {}
## Three to a triangle: the ground, and the small walls that close it.
var faces := PackedVector3Array()
var walls := PackedVector3Array()
## Where it goes on inside the walls beside it.
var hidden := PackedVector3Array()
## Its outline with every point it has there, which the ground round it shares, and at what height
## that is if it is level. Only in a fine map.
var seam := PackedVector2Array()
var seam_height := 0.0

var into_walls := INTO_WALLS
## See GENTLE.
var gentle := GENTLE
## Optional maximum grade of a ramp shoulder, in degrees.
var max_slope := 0.0
var surface_lift: Callable
## Takes in the points along it.
var river: RiverBed
var _ground: MapGround
var _space := SPACE
var _fine := false
## Pairs of points that have to be an edge.
var _sides: Array[Vector2i] = []
var _side_kinds := PackedInt32Array()


## `kinds` has a Side for each edge of the outline, WALL where there is no seam, and `given_at`
## the height at each point, NAN for none. `lines` are seams inside. `ground` is what is round it.
func fill(outline: PackedVector2Array, kinds: PackedInt32Array, given_at: PackedFloat32Array, lines: Array[PackedVector3Array], spacing: float, ground: MapGround) -> void:
	region = outline
	_space = spacing
	_fine = true
	_ground = ground
	for i in outline.size():
		points.append(outline[i])
		if not is_nan(given_at[i]):
			given[i] = given_at[i]
		_sides.append(Vector2i(i, (i + 1) % outline.size()))
		_side_kinds.append(kinds[i])
	var inner := _inner()
	var flat: Array[PackedVector2Array] = []
	for line in lines:
		var last := -1
		for p in line:
			var at := Vector2(p.x, p.z)
			if not _is_in(at, inner) or flat.any(func(other: PackedVector2Array) -> bool: return _to_line(at, other) < _space * 0.6):
				last = -1
				continue
			if last < 0:
				flat.append(PackedVector2Array())
			else:
				_sides.append(Vector2i(last, points.size()))
				_side_kinds.append(-1)
			last = points.size()
			given[last] = p.y
			points.append(at)
			flat[-1].append(at)
	if given.is_empty():
		trouble = "no seam to hold it"
		return
	_scatter(flat)
	_join()
	if not trouble.is_empty():
		return
	_raise_softly()
	if max_slope > 0.0 and surface_lift.is_valid():
		_limit_grade(tan(deg_to_rad(max_slope)))
	_make_faces()


## Project over-steep triangles onto the allowed grade, adjusting only free heights.
## If fixed seams conflict, the remaining steep triangles are reported by MapArea.
func _limit_grade(limit: float) -> void:
	# Work in final terrain heights. Return the corrections in the same local
	# coordinates as the fixed seam, before MapArea lifts the entire surface.
	var lifted := heights.duplicate()
	if surface_lift.is_valid():
		for i in points.size():
			lifted[i] += surface_lift.call(points[i].x, points[i].y)
	var initial := lifted.duplicate()
	for iteration in MOST_ROUNDS:
		var changed := false
		for i in range(0, triangles.size(), 3):
			var a := triangles[i]
			var b := triangles[i + 1]
			var c := triangles[i + 2]
			var ab := points[b] - points[a]
			var ac := points[c] - points[a]
			var area := ab.cross(ac)
			if absf(area) < 0.0001:
				continue
			var dx := ac.orthogonal() / area
			var dy := -ab.orthogonal() / area
			var gradient := dx * (lifted[b] - lifted[a]) + dy * (lifted[c] - lifted[a])
			var excess := gradient.length() - limit
			if excess <= STILL:
				continue
			var direction := gradient.normalized()
			var weights := Vector3(-(dx + dy).dot(direction), dx.dot(direction), dy.dot(direction))
			if given.has(a):
				weights.x = 0.0
			if given.has(b):
				weights.y = 0.0
			if given.has(c):
				weights.z = 0.0
			if weights.length_squared() < 0.0001:
				continue
			var step := minf(excess / weights.length_squared(), 0.5 / weights.length())
			lifted[a] -= step * weights.x
			lifted[b] -= step * weights.y
			lifted[c] -= step * weights.z
			changed = true
		if not changed:
			break
	for i in points.size():
		heights[i] += lifted[i] - initial[i]


## --- shapes -------------------------------------------------------------------------------------

static func _without(pieces: Array[PackedVector2Array], others: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	for other in others:
		var next: Array[PackedVector2Array] = []
		for piece in pieces:
			next.append_array(Geometry2D.clip_polygons(piece, other))
		pieces = next
	return pieces


static func _largest(pieces: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	var most := 0.0
	for piece in pieces:
		if not Geometry2D.is_polygon_clockwise(piece) and _area(piece) > most:
			most = _area(piece)
			best = piece
	return best


static func _area(line: PackedVector2Array) -> float:
	var sum := 0.0
	for i in line.size():
		sum += line[i].cross(line[(i + 1) % line.size()])
	return absf(sum) / 2.0


## Without points that say nothing: on top of each other, or on a straight line unless it is fine.
static func _tidy(line: PackedVector2Array, fine: bool) -> PackedVector2Array:
	var kept := PackedVector2Array()
	for p in line:
		if kept.is_empty() or kept[-1].distance_to(p) > 0.02:
			kept.append(p)
	while kept.size() > 3 and kept[0].distance_to(kept[-1]) < 0.02:
		kept.remove_at(kept.size() - 1)
	var i := 0
	while i < kept.size() and kept.size() > 3:
		var before := kept[posmod(i - 1, kept.size())]
		var after := kept[(i + 1) % kept.size()]
		if not fine and Geometry2D.get_closest_point_to_segment(kept[i], before, after).distance_to(kept[i]) < 0.002:
			kept.remove_at(i)
		else:
			i += 1
	return kept


## Without edges so short that they make thin, sharp triangles: of the two ends the one that means
## least goes. `worth` is 0 for a point that is free, up to FIXED for one that has to stay.
static func _mend(line: PackedVector2Array, worth: PackedInt32Array, spacing: float) -> PackedVector2Array:
	var left := line.duplicate()
	var its := worth.duplicate()
	while left.size() > 4:
		var many := left.size()
		var shortest := spacing * SHORT
		var which := -1
		for i in many:
			var next := (i + 1) % many
			if left[i].distance_to(left[next]) < shortest and mini(its[i], its[next]) < FIXED:
				shortest = left[i].distance_to(left[next])
				which = i if its[i] <= its[next] else next
		if which < 0:
			break
		left.remove_at(which)
		its.remove_at(which)
	return left


static func _is_in(p: Vector2, pieces: Array[PackedVector2Array]) -> bool:
	return pieces.any(func(piece: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, piece))


static func _to_line(p: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, line.size()):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i])))
	return best


func _inner() -> Array[PackedVector2Array]:
	return Geometry2D.offset_polygon(region, -_space * 0.55)


## Even points over all of it, but for what is too close to its outline and to some lines.
func _scatter(lines: Array[PackedVector2Array]) -> void:
	var inner := _inner()
	var box := Rect2(region[0], Vector2.ZERO)
	for p in region:
		box = box.expand(p)
	var row := 0
	var z := box.position.y
	while z < box.end.y:
		var x := box.position.x + (_space / 2.0 if row % 2 else 0.0)
		while x < box.end.x:
			var p := Vector2(x, z)
			if _is_in(p, inner) and not (river and river.takes(p)) and not lines.any(func(line: PackedVector2Array) -> bool: return _to_line(p, line) < _space * 0.6):
				# A hair off, since a perfect grid makes the triangulation leave some out.
				points.append(p + Vector2(sin(points.size() * 12.9), cos(points.size() * 7.7)) * _space * UNEVEN)
			x += _space
		z += _space * 0.866
		row += 1
	for lane: PackedVector2Array in river.lanes if river else []:
		for p in lane:
			if _is_in(p, inner) and not lines.any(func(line: PackedVector2Array) -> bool: return _to_line(p, line) < _space * 0.6):
				points.append(p)


## All at once, or a large area in squares, since Godot leaves triangles out when there are too many
## points far apart. Each square sees enough round it to agree with the next one.
func _triangulate() -> PackedInt32Array:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	if maxf(box.size.x, box.size.y) < LARGE:
		return Geometry2D.triangulate_delaunay(points)
	var found := PackedInt32Array()
	for x in ceili(box.size.x / SQUARE):
		for z in ceili(box.size.y / SQUARE):
			var square := Rect2(box.position + Vector2(x, z) * SQUARE, Vector2.ONE * SQUARE)
			var wide := square.grow(_space * 5.0)
			var some := PackedVector2Array()
			var whose := PackedInt32Array()
			for i in points.size():
				if wide.has_point(points[i]):
					some.append(points[i] - square.position)
					whose.append(i)
			if some.size() < 3:
				continue
			var its := Geometry2D.triangulate_delaunay(some)
			for i in range(0, its.size(), 3):
				var middle := (some[its[i]] + some[its[i + 1]] + some[its[i + 2]]) / 3.0
				if middle.x >= 0.0 and middle.y >= 0.0 and middle.x < SQUARE and middle.y < SQUARE:
					found.append_array([whose[its[i]], whose[its[i + 1]], whose[its[i + 2]]])
	return found


## Joins them to triangles. An edge of the outline that is missing gets a point in the middle,
## until all are there.
func _join() -> void:
	for attempt in 8:
		triangles = _triangulate()
		var edges := {}
		for i in range(0, triangles.size(), 3):
			for k in 3:
				var a := triangles[i + k]
				var b := triangles[i + (k + 1) % 3]
				edges[Vector2i(mini(a, b), maxi(a, b))] = true
		var missing := PackedInt32Array()
		for i in _sides.size():
			if not edges.has(Vector2i(mini(_sides[i].x, _sides[i].y), maxi(_sides[i].x, _sides[i].y))):
				missing.append(i)
		if missing.is_empty():
			var kept := PackedInt32Array()
			for i in range(0, triangles.size(), 3):
				var middle := (points[triangles[i]] + points[triangles[i + 1]] + points[triangles[i + 2]]) / 3.0
				if Geometry2D.is_point_in_polygon(middle, region):
					kept.append_array([triangles[i], triangles[i + 1], triangles[i + 2]])
			triangles = kept
			return
		for i in missing:
			var side := _sides[i]
			var new := points.size()
			points.append((points[side.x] + points[side.y]) / 2.0)
			_sides[i] = Vector2i(side.x, new)
			_sides.append(Vector2i(new, side.y))
			_side_kinds.append(_side_kinds[i])
			_split(side, new)
	trouble = "its outline is too crooked"


## A point was put in the middle of an edge.
func _split(side: Vector2i, new: int) -> void:
	if given.has(side.x) and given.has(side.y):
		given[new] = (given[side.x] + given[side.y]) / 2.0


## --- the heights --------------------------------------------------------------------------------

## Free points go to the middle of those around them, and those near a seam hold on to each other
## harder, so that the ground comes in softly. It never gets higher or lower than the seams.
func _raise_softly() -> void:
	var many := points.size()
	var beside := _neighbours(many)
	# How far it is to a seam, and the height there to begin with.
	var far := PackedFloat32Array()
	far.resize(many)
	far.fill(INF)
	heights.resize(many)
	var line: Array[int] = []
	for i: int in given:
		far[i] = 0.0
		heights[i] = given[i]
		line.append(i)
	var next := 0
	while next < line.size():
		var i := line[next]
		next += 1
		for j in beside[i]:
			var longer := far[i] + points[i].distance_to(points[j])
			if longer < far[j] - 0.01:
				far[j] = longer
				heights[j] = heights[i]
				line.append(j)
	var hold := PackedFloat32Array()
	hold.resize(many)
	for i in many:
		hold[i] = lerpf(gentle, 1.0, smoothstep(0.0, REACH * _space, far[i]))
	var free := PackedInt32Array()
	for i in many:
		if not given.has(i) and not beside[i].is_empty():
			free.append(i)
	for round in MOST_ROUNDS:
		var most := 0.0
		for i in free:
			var sum := 0.0
			var weight := 0.0
			for j in beside[i]:
				var w := hold[i] + hold[j]
				sum += heights[j] * w
				weight += w
			var by := 1.7 * (sum / weight - heights[i])
			heights[i] += by
			most = maxf(most, absf(by))
		if most < STILL:
			break


func _neighbours(many: int) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	found.resize(many)
	for i in many:
		found[i] = PackedInt32Array()
	for i in range(0, triangles.size(), 3):
		for k in 3:
			var a := triangles[i + k]
			for b: int in [triangles[i + (k + 1) % 3], triangles[i + (k + 2) % 3]]:
				if not found[a].has(b):
					found[a].append(b)
	return found


## Every free point goes to the middle of those around it, over and over, a bit too far each
## time to get there sooner.
static func _stretch(values: PackedFloat32Array, held: PackedByteArray, beside: Array[PackedInt32Array], rounds := ROUNDS) -> void:
	for round in rounds:
		var over := 1.6 if round < rounds - 6 else 1.0
		for i in values.size():
			if held[i] or beside[i].is_empty():
				continue
			var sum := 0.0
			for j in beside[i]:
				sum += values[j]
			values[i] += over * (sum / beside[i].size() - values[i])


func _spot(i: int) -> Vector3:
	return Vector3(points[i].x, heights[i], points[i].y)


func _find_seam() -> void:
	var next := {}
	for i in _sides.size():
		if _side_kinds[i] >= 0:
			next[_sides[i].x] = _sides[i].y
	var first: int = next.keys()[0]
	var at := first
	while seam.is_empty() or at != first:
		seam.append(points[at])
		at = next[at]


## A strip along every wall, from the edge on into the rock.
func _go_into_walls() -> void:
	var outs := {}
	for i in _sides.size():
		if _side_kinds[i] != Side.WALL:
			continue
		var a := points[_sides[i].x]
		var b := points[_sides[i].y]
		var out := (b - a).normalized().orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out * 0.05, region):
			out = -out
		for p: int in [_sides[i].x, _sides[i].y]:
			outs[p] = outs.get(p, Vector2.ZERO) + out
	var ends := {}
	for p: int in outs:
		var far := into_walls
		var way: Vector2 = outs[p].normalized()
		# Not out on the other side of a thin wall, or one lower than this.
		while far > 0.1 and _ground.height(points[p] + way * far) < heights[p] - 0.01:
			far /= 2.0
		if far > 0.1:
			var to := points[p] + way * far
			ends[p] = Vector3(to.x, heights[p] - SINK, to.y)
	for i in _sides.size():
		var a := _sides[i].x
		var b := _sides[i].y
		if _side_kinds[i] != Side.WALL or not ends.has(a) or not ends.has(b):
			continue
		for three: Array in [[_spot(a), _spot(b), ends[b]], [_spot(a), ends[b], ends[a]]]:
			var up: float = (three[2] - three[0]).cross(three[1] - three[0]).y
			if absf(up) > 0.0001:
				hidden.append_array(three if up > 0.0 else [three[0], three[2], three[1]])


## A ray on the shared edge of two separate physics bodies can miss both
## triangles due to rounding. Support level joins just below the visible seam.
func contact_strips() -> PackedVector3Array:
	var strips := PackedVector3Array()
	for i in _sides.size():
		if _side_kinds[i] != MapFill.Side.FOOT:
			continue
		var edge := _sides[i]
		var a := _spot(edge.x)
		var b := _spot(edge.y)
		var middle := Vector2(a.x + b.x, a.z + b.z) * 0.5
		var across := Vector2(b.z - a.z, a.x - b.x).normalized() * 0.03
		if Geometry2D.is_point_in_polygon(middle + across, region):
			across = -across
		var outside := middle + across
		if absf(_ground.height(outside) - (a.y + b.y) * 0.5) > 0.01:
			continue
		a.y -= 0.01
		b.y -= 0.01
		var side := Vector3(across.x, 0, across.y)
		if side.cross(b - a).y < 0:
			side = -side
		strips.append_array([a - side, b - side, a + side, a + side, b - side, b + side])
	return strips


func _make_faces() -> void:
	if _fine:
		_find_seam()
		_go_into_walls()
	for i in range(0, triangles.size(), 3):
		var a := _spot(triangles[i])
		var b := _spot(triangles[i + 1])
		var c := _spot(triangles[i + 2])
		var normal := (c - a).cross(b - a)
		if normal.y < 0.0:
			var kept := b
			b = c
			c = kept
			normal = -normal
		if normal.y < 0.0001:
			continue
		faces.append_array([a, b, c])
		if surface_lift.is_valid():
			var ab := b - a
			var ac := c - a
			var base: float = surface_lift.call(a.x, a.z)
			ab.y += surface_lift.call(b.x, b.z) - base
			ac.y += surface_lift.call(c.x, c.z) - base
			normal = ac.cross(ab)
		# A sliver says nothing about how steep it is.
		if normal.length() > 0.4:
			var steep := rad_to_deg(normal.angle_to(Vector3.UP))
			# Nor does what lies deep in a rock.
			if steep > steepest and not [a, b, c].all(func(p: Vector3) -> bool: return _ground.height(Vector2(p.x, p.z)) > p.y + BURIED):
				steepest = steep
				steepest_at = Vector2(a.x, a.z)
