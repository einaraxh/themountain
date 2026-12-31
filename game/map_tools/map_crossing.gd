class_name MapCrossing
extends RefCounted
## Where the finished walls of a map really come up through its ground: the lines in which their
## triangles cut each other. Walls that run into each other get no line. It asks nothing about outlines or heights, so it stays right however
## rough the surfaces are made. Only for maps with a Spacing.

const SQUARE := 2.0
## Steeper than this is wall, the rest is ground.
const GROUND := 0.7
## Metres. Closer to a plane than this is on it, as where a slope ends right at a wall.
const TOUCH := 0.002
const SHORTEST := 0.01
## A wall lower than this is only unevenness, or LEAST for a platform on flat layers. The steep
## sides of ramps are no walls.
const LOWEST := 0.1
const LEAST := 0.015
const BESIDE := 0.03
const CLOSE := 0.005
## The same for a top that isn't level, whose triangles only come close to its real height.
const ROUGH := 0.04
const UNDER_IT := 0.1
## Ends this close are the same place.
const FINE := 0.001
const TOGETHER := 0.02
## An end this close to another line goes on to it.
const NEAR := 0.15
const GAP := 0.6

const NOWHERE := Vector2(INF, -INF)

var _ground := PackedVector3Array()
## The lowest and highest of each of its triangles.
var _reach := PackedVector2Array()
var _by_square := {}
## For each square the lowest and the highest ground in it.
var _spans := {}
var _heights: MapGround
var _slopes: MapHeightField
## Corners, and how many of the first ones have nothing near.
var _surfaces := []
var lines: Array[PackedVector3Array] = []
## In a map with a MapShape: everything solid there is, as it really is.
var _solids: Array[Dictionary] = []
var _border := Rect2()
## The ground of slopes and areas, with what goes on in under the walls beside them.
var _soft := MapHeightField.new()


## Every line of a map as it is shown now, each without a break.
static func find(map: PlatformMap) -> Array[PackedVector3Array]:
	var crossing := MapCrossing.new(map)
	crossing.work_out()
	return crossing.lines


## Only takes note of what is there, so that `work_out` can go on beside everything else.
func _init(map: PlatformMap) -> void:
	for one in map.platforms():
		if one.skin and not one.gone:
			_surfaces.append([one.faces.slice(0, one.exterior_corners) if one.exterior_corners < one.faces.size() else one.faces, one.plain, _solids.size() if map.shape() else -1, one.tones, one.top_corners])
			if map.shape():
				_border = one.bounds() if _solids.is_empty() else _border.merge(one.bounds())
				_solids.append({"line": one.outline(), "box": one.bounds(), "at": one._at(), "top": one.top, "rise": one.rise, "foot": one.foot, "open": one.open, "ramps": one.ramps().map(func(ramp: MapRamp) -> Array[Dictionary]: return ramp.cuts), "rocks": one.rocks, "shape": map.shape().about(one)})
	var slopes := map.slopes() if map.is_smoothed() else null
	if slopes:
		slopes.build()
		for slope in slopes.slopes:
			_surfaces.append([slope.faces + slope.walls + slope.hidden, 0, -1])
		_slopes = slopes.heights
	elif map.slopes():
		_surfaces.append([map.slopes().flat, 0, -1])
	for area in map.areas():
		if area.is_filled():
			_surfaces.append([area.made.faces + area.made.walls + area.made.hidden, 0, -1])
	_heights = MapGround.new(map, false, slopes != null)


## Fills `lines`. It touches nothing of the map, and takes a second or more.
func work_out() -> void:
	for one: Array in _surfaces:
		if one[2] < 0:
			for i in range(0, one[0].size(), 3):
				_soft.add(one[0][i], one[0][i + 1], one[0][i + 2])
	for one: Array in _surfaces:
		_add_ground(one[0], one[1], one[3] if one.size() > 3 else {})
	var cuts := []
	cuts.resize(_surfaces.size())
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: cuts[i] = _cut(_surfaces[i][0], _surfaces[i][4] if _surfaces[i].size() > 4 else 0), _surfaces.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	# Asked once here, since it remembers what is where, and that can't be done by many at a time.
	for some: Array in cuts:
		for p: Vector3 in some[0]:
			for x: float in [-SQUARE, SQUARE]:
				for z: float in [-SQUARE, SQUARE]:
					_heights.near(Vector2(p.x + x, p.z + z))
	var parts := []
	parts.resize(cuts.size())
	job = WorkerThreadPool.add_group_task(func(i: int) -> void: parts[i] = _seen(cuts[i][0], cuts[i][1], _surfaces[i][2], LEAST if _surfaces[i].size() > 3 else LOWEST), cuts.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var seen := PackedVector3Array()
	for part: PackedVector3Array in parts:
		seen.append_array(part)
	lines = _chain(_joined(seen))


func _seen(lines: PackedVector3Array, outs: PackedVector2Array, whose: int, least: float) -> PackedVector3Array:
	var seen := PackedVector3Array()
	for i in outs.size():
		_keep_seen(lines[i * 2], lines[i * 2 + 1], _is_base.bind(outs[i], whose, least), seen)
	return seen


## The highest there is at a place, slopes and all, but not what hangs in the air above `from`.
func _height(p: Vector2, from: float) -> float:
	var best := _heights.height_under(p, from)
	if _slopes:
		best = maxf(best, _slopes.at(p.x, p.y))
	# Between a ramp and the wall beside it there can be a crack, that only its hidden edge fills.
	var soft := _soft.at(p.x, p.y)
	return soft if soft > best and soft < from + CLOSE else best


## The lip beside this wall can be well below the platform maximum.
static func _top_at(one: Dictionary, p: Vector2) -> float:
	var top: float = one.rise.at(p) if one.rise else one.top
	return top + MapShape.own_height(one.shape, p.x, p.y)


## Whether the ground in front of a wall is seen here, and the wall goes on above it.
func _is_base(p: Vector3, out: Vector2, whose: int, least: float) -> bool:
	var here := Vector2(p.x, p.z)
	if not _solids.is_empty():
		# Past the end of the map there is no ground in front.
		if not _border.has_point(here + out * BESIDE) or _is_inside(p, here, here + out * CLOSE, whose):
			return false
		if whose >= 0:
			var its := _solids[whose]
			# The crossing must meet walkable ground on the exposed side.
			# A ramp lip has terrain below it, outside this tolerance.
			var ahead := _height(here + out * 0.1, p.y) - p.y
			return ahead >= -LOWEST and ahead <= LOWEST and _top_at(its, here) > p.y + LOWEST
	var before := _height(here + out * CLOSE, p.y) - p.y
	# Not where other ground lies over it, be it ever so little.
	return before > -LOWEST and before < CLOSE and _height(here - out * BESIDE, p.y) > p.y + least


## Whether a place is inside anything solid but the platform it is on, or under a slope.
func _is_inside(p: Vector3, here: Vector2, before: Vector2, whose: int) -> bool:
	# Exactly along a seam there may only be something a little further out.
	var out := (before - here).normalized() * BESIDE
	if _soft.at(before.x, before.y) > p.y + CLOSE or _soft.at(here.x + out.x, here.y + out.y) > p.y + UNDER_IT:
		return true
	if whose >= 0:
		for cuts: Array[Dictionary] in _solids[whose].ramps:
			if MapRamp.height_on(cuts, here + out - _solids[whose].at) > p.y + UNDER_IT:
				return true
	for n in _solids.size():
		var one := _solids[n]
		if n == whose or p.y <= one.foot or not one.box.has_point(here):
			continue
		if one.open.any(func(piece: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(here, piece)):
			continue
		var on_ramp := -INF
		for cuts: Array[Dictionary] in one.ramps:
			on_ramp = maxf(on_ramp, MapRamp.height_on(cuts, here - one.at))
		if on_ramp > -INF:
			if on_ramp > p.y + CLOSE:
				return true
			continue
		if _top_at(one, here) <= p.y + ROUGH or not Geometry2D.is_point_in_polygon(here, one.line):
			continue
		var far := MapFill._to_line(here, one.line + PackedVector2Array([one.line[0]]))
		var is_rock := false
		var under := false
		for rock: RockWall in one.rocks:
			if absf(rock.nearest(here).y - far) < 0.001:
				is_rock = true
				under = under or not rock.covers(here, p.y, TOUCH)
		if far > TOUCH if not is_rock else not under:
			return true
	return false


## Adds the part of a piece where `is_seen` holds. It may end anywhere, as where it runs in
## behind another wall.
func _keep_seen(a: Vector3, b: Vector3, is_seen: Callable, to: PackedVector3Array) -> void:
	var inside := minf(0.01 / a.distance_to(b), 0.3)
	var shares: Array[float] = [inside, 0.5, 1.0 - inside]
	var sees := shares.map(func(share: float) -> bool: return is_seen.call(a.lerp(b, share)))
	if not sees.has(false):
		to.append_array([a, b])
		return
	for k in 2:
		if not sees[k] and not sees[k + 1]:
			continue
		var from: float = shares[k]
		var until: float = shares[k + 1]
		if sees[k] != sees[k + 1]:
			var yes := from if sees[k] else until
			var no := until if sees[k] else from
			for step in 7:
				var middle := (yes + no) / 2.0
				if is_seen.call(a.lerp(b, middle)):
					yes = middle
				else:
					no = middle
			if sees[k]:
				until = yes
			else:
				from = yes
		if k == 0 and sees[0]:
			from = 0.0
		if k == 1 and sees[2]:
			until = 1.0
		if until > from:
			to.append_array([a.lerp(b, from), a.lerp(b, until)])


## The first `plain` corners are ground with nothing near it, and are left out. So are those in `rock`,
## which belong to a wall however flat they lie.
func _add_ground(faces: PackedVector3Array, plain: int, rock := {}) -> void:
	for i in range(plain, faces.size(), 3):
		if rock.has(i):
			continue
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if (c - a).cross(b - a).normalized().y < GROUND:
			continue
		var first := _ground.size()
		_ground.append_array([a, b, c])
		var low := minf(a.y, minf(b.y, c.y))
		var high := maxf(a.y, maxf(b.y, c.y))
		_reach.append(Vector2(low, high))
		for square in _squares(a, b, c):
			if not _by_square.has(square):
				_by_square[square] = PackedInt32Array()
				_spans[square] = Vector2(low, high)
			_by_square[square].append(first)
			var span: Vector2 = _spans[square]
			_spans[square] = Vector2(minf(span.x, low), maxf(span.y, high))


static func _squares(a: Vector3, b: Vector3, c: Vector3) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for x in range(floori((minf(a.x, minf(b.x, c.x)) - TOUCH) / SQUARE), floori((maxf(a.x, maxf(b.x, c.x)) + TOUCH) / SQUARE) + 1):
		for z in range(floori((minf(a.z, minf(b.z, c.z)) - TOUCH) / SQUARE), floori((maxf(a.z, maxf(b.z, c.z)) + TOUCH) / SQUARE) + 1):
			found.append(Vector2i(x, z))
	return found


## Both ends of every cut through the walls of one surface, and which way each wall faces.
func _cut(faces: PackedVector3Array, first_wall: int) -> Array:
	var lines := PackedVector3Array()
	var outs := PackedVector2Array()
	# The same one is found from both sides of an edge.
	var known := {}
	for i in range(first_wall, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var low := minf(a.y, minf(b.y, c.y))
		var high := maxf(a.y, maxf(b.y, c.y))
		if high - low < TOUCH:
			continue
		var tried := {}
		var normal := Vector3.ZERO
		# Most walls are high above the ground or deep in it: told as quickly as can be.
		var from := Vector2i(floori((minf(a.x, minf(b.x, c.x)) - TOUCH) / SQUARE), floori((minf(a.z, minf(b.z, c.z)) - TOUCH) / SQUARE))
		var to := Vector2i(floori((maxf(a.x, maxf(b.x, c.x)) + TOUCH) / SQUARE), floori((maxf(a.z, maxf(b.z, c.z)) + TOUCH) / SQUARE))
		for n in (to.x - from.x + 1) * (to.y - from.y + 1):
			var square := Vector2i(from.x + n % (to.x - from.x + 1), from.y + n / (to.x - from.x + 1))
			var span: Vector2 = _spans.get(square, NOWHERE)
			if span.x > high + TOUCH or span.y < low - TOUCH:
				continue
			if normal == Vector3.ZERO:
				normal = (c - a).cross(b - a).normalized()
				if absf(normal.y) >= GROUND:
					break
			for first: int in _by_square[square]:
				var reach := _reach[first / 3]
				if reach.x > high + TOUCH or reach.y < low - TOUCH or tried.has(first):
					continue
				tried[first] = true
				var line := _between([a, b, c], normal, [_ground[first], _ground[first + 1], _ground[first + 2]])
				if line.size() == 2:
					var one := (line[0] / FINE).round()
					var other := (line[1] / FINE).round()
					var key := [minf(one.x, other.x), minf(one.z, other.z), one.y + other.y, one.x + other.x, one.z + other.z, (normal * 9.0).round()]
					if known.has(key):
						continue
					known[key] = true
					lines.append_array(line)
					outs.append(Vector2(normal.x, normal.z).normalized())
	return [lines, outs]


## The line two triangles have in common, or nothing.
static func _between(one: Array[Vector3], normal: Vector3, other: Array[Vector3]) -> PackedVector3Array:
	var in_other := _through(other, normal, normal.dot(one[0]))
	if in_other.size() < 2:
		return PackedVector3Array()
	var its_normal := (other[2] - other[0]).cross(other[1] - other[0]).normalized()
	var in_one := _through(one, its_normal, its_normal.dot(other[0]))
	if in_one.size() < 2:
		return PackedVector3Array()
	var way := (in_one[1] - in_one[0]).normalized()
	var start := in_one[0]
	var long := way.dot(in_one[1] - start)
	var from := way.dot(in_other[0] - start)
	var to := way.dot(in_other[1] - start)
	var first := maxf(minf(from, to), 0.0)
	var last := minf(maxf(from, to), long)
	if last - first < SHORTEST:
		return PackedVector3Array()
	return PackedVector3Array([start + way * first, start + way * last])


## The two places furthest apart where a triangle meets a plane.
static func _through(three: Array[Vector3], normal: Vector3, far: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	var offs := [normal.dot(three[0]) - far, normal.dot(three[1]) - far, normal.dot(three[2]) - far]
	if (offs[0] > TOUCH and offs[1] > TOUCH and offs[2] > TOUCH) or (offs[0] < -TOUCH and offs[1] < -TOUCH and offs[2] < -TOUCH):
		return found
	for k in 3:
		var next := (k + 1) % 3
		if absf(offs[k]) <= TOUCH:
			found.append(three[k])
		elif absf(offs[next]) > TOUCH and offs[k] * offs[next] < 0.0:
			found.append(three[k].lerp(three[next], offs[k] / (offs[k] - offs[next])))
	if found.size() == 3:
		# All in the plane: two surfaces on top of each other, and no line.
		return PackedVector3Array()
	return found


static func _spot(p: Vector3) -> Vector3i:
	return Vector3i((p / TOGETHER).round())


## The ends that nothing goes on from.
static func _loose(pieces: PackedVector3Array) -> PackedVector3Array:
	var next := {}
	for i in pieces.size():
		var a := _spot(pieces[i])
		var b := _spot(pieces[i ^ 1])
		if a != b:
			next.get_or_add(a, {pieces[i]: 0})[b] = true
	var found := PackedVector3Array()
	for a: Vector3i in next:
		if next[a].size() == 2:
			found.append(next[a].keys()[0])
	return found


## With a piece more from every loose end to the nearest other line, if there is one close by. A
## line is only seen until just before the wall it runs into.
func _joined(pieces: PackedVector3Array) -> PackedVector3Array:
	var found := pieces.duplicate()
	var from := {}
	for i in pieces.size() if not _solids.is_empty() else 0:
		from[_spot(pieces[i])] = _spot(pieces[i ^ 1])
	var loose := _loose(pieces)
	for end in loose:
		var own := _spot(end)
		# Where walls cut each other, not to the line it comes from either.
		var back: Vector3i = from.get(own, own)
		var best := NEAR
		var on := -1
		var to := end
		for i in range(0, found.size(), 2):
			var a := found[i]
			var b := found[i + 1]
			if end.y < minf(a.y, b.y) - NEAR or end.y > maxf(a.y, b.y) + NEAR or end.x < minf(a.x, b.x) - NEAR or end.x > maxf(a.x, b.x) + NEAR or end.z < minf(a.z, b.z) - NEAR or end.z > maxf(a.z, b.z) + NEAR:
				continue
			if _spot(a) == own or _spot(b) == own or _spot(a) == back or _spot(b) == back:
				continue
			var p := Geometry3D.get_closest_point_to_segment(end, a, b)
			if p.distance_to(end) < best:
				best = p.distance_to(end)
				on = i
				to = p
		if on < 0:
			_bridge(end, loose, found)
			continue
		var after := found[on + 1]
		found[on + 1] = to
		found.append_array([to, after, end, to])
	return found


## On flat layers, from one loose end to another at the same height that is only a step away: where two
## layers of the same height meet, one goes in a hair under the other, and the line stops short there.
func _bridge(end: Vector3, loose: PackedVector3Array, found: PackedVector3Array) -> void:
	if not _solids.is_empty():
		return
	var best := GAP
	var to := end
	for other in loose:
		var far := other.distance_to(end)
		if far < best and far > TOGETHER and absf(other.y - end.y) < ROUGH:
			best = far
			to = other
	if to != end:
		found.append_array([end, to])


## Lines out of loose pieces.
static func _chain(pieces: PackedVector3Array) -> Array[PackedVector3Array]:
	var stubs := {}
	for end in _loose(pieces):
		stubs[_spot(end)] = true
	var at := {}
	var ends := {}
	for i in range(0, pieces.size(), 2):
		var a := Vector3i((pieces[i] / TOGETHER).round())
		var b := Vector3i((pieces[i + 1] / TOGETHER).round())
		# Nor does a stub a hair long lead anywhere.
		if a == b or (pieces[i].distance_to(pieces[i + 1]) < TOGETHER and (stubs.has(a) or stubs.has(b))):
			continue
		at[a] = pieces[i]
		at[b] = pieces[i + 1]
		# A cut along an edge is found from both sides of it.
		ends.get_or_add(a, {})[b] = true
		ends.get_or_add(b, {})[a] = true
	var found: Array[PackedVector3Array] = []
	var starts := ends.keys()
	# Those that are the end of a line first, and then the round ones.
	starts.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return ends[a].size() % 2 > ends[b].size() % 2)
	for start: Vector3i in starts:
		while not ends[start].is_empty():
			var line := PackedVector3Array([at[start]])
			var here := start
			while not ends[here].is_empty():
				var next: Vector3i = ends[here].keys()[0]
				ends[here].erase(next)
				ends[next].erase(here)
				line.append(at[next])
				here = next
			found.append(line)
	return found

