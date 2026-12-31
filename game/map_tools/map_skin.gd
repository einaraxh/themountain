class_name MapSkin
extends RefCounted
## The finished surface of one platform: its top, its walls and its ramps, divided into triangles
## of the same size. It is what is seen and what is stood on, so its edge is the edge. Only a map
## with a Spacing (PlatformMap) has them.
##
## It doesn't care what is around it. Walls have the same rows all the way round and go on down
## through the ground, and the ground goes on in under them. What is entirely hidden inside other
## platforms is left out, and that is all the others are used for.

## Points of the grid inside, along the side of a square. The top is worked out a square at a time.
const SQUARE := 8
const ROWS := 9
## Room between the edge and the grid, in spacings.
const CLEAR := 0.55
## A top at the very same height as another goes this much in under it.
const UNDER := 0.05
const HAIR := 0.02
## Metres that all surfaces go on inside others before anything is left out.
const INSIDE := 1.5

## Three corners to a triangle.
var corners := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
## So many corners at the beginning are level ground with nothing near.
var plain := 0
## End of the top surface, before walls and ramp sides are added.
var top_corners := 0
## End of the exterior mesh, before concealed bridge supports.
var exterior_corners := 0
## Edges the top couldn't follow. There should be none.
var broken := []

var _space := 1.5
var _top := 0.0
var _foot := 0.0
## What its top follows where it isn't level, and the lowest that gets.
var _rise: RefCounted
var _low := 0.0
var _step := 1.5
var _top_color: Color
var _wall_color: Color
## What is level at the top, on the map, and the same without a strip along the edge.
var _region: Array[PackedVector2Array] = []
var _inner: Array[PackedVector2Array] = []
## Where slopes take its place. It shares every point along them. And the same, with a strip round it.
var _holes: Array[PackedVector2Array] = []
var _round_holes: Array[PackedVector2Array] = []
## Those of areas, that take the walls along.
var _open: Array[PackedVector2Array] = []
## For each ramp its rows, from the foot up: outer place, inner place, height.
var _ramps := []
## The platforms that can hide some of this one, and whether each comes before it: of two walls
## in the same place, or two tops, only the first is seen.
var _others: Array[Dictionary] = []
var _box := Rect2()
## Its walls, where they are rock.
var rocks: Array[RockWall] = []
## What MapShape found out about it, in a map that has one.
var _shape := {}
var _line: PackedVector2Array
var _climbs := []
## How far the points of its outline have been moved from the smooth one, which its rock follows.
var _shifts := {}
var _smooth := PackedVector2Array()
## For each climb the triangles that are its own, by their first corner. They are not in the mesh.
var climb_faces := {}
## How bright a triangle is painted, by its first corner, where it isn't 1.
var tones := {}
var _river: RiverBed
var _chance := 0
## Squares with nothing near, and where there are layers that may be slopes.
var _plain: Array[Rect2] = []
var _marked: Array[Rect2] = []


## Everything a platform's surface depends on, for all platforms of a map, the lowest first.
static func gather(map: PlatformMap) -> Array[Dictionary]:
	var shape := map.shape()
	var found: Array[Dictionary] = []
	for one in map.platforms():
		if not one.solid:
			continue
		var at := Transform2D(0.0, Vector2(one.position.x, one.position.z))
		var ramps := []
		for ramp in one.ramps():
			if ramp.cuts.is_empty():
				continue
			var rows := []
			for cut in ramp.cuts:
				if cut.t >= 0.0:
					rows.append([at * (cut.outer as Vector2), at * (cut.inner as Vector2), cut.height])
			var taken := at * ramp.exact_footprint(-INF)
			ramps.append({"rows": rows, "taken": taken, "box": _box_of(taken)})
		var line := one.outline()
		# What is level at the top, without the ramps.
		var level: Array[PackedVector2Array] = [line]
		for ramp: Dictionary in ramps:
			level = MapSlope._without(level, [ramp.taken])
		if not ramps.is_empty():
			# Cutting drops the points on straight lines. They come back, with those of the ramps.
			var points := line.duplicate()
			for ramp: Dictionary in ramps:
				points.append_array(ramp.taken)
				var end: Array = ramp.rows[-1]
				points.append_array(_across(end[0], end[1], map.spacing))
			for n in level.size():
				level[n] = _with_points(level[n], points)
		var holes: Array[PackedVector2Array] = []
		if map.slopes():
			for slope in map.slopes().slopes:
				if not slope.seam.is_empty() and is_equal_approx(slope.seam_height, one.top) and slope.platform != one and not Geometry2D.intersect_polygons(slope.seam, line).is_empty():
					holes.append(slope.seam)
		if not one.open.is_empty():
			holes.append_array(one.open)
			# So that its walls stop exactly where the area begins.
			for n in level.size():
				for piece in one.open:
					level[n] = _with_points(level[n], piece)
		found.append({"holes": holes, "open": one.open, "platform": one, "line": line, "level": level, "box": _box_of(line), "top": one.top, "rise": one.rise, "low": one.rise.low if one.rise else one.top, "foot": one.foot, "kind": one.kind, "ramps": ramps, "marked": one.to_be_smoothed, "shape": shape.about(one) if shape else {}, "chance": shape.chance if shape else 0, "river": map.river if map.river and not map.river.is_over(one) else null, "shifts": one.shifts, "climbs": one.climbs().map(func(climb: MapClimb) -> Array[Vector2]: return climb.ends(at))})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.top < b.top)
	return found


## Evenly spaced from one side of a ramp to the other.
static func _across(from: Vector2, to: Vector2, spacing: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	var many := maxi(roundi(from.distance_to(to) / spacing), 1)
	for k in many + 1:
		found.append(from.lerp(to, float(k) / many))
	return found


## The same line, with every one of these points that lies on it.
static func _with_points(line: PackedVector2Array, points: PackedVector2Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		found.append(a)
		var on := []
		for p in points:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < 0.002 and p.distance_to(a) > 0.01 and p.distance_to(b) > 0.01:
				on.append([a.distance_to(p), p])
		on.sort()
		for one: Array in on:
			if found[-1].distance_to(one[1]) > 0.01:
				found.append(one[1])
	return found


static func _box_of(line: PackedVector2Array) -> Rect2:
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	return box


func _init(all: Array[Dictionary], which: int, spacing: float) -> void:
	var it := all[which]
	_space = spacing
	_top = it.top
	_foot = it.foot
	_rise = it.get("rise")
	_low = it.get("low", _top)
	_step = MapSkin.row_step(_top, _foot, spacing)
	_top_color = MapPlatform.TOPS[it.kind].srgb_to_linear()
	_wall_color = MapPlatform.WALLS[it.kind].srgb_to_linear()
	_box = it.box
	_region = it.level
	_holes = it.holes
	_open = it.open
	_line = it.line
	_shape = it.get("shape", {})
	_chance = it.get("chance", 0)
	_climbs = it.get("climbs", [])
	_river = it.get("river")
	_shifts = it.get("shifts", {})
	_smooth = _line.duplicate()
	for i in _smooth.size():
		_smooth[i] -= MapPlatform.shift_of(_shifts, _smooth[i])
	for ramp: Dictionary in it.ramps:
		_ramps.append(ramp.rows)
		_box = _box.merge(ramp.box)
	for n in all.size():
		if n != which and all[n].marked:
			_marked.append(all[n].box)
		# What is to be a slope may be gone, and then nothing may be missing behind it.
		if n != which and all[n].box.grow(1.0).intersects(_box) and (it.marked or not all[n].marked):
			var other := all[n].duplicate()
			other.first = n < which
			other.deep = [] as Array[PackedVector2Array]
			for piece: PackedVector2Array in other.level:
				other.deep.append_array(Geometry2D.offset_polygon(piece, -INSIDE - _deepest(other)))
			_others.append(other)


## Metres between two rows of a wall.
static func row_step(top: float, foot: float, spacing: float) -> float:
	return (top - foot) / maxi(roundi((top - foot) / spacing), 1)


## Can be run beside others of its kind.
func make() -> void:
	for piece in _region:
		_inner.append_array(Geometry2D.offset_polygon(piece, -CLEAR * _space))
	for hole in _holes:
		_round_holes.append_array(Geometry2D.offset_polygon(hole, CLEAR * _space))
	_lay_top()
	_put_plain_first()
	_lift_top()
	top_corners = corners.size()
	for piece in _region:
		_lay_wall(piece)
	for rows: Array in _ramps:
		_lay_ramp(rows)
	exterior_corners = corners.size()
	if _rise and "margin" in _rise and _rise.margin > 0.0:
		_lay_roots(_rise.from, _rise.to)
		_lay_roots(_rise.to, _rise.from)
	_box = Rect2()
	_inner.clear()


static func _deepest(it: Dictionary) -> float:
	var most := 0.0
	for deep: float in it.get("shape", {}).get("deep", PackedFloat32Array()):
		most = maxf(most, deep)
	return most if it.get("shifts", {}).is_empty() else most + OutlineJag.CLIFF


## --- what is hidden -----------------------------------------------------------------------------

## How high another platform is at a place, or -INF beside it.
static func _height_of(other: Dictionary, p: Vector2) -> float:
	for ramp: Dictionary in other.ramps:
		if ramp.box.has_point(p) and Geometry2D.is_point_in_polygon(p, ramp.taken):
			return _ramp_height(ramp.rows, p)
	if not other.box.has_point(p):
		return -INF
	if not other.open.is_empty() and MapFill._is_in(p, other.open):
		return -INF
	if Geometry2D.is_point_in_polygon(p, other.line) or other.get("more", []).any(func(piece: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, piece)):
		return other.rise.at(p) if other.get("rise") else other.top
	return -INF


static func _ramp_height(rows: Array, p: Vector2) -> float:
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		if Geometry2D.is_point_in_polygon(p, PackedVector2Array([a[0], a[1], b[1], b[0]])):
			var to_a := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a[0], a[1]))
			var to_b := p.distance_to(Geometry2D.get_closest_point_to_segment(p, b[0], b[1]))
			return lerpf(a[2], b[2], to_a / maxf(to_a + to_b, 0.0001))
	return -INF


## Whether something else is on top here.
func _is_covered(p: Vector2, height: float, by: Array[Dictionary]) -> bool:
	for other in by:
		if other.foot <= height:
			var its := _height_of(other, p)
			if its > height + 0.001 or (other.first and is_equal_approx(its, height)):
				return true
	return false


## Whether nothing of a triangle can be seen between the platforms that lie over it.
static func _is_buried(three: PackedVector2Array, over: Array[PackedVector2Array]) -> bool:
	var left: Array[PackedVector2Array] = [three]
	for piece in over:
		var next: Array[PackedVector2Array] = []
		for one in left:
			next.append_array(Geometry2D.clip_polygons(one, piece))
		if next.is_empty():
			return true
		left = next
	return left.all(func(one: PackedVector2Array) -> bool: return MapSlope._area(one) < 0.0001)


func _level(p: Vector2) -> float:
	return _rise.at(p) if _rise else _top


## Where its underside is, if it hangs in the air. That of a bridge (map_bridge.gd) is an arch.
func _bottom(p: Vector2) -> float:
	return _rise.under(p) if _rise and _rise.has_method(&"under") else _foot


## The height of the top at its edge: a little lower where it goes in under one of the same height.
func _edge_height(p: Vector2) -> float:
	if _rise:
		return _level(p)
	for other in _others:
		if other.first and is_equal_approx(other.top, _top) and is_equal_approx(_height_of(other, p), _top):
			return _top - UNDER
	return _top


## --- the top ------------------------------------------------------------------------------------

func _lay_top() -> void:
	var under := _others.any(func(other: Dictionary) -> bool: return other.top <= _foot) and _is_in_the_air()
	var edges := {}
	for piece: PackedVector2Array in _region + _holes:
		for i in piece.size():
			if _is_there(piece, i):
				edges[_key(piece[i], piece[(i + 1) % piece.size()])] = true
	var side := SQUARE * _space
	for x in range(floori(_box.position.x / side), floori(_box.end.x / side) + 1):
		for z in range(floori(_box.position.y / side), floori(_box.end.y / side) + 1):
			_lay_square(Rect2(Vector2(x, z) * side, Vector2.ONE * side), edges, under)
	broken = edges.keys()


func _is_in_the_air() -> bool:
	for p in _region[0]:
		if _others.all(func(other: Dictionary) -> bool: return other.foot > _foot or _height_of(other, p) < _foot - 0.01):
			return true
	return false


## Whether an edge of its outline or of a hole is really an edge of its top.
func _is_there(piece: PackedVector2Array, i: int) -> bool:
	if _open.is_empty():
		return true
	var middle := (piece[i] + piece[(i + 1) % piece.size()]) / 2.0
	return MapFill._is_in(middle, _region) if _holes.has(piece) else not MapFill._is_in(middle, _open)


static func _key(a: Vector2, b: Vector2) -> Vector4:
	return Vector4(a.x, a.y, b.x, b.y) if a < b else Vector4(b.x, b.y, a.x, a.y)


## Joins all points near a square, and keeps the triangles that have their middle in it.
func _lay_square(square: Rect2, edges: Dictionary, under: bool) -> void:
	var margin := _space * 3.0
	var wide := square.grow(margin)
	var by: Array[Dictionary] = []
	var frame := PackedVector2Array([wide.position, Vector2(wide.end.x, wide.position.y), wide.end, Vector2(wide.position.x, wide.end.y)])
	var hidden := false
	var over: Array[PackedVector2Array] = []
	for other in _others:
		if other.box.intersects(wide) and (other.top > _low or (other.first and is_equal_approx(other.top, _low))) and other.foot <= _top:
			if (other.low > _top or (other.first and _low == _top and is_equal_approx(other.low, _top))) and other.foot <= _low and other.level.any(func(piece: PackedVector2Array) -> bool: return Geometry2D.clip_polygons(frame, piece).is_empty()):
				hidden = true
				break
			# Only what there is of it here, which is much quicker to ask.
			var near: Array[PackedVector2Array] = Geometry2D.intersect_polygons(frame, other.line)
			if not near.is_empty():
				var small := other.duplicate()
				small.line = near[0]
				small.more = near.slice(1)
				by.append(small)
				# Only what is higher than all of this one can bury a triangle for certain.
				for piece: PackedVector2Array in other.deep if other.low > _top - 0.01 else []:
					over.append_array(Geometry2D.intersect_polygons(frame, piece))
	var region: Array[PackedVector2Array] = []
	for piece in _region:
		region.append_array(Geometry2D.intersect_polygons(frame, piece))
	if region.is_empty():
		return
	# Only classify points against nearby holes. Polygon containment can
	# report a hit outside a seam's bounds when its ray grazes many collinear edges.
	var holes: Array[PackedVector2Array] = []
	var hole_bounds: Array[Rect2] = []
	var by_hole := false
	for hole in _holes:
		var bounds := _box_of(hole)
		by_hole = by_hole or bounds.intersects(wide, true)
		if bounds.intersects(square, true):
			holes.append(hole)
			hole_bounds.append(bounds)
	var by_river := _river != null and _river.box.intersects(wide) and _river.to_line(square.get_center()) < _river.reach + wide.size.x * 0.75
	if by.is_empty() and not by_hole and not by_river and not hidden and not under and _pattern.has(spacing_key(_space)) and region.size() == 1 and absf(MapSlope._area(region[0]) - wide.get_area()) < 0.001:
		# Nothing near: the same triangles as in every such square.
		if _marked.any(func(box: Rect2) -> bool: return box.intersects(wide)):
			_lay_pattern(square)
		else:
			_plain.append(square)
		return
	var points := PackedVector2Array()
	# The grid keeps out of the circles over long edges, or they would not be edges of triangles.
	var long := PackedVector2Array()
	for piece: PackedVector2Array in _region + _holes:
		for i in piece.size():
			if wide.has_point(piece[i]):
				points.append(piece[i])
				var next := piece[(i + 1) % piece.size()]
				if piece[i].distance_to(next) > CLEAR * 2.0 * _space:
					long.append_array([piece[i], next])
				if hidden and square.has_point((piece[i] + next) / 2.0):
					edges.erase(_key(piece[i], next))
	if hidden:
		return
	var own := points.size()
	var room: Array[PackedVector2Array] = []
	for piece in _inner:
		room.append_array(Geometry2D.intersect_polygons(frame, piece))
	var row_height := square.size.y / ROWS
	var first := floori(wide.position.y / row_height)
	var covered := {}
	var rails := []
	for p: Vector2 in _rise.rails if _rise else PackedVector2Array():
		if wide.has_point(p) and MapFill._is_in(p, room):
			rails.append(p)
	points.append_array(rails)
	for row in range(first, floori(wide.end.y / row_height) + 1):
		var shift := 0.5 if posmod(row, 2) else 0.0
		for column in range(floori(wide.position.x / _space), floori(wide.end.x / _space) + 1):
			var p := Vector2((column + shift) * _space, row * row_height)
			for piece in room:
				if Geometry2D.is_point_in_polygon(p, piece):
					var free := not rails.any(func(rail: Vector2) -> bool: return rail.distance_squared_to(p) < _space * _space * 0.4)
					free = free and (not by_hole or not MapFill._is_in(p, _round_holes)) and not (by_river and _river.takes(p))
					for i in range(0, long.size(), 2):
						free = free and (p - long[i]).dot(p - long[i + 1]) > 0.0
					if free:
						points.append(p)
					break
	for lane: PackedVector2Array in _river.lanes if by_river else []:
		for p in lane:
			if wide.has_point(p) and MapFill._is_in(p, room) and not (by_hole and MapFill._is_in(p, _round_holes)):
				points.append(p)
	if points.size() < 3:
		return
	var heights := PackedFloat32Array()
	heights.resize(points.size())
	heights.fill(_top)
	for i in points.size():
		if _rise:
			heights[i] = _level(points[i])
		if not by.is_empty() and _is_covered(points[i], heights[i], by):
			covered[i] = true
			heights[i] = _edge_height(points[i])
	var joined := Geometry2D.triangulate_delaunay(points)
	for i in range(0, joined.size(), 3):
		var a := joined[i]
		var b := joined[i + 1]
		var c := joined[i + 2]
		var middle := (points[a] + points[b] + points[c]) / 3.0
		# One square has the line to its left and above it, never both.
		if middle.x < square.position.x or middle.y < square.position.y or middle.x >= square.end.x or middle.y >= square.end.y:
			continue
		if not region.any(func(piece: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(middle, piece)):
			continue
		var in_hole := false
		for n in holes.size():
			if hole_bounds[n].has_point(middle) and Geometry2D.is_point_in_polygon(middle, holes[n]):
				in_hole = true
				break
		if in_hole:
			continue
		for pair: Vector2i in [Vector2i(a, b), Vector2i(b, c), Vector2i(c, a)]:
			if pair.x < own and pair.y < own:
				edges.erase(_key(points[pair.x], points[pair.y]))
		if covered.has(a) and covered.has(b) and covered.has(c) and _is_buried(PackedVector2Array([points[a], points[b], points[c]]), over):
			continue
		var three: Array[Vector3] = []
		for k: int in [a, b, c]:
			three.append(Vector3(points[k].x, heights[k], points[k].y))
		_face(three[0], three[1], three[2], Vector3.UP, _paint_of([points[a], points[b], points[c]]))
		if under:
			for k in 3:
				three[k].y = _bottom(Vector2(three[k].x, three[k].z))
			_face(three[0], three[1], three[2], Vector3.DOWN, _wall_color)


## The way up a ramp has a colour of its own, and its sides are land, or rock where they are steep.
func _paint_of(three: Array) -> Color:
	if _rise == null or _rise.fall <= 0.0:
		return _top_color
	if three.all(_rise.is_way):
		return MapPlatform.RAMP.srgb_to_linear()
	return _top_color if _rise.fall < 1.0 else _wall_color


## Every top but the ones that have to be exact is a little higher or lower from place to place.
func _lift_top() -> void:
	if _shape.is_empty():
		return
	for i in range(0, corners.size(), 3):
		if normals[i].y < 0.0:
			continue
		for k in 3:
			corners[i + k].y += MapShape.own_height(_shape, corners[i + k].x, corners[i + k].z)


## The triangles of a square with nothing near, at its own corner and at height 0, for each spacing.
## Two of each, since every other square begins with a row that is moved half a step.
static var _pattern := {}


static func spacing_key(spacing: float) -> int:
	return roundi(spacing * 1000.0)


## Has to be done once before surfaces are made beside each other.
static func prepare(spacing: float) -> void:
	if _pattern.has(spacing_key(spacing)):
		return
	var side := SQUARE * spacing
	var both: Array[MapSkin] = []
	for n in 2:
		var line := PackedVector2Array([Vector2(-side, side * (n - 1)), Vector2(side * 2.0, side * (n - 1)), Vector2(side * 2.0, side * (n + 2)), Vector2(-side, side * (n + 2))])
		var it: Dictionary = {"line": line, "level": [line] as Array[PackedVector2Array], "box": _box_of(line), "top": 0.0, "foot": -1.0, "kind": 0, "ramps": [], "marked": false, "holes": [] as Array[PackedVector2Array], "open": [] as Array[PackedVector2Array]}
		var one := MapSkin.new([it] as Array[Dictionary], 0, spacing)
		one._inner = [line]
		one._lay_square(Rect2(0, side * n, side, side), {}, false)
		for i in one.corners.size():
			one.corners[i].z -= side * n
		both.append(one)
	_pattern[spacing_key(spacing)] = both


func _put_plain_first() -> void:
	var rest: Array = [corners, normals, colors, uvs]
	corners = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	uvs = PackedVector2Array()
	for square in _plain:
		_lay_pattern(square)
	plain = corners.size()
	corners.append_array(rest[0])
	normals.append_array(rest[1])
	colors.append_array(rest[2])
	uvs.append_array(rest[3])


func _lay_pattern(square: Rect2) -> void:
	var one: MapSkin = _pattern[spacing_key(_space)][posmod(roundi(square.position.y / square.size.y), 2)]
	var its := Transform3D(Basis.IDENTITY, Vector3(square.position.x, _top, square.position.y)) * one.corners
	var facing := one.normals.duplicate()
	for i in its.size() if _rise else 0:
		its[i].y = _level(Vector2(its[i].x, its[i].z))
	for i in range(0, its.size() if _rise else 0, 3):
		var normal := (its[i + 2] - its[i]).cross(its[i + 1] - its[i]).normalized()
		for k in 3:
			facing[i + k] = normal
	corners.append_array(its)
	normals.append_array(facing)
	uvs.append_array(one.uvs)
	var paints := PackedColorArray()
	paints.resize(one.corners.size())
	paints.fill(_top_color)
	colors.append_array(paints)


## --- the walls ----------------------------------------------------------------------------------

## The wall round a piece of the top, down to the foot of the platform.
func _lay_wall(line: PackedVector2Array) -> void:
	# An arch needs a column ending at its own underside at every point.
	if not (_rise and _rise.has_method(&"under")) and _lay_rock(line):
		return
	var way := -1.0 if Geometry2D.is_polygon_clockwise(line) else 1.0
	var columns: Array[PackedVector3Array] = []
	for p in line:
		columns.append(_column(p, _edge_height(p)))
	for i in line.size():
		var next := (i + 1) % line.size()
		if not _is_there(line, i):
			continue
		_lay_strip(columns[i], columns[next], (line[next] - line[i]).orthogonal().normalized() * way)


## The same wall as rock, if it is high enough for that anywhere.
func _lay_rock(line: PackedVector2Array) -> bool:
	if _shape.is_empty():
		return false
	var walk := OutlineWalk.new(_line)
	var many := line.size()
	var way := -1.0 if Geometry2D.is_polygon_clockwise(line) else 1.0
	var ins := PackedVector2Array()
	var deep := PackedFloat32Array()
	var high := PackedFloat32Array()
	var lifts := PackedFloat32Array()
	var smooth := PackedVector2Array()
	for p in line:
		smooth.append(p - MapPlatform.shift_of(_shifts, p))
	for i in many:
		var p := line[i]
		var before := (smooth[i] - smooth[posmod(i - 1, many)]).normalized()
		var after := (smooth[(i + 1) % many] - smooth[i]).normalized()
		ins.append((before + after).orthogonal().normalized() * -way)
		var place := walk.nearest(p)
		var on := maxi(walk.corners.bsearch(fposmod(place + 0.001, walk.length), false) - 1, 0)
		var next := (on + 1) % walk.corners.size()
		var share := clampf((place - walk.corners[on]) / maxf(walk.line[on].distance_to(walk.line[next]), 0.001), 0.0, 1.0)
		# Along a ramp it is not the edge of the platform.
		var is_edge := walk.at(place).distance_to(p) < 0.02
		deep.append(lerpf(_shape.deep[on], _shape.deep[next], share) if is_edge else 0.0)
		high.append(lerpf(_shape.high[on], _shape.high[next], share) if is_edge else 0.0)
		lifts.append(MapShape.own_height(_shape, p.x, p.y) + _edge_height(p) - _top)
	if not Array(high).any(func(height: float) -> bool: return height >= MapShape.STRICT):
		return false
	# From one opening to the next, or all the way round.
	var there := []
	for i in many:
		var next := (i + 1) % many
		var middle := (line[i] + line[next]) / 2.0
		var is_edge := walk.at(walk.nearest(middle)).distance_to(middle) < 0.02
		there.append(is_edge and _is_there(line, i))
		if not is_edge:
			# Along a ramp it stays straight, since the ramp ends exactly there.
			_lay_strip(_column(line[i], _top), _column(line[next], _top), (line[next] - line[i]).orthogonal().normalized() * way)
	var first := 0
	if there.has(false):
		first = there.find(false) + 1
	var k := 0
	while k < many:
		var run := PackedInt32Array()
		while k < many and there[(first + k) % many]:
			run.append((first + k) % many)
			k += 1
		if not run.is_empty():
			run.append((first + k) % many)
			_add_rock(run, line, smooth, ins, deep, high, lifts, way)
		k += 1
	return true


func _add_rock(run: PackedInt32Array, line: PackedVector2Array, smooth: PackedVector2Array, ins: PackedVector2Array, deep: PackedFloat32Array, high: PackedFloat32Array, lifts: PackedFloat32Array, way: float) -> void:
	var its_line := PackedVector2Array()
	var its_shifts := PackedVector2Array()
	var its_ins := PackedVector2Array()
	var its_deep := PackedFloat32Array()
	var its_high := PackedFloat32Array()
	var its_lifts := PackedFloat32Array()
	var fixed := PackedInt32Array()
	for i in run:
		for ends: Array[Vector2] in _climbs:
			if ends.any(func(p: Vector2) -> bool: return p.distance_to(line[i]) < 0.01):
				fixed.append(its_line.size())
		its_line.append(smooth[i])
		its_shifts.append(line[i] - smooth[i])
		its_ins.append(ins[i])
		its_deep.append(deep[i])
		its_high.append(high[i])
		its_lifts.append(lifts[i])
	var rock := RockWall.new(_smooth, its_line, its_shifts, its_ins, its_deep, its_high, its_lifts, _top, _foot, _space, fixed, _chance, _climbs)
	rocks.append(rock)
	for i in range(0, rock.corners.size(), 3):
		var a := rock.corners[i]
		var b := rock.corners[i + 1]
		var c := rock.corners[i + 2]
		if not _is_deep_down(a, b, c):
			# Its middle, since a corner of it may be where the next side begins.
			var n := rock._find((rock.along[i] + rock.along[i + 1] + rock.along[i + 2]) / 3.0)
			var out := (its_line[n + 1] - its_line[n]).orthogonal() * way
			var before := corners.size()
			_face(a, b, c, Vector3(out.x, 0.0, out.y), _wall_color)
			var climb := rock.climb_at((rock.along[i] + rock.along[i + 1] + rock.along[i + 2]) / 3.0)
			if corners.size() > before:
				tones[before] = rock.tones[i / 3]
			if climb >= 0 and corners.size() > before:
				climb_faces.get_or_add(climb, PackedInt32Array()).append(before)


## Whether a triangle lies so deep in another platform that nobody can see it, however that one's
## walls go in.
func _is_deep_down(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var low := minf(a.y, minf(b.y, c.y))
	var high := maxf(a.y, maxf(b.y, c.y))
	for other in _others:
		if low < other.foot or high > other.low - INSIDE:
			continue
		if [a, b, c].all(func(p: Vector3) -> bool: return _is_deep_in(other, Vector2(p.x, p.z))):
			return true
	return false


static func _is_deep_in(other: Dictionary, p: Vector2) -> bool:
	return other.box.has_point(p) and MapFill._is_in(p, other.deep) and not MapFill._is_in(p, other.open)


## The points of a wall straight below a place. Their heights are the same all round the platform.
func _column(p: Vector2, height: float) -> PackedVector3Array:
	var column := PackedVector3Array([Vector3(p.x, height, p.y)])
	var bottom := _bottom(p)
	for row in range(1, roundi((_top - _foot) / _step) + 1):
		var next := _top - row * _step
		if next < height - _step * 0.25 and next > bottom + (_step * 0.25 if bottom > _foot else -1.0):
			column.append(Vector3(p.x, next, p.y))
	if bottom > _foot:
		column.append(Vector3(p.x, bottom, p.y))
	return column


func _lay_strip(one: PackedVector3Array, other: PackedVector3Array, out: Vector2) -> void:
	var hidden := _hidden_beside(Vector2(one[0].x, one[0].z), Vector2(other[0].x, other[0].z), out)
	var facing := Vector3(out.x, 0.0, out.y)
	# Both from the bottom up, always on with the lower one.
	var a := one.size() - 1
	var b := other.size() - 1
	while a > 0 or b > 0:
		var three: Array[Vector3] = [one[a], other[b]]
		if b == 0 or (a > 0 and one[a - 1].y <= other[b - 1].y + 0.001):
			a -= 1
			three.append(one[a])
		else:
			b -= 1
			three.append(other[b])
		var low := minf(three[0].y, minf(three[1].y, three[2].y))
		var high := maxf(three[0].y, maxf(three[1].y, three[2].y))
		if not hidden.any(func(span: Vector2) -> bool: return low >= span.x - 0.001 and high <= span.y + 0.001):
			_face(three[0], three[1], three[2], facing, _wall_color)


## From where to where each of the others hides a wall between two places.
func _hidden_beside(a: Vector2, b: Vector2, out: Vector2) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(HAIR * 2.0)
	for other in _others:
		if not other.box.intersects(box):
			continue
		if not _shape.is_empty() and not (_is_deep_in(other, a) and _is_deep_in(other, b)):
			continue
		var height := INF
		var twin := false
		for share: float in [0.03, 0.5, 0.97]:
			var p := a.lerp(b, share)
			var its := _height_of(other, p + out * HAIR)
			if other.first:
				var behind := _height_of(other, p - out * HAIR)
				twin = twin or behind > its
				its = maxf(its, behind)
			height = minf(height, its)
		# It goes on down into what it stands in, but of two in the same place only one is seen.
		if not twin:
			height -= INSIDE
		if height > other.foot:
			found.append(Vector2(other.foot, height))
	return found


## --- the ramps ----------------------------------------------------------------------------------

func _lay_ramp(rows: Array) -> void:
	var color := MapPlatform.RAMP.srgb_to_linear()
	var before: Array[Vector3] = []
	for row: Array in rows:
		var now: Array[Vector3] = []
		for p in _across(row[0], row[1], _space):
			now.append(Vector3(p.x, row[2], p.y))
		var a := 0
		var b := 0
		while not before.is_empty() and (a < before.size() - 1 or b < now.size() - 1):
			if b == now.size() - 1 or (a < before.size() - 1 and (a + 1.0) / before.size() <= (b + 1.0) / now.size()):
				_face(before[a], before[a + 1], now[b], Vector3.UP, color)
				a += 1
			else:
				_face(before[a], now[b], now[b + 1], Vector3.UP, color)
				b += 1
		before = now
	# The side away from the platform, and the end at the foot. The rest is inside.
	var line := PackedVector2Array([rows[0][1]])
	var columns: Array[PackedVector3Array] = [_column(rows[0][1], rows[0][2])]
	for row: Array in rows:
		line.append(row[0])
		columns.append(_column(row[0], row[2]))
	var way := 1.0 if (line[1] - line[0]).orthogonal().dot(rows[1][0] - rows[0][0]) < 0.0 else -1.0
	for i in line.size() - 1:
		_lay_strip(columns[i], columns[i + 1], (line[i + 1] - line[i]).orthogonal().normalized() * way)


## What a bridge (map_bridge.gd) has inside the cliff that it holds on to: its sides and underside go on.
func _lay_roots(ledge: PackedVector2Array, other: PackedVector2Array) -> void:
	var across := (ledge[-1] - ledge[0]).normalized()
	var inwards: Vector2 = _rise.root_direction(ledge, other) * _rise.margin
	for i in ledge.size() - 1:
		var spots: Array[Vector2] = [ledge[i], ledge[i + 1], ledge[i + 1] + inwards, ledge[i] + inwards]
		var low_a: float = _rise.under(ledge[i])
		var low_b: float = _rise.under(ledge[i + 1])
		_flat(spots, [low_a, low_b, low_b, low_a], Vector3.DOWN)
		# Extend the deck just below the receiving lip so a ray exactly along
		# the shared edge still finds solid rock despite mesh rounding.
		var inset := 0.0 if _rise.hung else HAIR
		var high_a: float = _rise.at(ledge[i]) - inset
		var high_b: float = _rise.at(ledge[i + 1]) - inset
		_flat(spots, [high_a, high_b, high_b, high_a], Vector3.UP)
	for end: int in [0, -1]:
		var p := ledge[end]
		var out := across * (1.0 if end else -1.0)
		var high: float = _rise.at(p) - (0.0 if _rise.hung else HAIR)
		var deep := p + inwards
		var four: Array[Vector3] = [Vector3(p.x, high, p.y), Vector3(deep.x, high, deep.y), Vector3(deep.x, _rise.under(p), deep.y), Vector3(p.x, _rise.under(p), p.y)]
		_face(four[0], four[1], four[2], Vector3(out.x, 0.0, out.y), _wall_color)
		_face(four[0], four[2], four[3], Vector3(out.x, 0.0, out.y), _wall_color)


func _flat(spots: Array[Vector2], heights: Array, normal: Vector3) -> void:
	var four := range(4).map(func(k: int) -> Vector3: return Vector3(spots[k].x, heights[k], spots[k].y))
	_face(four[0], four[1], four[2], normal, _wall_color)
	_face(four[0], four[2], four[3], normal, _wall_color)


## --- triangles ----------------------------------------------------------------------------------

## Flat, and turned the way of `normal`. UV tells the shader how far it is to its sides.
func _face(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	var cross := (c - a).cross(b - a)
	if cross.length_squared() < 0.0000001:
		return
	if cross.dot(normal) < 0.0:
		corners.append_array([a, c, b])
		cross = -cross
	else:
		corners.append_array([a, b, c])
	cross = cross.normalized()
	normals.append_array([cross, cross, cross])
	colors.append_array([color, color, color])
	uvs.append_array([Vector2(1, 0), Vector2(0, 1), Vector2.ZERO])


## Of a list with something for each corner, all but what the climbs have.
func without_climbs(list: Variant) -> Variant:
	if climb_faces.is_empty():
		return list
	var starts := PackedInt32Array()
	for n: int in climb_faces:
		starts.append_array(climb_faces[n])
	starts.sort()
	var kept: Variant = list.slice(0, 0)
	var from := 0
	for start in starts:
		kept.append_array(list.slice(from, start))
		from = start + 3
	kept.append_array(list.slice(from))
	return kept


## `lifted` are the same corners, a little higher or lower.
func mesh(lifted: PackedVector3Array) -> ArrayMesh:
	var made := ArrayMesh.new()
	if corners.is_empty():
		return made
	if not _shape.is_empty():
		for i in range(0, lifted.size(), 3):
			var normal := (lifted[i + 2] - lifted[i]).cross(lifted[i + 1] - lifted[i]).normalized()
			for k in 3:
				normals[i + k] = normal
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = without_climbs(lifted)
	arrays[Mesh.ARRAY_NORMAL] = without_climbs(normals)
	arrays[Mesh.ARRAY_COLOR] = without_climbs(colors)
	arrays[Mesh.ARRAY_TEX_UV] = without_climbs(uvs)
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
