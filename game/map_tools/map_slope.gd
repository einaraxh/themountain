class_name MapSlope
extends MapFill
## One slope, made from one marked platform. Its outline comes out of the outlines of the
## platforms around it, so it meets their walls exactly. It is filled with even triangles that
## have the outline, and the half ledges, as edges of their own.
##
## The height is that of a sheet stretched between the foot and the brow: even, with no hollows
## or bumps, however the lines bend. Walls hold it nowhere, so it runs along them freely.

## How much of the way up is spent on easing in, and as much on easing out.
const SOFT := 0.3
## The foot lies this much above the ground, so that the two never flicker.
const LIFT := 0.04
const HALF := 2.0
## Free ground round a ramp.
const TO_RAMP := 3.0
## The brink of the layer below stays as it is.
const TO_BRINK := 1.0
## An edge of the layer above is a brow if it is turned at most 60 degrees from the way down.
const FACES := 0.5

var platform: MapPlatform
## The same with a hair's breadth more, to find the lines along it.
var around := PackedVector2Array()
## Where it runs along walls: X, height of the ground, Z, and top of the wall.
var wall_lines: Array[PackedVector4Array] = []
var half_ledges: Array[MapLedge] = []

var _low := 0.0
var _down := Vector2.ZERO
## Each half ledge as points, and how much of a ledge it is there.
var _ledge_points: Array[PackedInt32Array] = []
var _ledge_shares: Array[PackedFloat32Array] = []


func _init(map: PlatformMap, ground: MapGround, of: MapPlatform, foot_width: float, taken: Array[PackedVector2Array]) -> void:
	river = map.river
	platform = of
	_ground = ground
	if map.shape():
		into_walls = INTO_ROCK
	_low = of.top - HALF
	_fine = map.spacing > 0.0
	if _fine:
		_space = map.spacing
	_find_region(map, foot_width, taken)
	if trouble.is_empty():
		_put_points()
	if trouble.is_empty():
		_join()
	if trouble.is_empty():
		_raise()


## --- the outline --------------------------------------------------------------------------------

func _find_region(map: PlatformMap, foot_width: float, taken: Array[PackedVector2Array]) -> void:
	var higher: Array[PackedVector2Array] = []
	var brow := PackedVector2Array()
	var below: MapPlatform
	var seen: Array[PackedVector2Array] = [platform.outline()]
	for one in map.platforms():
		if not one.solid or one == platform:
			continue
		if one.top > platform.top:
			seen = _without(seen, [one.outline()])
			if is_equal_approx(one.top, platform.top + HALF) and one.bounds().intersects(platform.bounds()):
				brow.append_array(one.outline())
		if one.top > _low + 0.05:
			higher.append(one.outline())
		elif is_equal_approx(one.top, _low) and not Geometry2D.intersect_polygons(one.outline(), platform.outline()).is_empty():
			below = one
		for ramp in one.ramps():
			for piece in Geometry2D.offset_polygon(Transform2D(0.0, Vector2(one.position.x, one.position.z)) * ramp.footprint(), TO_RAMP):
				higher.append(piece)
	if below == null:
		trouble = "no layer %d m below it" % roundi(HALF)
		return
	var visible := _largest(seen)
	if visible.is_empty():
		trouble = "it is covered by others"
		return
	var pieces: Array[PackedVector2Array] = []
	for piece in Geometry2D.offset_polygon(visible, foot_width, Geometry2D.JOIN_ROUND):
		for floor_piece in Geometry2D.offset_polygon(below.outline(), -TO_BRINK):
			pieces.append_array(Geometry2D.intersect_polygons(piece, floor_piece))
	for other in taken:
		for wider in Geometry2D.offset_polygon(other, 2.0):
			higher.append(wider)
	pieces = _without(pieces, higher)
	# Only what hangs together with the platform itself.
	var best := 0.0
	for piece in pieces:
		if Geometry2D.is_polygon_clockwise(piece):
			trouble = "something stands in the middle of it"
			return
		var shared := 0.0
		for both in Geometry2D.intersect_polygons(piece, visible):
			shared += _area(both)
		if shared > best:
			best = shared
			region = piece
	if region.is_empty():
		trouble = "no room for it"
		return
	region = _tidy(region, _fine)
	if _fine:
		# Clipping discards collinear points. A single long edge may contain
		# both the brow and side walls, which need different height constraints.
		region = MapSkin._with_points(region, brow)
		_even_out()
	around = _largest(Geometry2D.offset_polygon(region, 0.04, Geometry2D.JOIN_MITER))


## Takes away short edges, and divides the foot evenly. Points on walls and on the brow belong to
## others, but where the foot ends at a wall is free to move a little.
func _even_out() -> void:
	_find_way_down()
	var many := region.size()
	var kinds := PackedInt32Array()
	for i in many:
		kinds.append(_kind_of(region[i], region[(i + 1) % many]))
	var worth := PackedInt32Array()
	for i in many:
		var both := [kinds[posmod(i - 1, many)], kinds[i]]
		worth.append(FIXED if both.has(Side.BROW) else 0 if both == [Side.FOOT, Side.FOOT] else 1 if both.has(Side.FOOT) else 2)
	region = _mend(region, worth, _space)
	many = region.size()
	kinds.clear()
	for i in many:
		kinds.append(_kind_of(region[i], region[(i + 1) % many]))
	var first := 0
	while first < many and not (kinds[first] == Side.FOOT and kinds[posmod(first - 1, many)] != Side.FOOT):
		first += 1
	if first == many:
		return
	var found := PackedVector2Array()
	var foot := PackedVector2Array()
	for k in many:
		var i := (first + k) % many
		if kinds[i] != Side.FOOT:
			found.append(region[i])
			continue
		foot.append(region[i])
		if kinds[(i + 1) % many] != Side.FOOT:
			foot.append(region[(i + 1) % many])
			OutlineCurve._divide(foot, _space, found)
			foot = PackedVector2Array()
	region = found


## What is on the other side of a stretch of the outline.
func _kind_of(a: Vector2, b: Vector2) -> int:
	var middle := (a + b) / 2.0
	var out := (b - a).normalized().orthogonal() * 0.05
	if Geometry2D.is_point_in_polygon(middle + out, region):
		out = -out
	var beyond := _ground.height(middle + out)
	if beyond < _low + 0.1:
		return Side.FOOT
	if not is_equal_approx(beyond, platform.top + HALF) or not Geometry2D.is_point_in_polygon(middle - out, platform.outline()):
		return Side.WALL
	# The layer above is the brow where it faces the foot, and a wall where it only runs along.
	return Side.BROW if -out.normalized().dot(_down) > FACES else Side.WALL


## The way down: straight across the line of the foot, from end to end.
func _find_way_down() -> void:
	_down = Vector2.ZERO
	for i in region.size():
		var a := region[i]
		var b := region[(i + 1) % region.size()]
		if _kind_of(a, b) == Side.FOOT:
			var out := (b - a).orthogonal()
			if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out.normalized() * 0.05, region):
				out = -out
			_down += out
	_down = _down.normalized()


## --- the points ---------------------------------------------------------------------------------

func _put_points() -> void:
	_find_way_down()
	var has := [false, false, false]
	for i in region.size():
		var a := region[i]
		var b := region[(i + 1) % region.size()]
		var kind := _kind_of(a, b)
		has[kind] = true
		# A fine outline is divided already.
		var many := maxi(roundi(a.distance_to(b) / _space) if _fine else ceili(a.distance_to(b) / _space), 1)
		for k in many:
			_sides.append(Vector2i(points.size(), points.size() + 1))
			_side_kinds.append(kind)
			points.append(a.lerp(b, float(k) / many))
	_sides[-1].y = 0
	if not has[Side.FOOT] or not has[Side.BROW]:
		trouble = "nothing above it to lead up to" if has[Side.FOOT] else "no level ground at its foot"
		return
	var inner := _inner()
	# The half ledges, as far as they lie free.
	var lines: Array[PackedVector2Array] = []
	for left in platform.half_ledges():
		var ids := PackedInt32Array()
		var shares := PackedFloat32Array()
		var line := PackedVector2Array()
		for p in left.line(platform.line, _space):
			var at := Vector2(p.x + platform.position.x, p.z + platform.position.z)
			if not line.is_empty() and line[-1].distance_to(at) < _space / 3.0:
				continue
			if _is_in(at, inner):
				ids.append(points.size())
				shares.append(p.y)
				line.append(at)
				points.append(at)
			elif not ids.is_empty():
				break
		if ids.size() < 3:
			continue
		# Cut short by a wall, it melts away before it gets there.
		for i in ids.size():
			var to_end := minf(line[0].distance_to(line[i]), line[-1].distance_to(line[i]))
			shares[i] = minf(shares[i], smoothstep(0.0, 1.0, minf(to_end / left.fade, 1.0)))
		for i in range(1, ids.size()):
			_sides.append(Vector2i(ids[i - 1], ids[i]))
			_side_kinds.append(-1)
		_ledge_points.append(ids)
		_ledge_shares.append(shares)
		lines.append(line)
	_scatter(lines)


func _split(side: Vector2i, new: int) -> void:
	for n in _ledge_points.size():
		var at := _ledge_points[n].find(side.y)
		if at > 0 and _ledge_points[n][at - 1] == side.x:
			_ledge_points[n].insert(at, new)
			_ledge_shares[n].insert(at, (_ledge_shares[n][at - 1] + _ledge_shares[n][at]) / 2.0)


## --- the heights --------------------------------------------------------------------------------

func _raise() -> void:
	var many := points.size()
	# 0 at the foot, 1 at the brow. Where the two meet, half way is no use: the brow wins.
	var held := PackedByteArray()
	held.resize(many)
	var way := PackedFloat32Array()
	way.resize(many)
	for kind: int in [Side.FOOT, Side.BROW]:
		for i in _sides.size():
			if _side_kinds[i] == kind:
				for p: int in [_sides[i].x, _sides[i].y]:
					held[p] = 1
					way[p] = float(kind)
	var beside := _neighbours(many)
	_guess(way, held, beside)
	_stretch(way, held, beside)
	heights.resize(many)
	for i in many:
		heights[i] = _low + 2.0 * HALF * _ease(way[i])
	_leave_ledges(held, way)
	if _ledge_points.is_empty():
		# Keep both ends fixed while easing the shoulders near side walls.
		for i in many:
			if held[i]:
				given[i] = heights[i]
		_limit_grade(tan(deg_to_rad(MapSlopes.COMFORTABLE - 0.1)))
	_make_faces()


## From how many steps it is to the foot and to the brow.
func _guess(way: PackedFloat32Array, held: PackedByteArray, beside: Array[PackedInt32Array]) -> void:
	var steps: Array[PackedInt32Array] = []
	for end in 2:
		var far := PackedInt32Array()
		far.resize(way.size())
		far.fill(-1)
		var line := PackedInt32Array()
		for i in way.size():
			if held[i] and is_equal_approx(way[i], end):
				far[i] = 0
				line.append(i)
		var next := 0
		while next < line.size():
			for j in beside[line[next]]:
				if far[j] < 0:
					far[j] = far[line[next]] + 1
					line.append(j)
			next += 1
		steps.append(far)
	for i in way.size():
		if not held[i]:
			way[i] = float(steps[0][i]) / maxf(steps[0][i] + steps[1][i], 1.0)


static func _ease(t: float) -> float:
	if t > 0.5:
		return 1.0 - _ease(1.0 - t)
	return t * t / (2.0 * SOFT * (1.0 - SOFT)) if t < SOFT else (t - SOFT / 2.0) / (1.0 - SOFT)


## Cuts the ground open along each half ledge, lowers the one side and lifts the other, less and
## less all the way to the foot and the brow. Where it is a whole ledge it is level, and exactly
## the height of a grab.
func _leave_ledges(held: PackedByteArray, way: PackedFloat32Array) -> void:
	var grab: float = MapHeights.RANGES[MapHeights.GRAB].build
	var shift := PackedFloat32Array()
	shift.resize(points.size())
	var upper := {}
	for n in _ledge_points.size():
		for k in _ledge_points[n].size():
			var share := _ledge_shares[n][k]
			var i := _ledge_points[n][k]
			if share <= 0.0:
				continue
			var middle := lerpf(heights[i], platform.top, share)
			upper[i] = points.size()
			points.append(points[i])
			heights.append(heights[i])
			shift[i] = middle - grab / 2.0 * share - heights[i]
			shift.append(middle + grab / 2.0 * share - heights[i])
			held[i] = 1
			held.append(1)
	if upper.is_empty():
		return
	var outline := platform.outline()
	for i in range(0, triangles.size(), 3):
		var middle := (points[triangles[i]] + points[triangles[i + 1]] + points[triangles[i + 2]]) / 3.0
		if Geometry2D.is_point_in_polygon(middle, outline):
			for k in 3:
				triangles[i + k] = upper.get(triangles[i + k], triangles[i + k])
	for i in way.size():
		if held[i]:
			continue
		var nearest := -1
		var best := INF
		for ids in _ledge_points:
			for k in ids:
				var far := points[i].distance_squared_to(points[k])
				if far < best:
					best = far
					nearest = k
		if Geometry2D.is_point_in_polygon(points[i], outline):
			shift[i] = shift[upper.get(nearest, nearest)] * minf((1.0 - way[i]) / (1.0 - way[nearest]), 1.0)
		else:
			shift[i] = shift[nearest] * minf(way[i] / way[nearest], 1.0)
	_stretch(shift, held, _neighbours(points.size()), 6)
	for i in heights.size():
		heights[i] = clampf(heights[i] + shift[i], _low, _low + 2.0 * HALF)
	for n in _ledge_points.size():
		_close_ledge(_ledge_points[n], upper)


## The wall of a half ledge, and the lines above and below it.
func _close_ledge(ids: PackedInt32Array, upper: Dictionary) -> void:
	var last: MapLedge
	for k in range(1, ids.size()):
		var low_a := _spot(ids[k - 1])
		var low_b := _spot(ids[k])
		var high_a := _spot(upper.get(ids[k - 1], ids[k - 1]))
		var high_b := _spot(upper.get(ids[k], ids[k]))
		var some: Array[Vector3] = [low_a, high_a, high_b, low_a, high_b, low_b]
		# Where the ledge begins or ends one of the two triangles is nothing.
		var facing := (some[2] - some[0]).cross(some[1] - some[0]) + (some[5] - some[3]).cross(some[4] - some[3])
		var middle := points[ids[k - 1]].lerp(points[ids[k]], 0.5) + Vector2(facing.x, facing.z).normalized() * 0.05
		if Geometry2D.is_point_in_polygon(middle, platform.outline()):
			some.reverse()
		walls.append_array(some)
		var drop := (high_a.y - low_a.y + high_b.y - low_b.y) / 2.0
		var kind := MapHeights.category(drop)
		if kind == MapHeights.WALK:
			last = null
			continue
		if last == null or last.category != kind:
			last = MapLedge.new(platform, high_a, kind)
			half_ledges.append(last)
		last.points.append(high_b)
		last.drop = maxf(last.drop, drop)
		last.least = minf(last.least, drop)


func _spot(i: int) -> Vector3:
	return Vector3(points[i].x, heights[i] if _fine else maxf(heights[i], _low + LIFT), points[i].y)


func _make_faces() -> void:
	super()
	seam_height = _low
	# Along the walls, in one line as far as the same wall goes.
	var next := {}
	for i in _sides.size():
		if _side_kinds[i] == Side.WALL:
			next[_sides[i].x] = _sides[i].y
	var starts := next.keys().filter(func(p: int) -> bool: return not next.values().has(p))
	for start: int in starts:
		var line := PackedVector4Array()
		var at := start
		while next.has(at):
			var to: int = next[at]
			var a := points[at]
			var b := points[to]
			var out := (b - a).normalized().orthogonal() * 0.05
			if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out, region):
				out = -out
			var top := _ground.height((a + b) / 2.0 + out)
			if not line.is_empty() and not is_equal_approx(line[-1].w, top):
				wall_lines.append(line)
				line = PackedVector4Array()
			if line.is_empty():
				line.append(Vector4(a.x, _spot(at).y, a.y, top))
			line.append(Vector4(b.x, _spot(to).y, b.y, top))
			at = to
		wall_lines.append(line)
