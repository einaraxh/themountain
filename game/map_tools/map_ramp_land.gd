@tool
extends MapArea
## A ramp that is land of its own. Draw the line under it (map_rise.gd) from the foot to the head, with
## the height of the ground at the first point and that of the cliff at the last. Straight into a cliff,
## along it, or bent, as you like. Everything else comes by itself.
##
## It is sewn to what is round it, point for point: the ground is cut open along the ramp's own edge,
## and the cliff is cut open for its head. Where the line lies inside a cliff's outline, the cliff stands
## along both sides. Where it comes out, its sides run down to the ground, and out round the wall in a
## soft bend (Cascade). The outline that is seen in the editor is only worked out from the line.
##
## All of its foot has to stand on ground of one height.

## A cliff more than this much higher than its head is only something it runs up to, not cut.
const HIGHEST := 1.0
## Ground less than this above the foot is not a cliff.
const LOWEST := 0.3
## Half of how thin it gets along a wall at the least, in spacings.
const THIN := 0.4
const Rise := preload("res://map_tools/map_rise.gd")

@export_range(2.0, 60.0, 0.5) var foot_width := 14.0
@export_range(2.0, 60.0, 0.5) var head_width := 8.0
## How steep its sides are where no cliff stands along them, in degrees. Up to about 40 can be walked.
@export_range(15.0, 80.0, 1.0) var side_steepness := 38.0
## How far it flows out along the walls beside it, in metres for each metre that it rises.
@export_range(0.0, 3.0, 0.1) var cascade := 1.2

var rise: RefCounted
## What it takes out of the cliffs, and all that it covers, on the map.
var way := PackedVector2Array()
var region := PackedVector2Array()

var _trouble := ""
var _cliffs: Array[MapPlatform] = []


func _take_rise() -> void:
	rise = null
	for one in get_children():
		if one.get_script() == Rise and one.visible:
			rise = one.heights()
	if rise:
		rise.foot_half = foot_width / 2.0
		rise.head_half = head_width / 2.0
		rise.fall = tan(deg_to_rad(side_steepness))


## First of all ramps: cuts the way of each out of the cliffs that it leads up to.
func cut_cliffs(all: Array[MapPlatform], spacing: float) -> void:
	_take_rise()
	_trouble = "" if rise else "it needs a line under it, a Path3D with map_rise.gd"
	if rise == null:
		return
	way = _strip(false)
	var head: Vector2 = rise.flat[-1]
	for one in all:
		if not one.solid or one.foot >= rise.top or one.level(head) > rise.top + HIGHEST or one.level(head) <= rise.low + 0.1:
			continue
		var its := one.outline()
		if Geometry2D.intersect_polygons(its, way).is_empty():
			continue
		var left := MapFill._largest(Geometry2D.clip_polygons(its, way))
		if not left.is_empty():
			one.line = Transform2D(0.0, -one._at()) * MapFill._tidy(OutlineCurve.fine(left, 0.0, spacing, PackedInt32Array()), true)


## Then: finds its own outline, up against the cliffs, and shares its points with them.
func lay_out(all: Array[MapPlatform], spacing: float) -> void:
	region = PackedVector2Array()
	if rise == null:
		return
	var base := _strip(true)
	var out := minf((rise.top - rise.low) * cascade, 14.0)
	var box := MapSkin._box_of(base).grow(out * 2.5 + 2.0)
	var frame := _corners_of(box)
	_cliffs.clear()
	var walls: Array[PackedVector2Array] = []
	for one in all:
		if one.solid and one.foot < rise.low + LOWEST and one.top > rise.low + LOWEST:
			var here := Geometry2D.intersect_polygons(frame, one.outline())
			if not here.is_empty():
				_cliffs.append(one)
				walls.append_array(here)
	var whole: Array[PackedVector2Array] = [base]
	if out > 0.5:
		whole = _flow_out(base, walls, box, out)
	region = MapFill._largest(MapFill._without(whole, walls))
	if region.is_empty():
		_trouble = "a cliff stands all over it"
		return
	# It gets endlessly thin where it runs out along a wall. That end is taken off.
	if spacing > 0.0 and out > 0.5:
		var blunt := Geometry2D.offset_polygon(region, -spacing * THIN)
		var most := MapFill._largest(MapFill._without([base], walls))
		for piece in blunt:
			for part in Geometry2D.offset_polygon(piece, spacing * THIN, Geometry2D.JOIN_MITER):
				most = MapFill._largest(Geometry2D.merge_polygons(most, part))
		var left := MapFill._largest(Geometry2D.intersect_polygons(region, most))
		region = left if not left.is_empty() else region
	# Without points too close to each other, but for the ends of its head.
	region = MapFill._tidy(region, false)
	var worth := PackedInt32Array()
	var ends := _head()
	var across: Vector2 = (rise.flat[1] - rise.flat[0]).normalized().orthogonal() * rise.foot_half
	var kept := ends + PackedVector2Array([rise.flat[0] + across, rise.flat[0] - across])
	region = MapSkin._with_points(region, kept)
	for p in region:
		worth.append(MapFill.FIXED if Array(kept).any(func(end: Vector2) -> bool: return p.distance_to(end) < 0.05) else 1)
	region = OutlineCurve.fine(MapFill._mend(region, worth, spacing), 0.0, spacing, PackedInt32Array())
	for one in _cliffs:
		var its := one.outline()
		region = MapSkin._with_points(region, _on_head(its))
		one.line = Transform2D(0.0, -one._at()) * MapSkin._with_points(its, _on_head(region))
	polygon = Transform2D(0.0, -Vector2(position.x, position.z)) * region


static func _corners_of(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])


func _head() -> PackedVector2Array:
	var out: Vector2 = (rise.flat[-1] - rise.flat[-2]).normalized().orthogonal() * rise.head_half
	return PackedVector2Array([rise.flat[-1] + out, rise.flat[-1] - out])


func _on_head(line: PackedVector2Array) -> PackedVector2Array:
	var ends := _head()
	var found := PackedVector2Array()
	for p in line:
		if _is_on(p, ends[0], ends[1]):
			found.append(p)
	return found


static func _is_on(p: Vector2, a: Vector2, b: Vector2) -> bool:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < 0.02


## A ball rolls round the ramp and the walls. Where it can't get in, between the two, the ramp flows out.
func _flow_out(base: PackedVector2Array, walls: Array[PackedVector2Array], box: Rect2, out: float) -> Array[PackedVector2Array]:
	var free: Array[PackedVector2Array] = [_corners_of(box)]
	for piece: PackedVector2Array in [base] + walls:
		free = _less(free, Geometry2D.offset_polygon(piece, out, Geometry2D.JOIN_ROUND))
	var taken: Array[PackedVector2Array] = [_corners_of(box.grow(-out - 1.0))]
	var islands: Array[PackedVector2Array] = []
	for piece in free:
		if Geometry2D.is_polygon_clockwise(piece):
			piece.reverse()
			islands.append_array(Geometry2D.offset_polygon(piece, -out, Geometry2D.JOIN_ROUND))
		else:
			taken = MapFill._without(taken, Geometry2D.offset_polygon(piece, out, Geometry2D.JOIN_ROUND))
	taken.append_array(islands)
	var near := MapFill._largest(Geometry2D.offset_polygon(base, out * 1.5, Geometry2D.JOIN_ROUND))
	var found: Array[PackedVector2Array] = []
	for piece in taken:
		if Geometry2D.is_polygon_clockwise(piece):
			continue
		for part in Geometry2D.intersect_polygons(piece, near):
			# What rounding has cost it comes back.
			if not Geometry2D.intersect_polygons(part, base).is_empty():
				found.append(MapFill._largest(Geometry2D.merge_polygons(part, base)))
	return found


## Like MapFill._without, but it keeps apart what is a hole.
static func _less(pieces: Array[PackedVector2Array], others: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	for other in others:
		var next: Array[PackedVector2Array] = []
		for piece in pieces:
			if not Geometry2D.is_polygon_clockwise(piece):
				next.append_array(Geometry2D.clip_polygons(piece, other))
				continue
			# A hole that grows.
			var ring := piece.duplicate()
			ring.reverse()
			var both := Geometry2D.merge_polygons(ring, other)
			var hole := MapFill._largest(both)
			hole.reverse()
			next.append(hole)
		pieces = next
	return pieces


## From the foot to the head, as wide as the way, or with its sides too.
func _strip(with_sides: bool) -> PackedVector2Array:
	var many := maxi(roundi(rise.long / 1.5), 2)
	var rows: Array[PackedVector2Array] = []
	for k in many + 1:
		var place: float = rise.long * k / many
		var here: Vector2 = _on_line(place)
		var out: Vector2 = (_on_line(place + 0.5) - _on_line(place - 0.5)).normalized().orthogonal()
		var half: float = rise.half_along(place)
		if with_sides:
			half += (rise.height_along(place) - rise.low) / rise.fall
		rows.append(PackedVector2Array([here + out * half, here - out * half]))
	var found := PackedVector2Array()
	for i in range(1, rows.size()):
		var four := PackedVector2Array([rows[i - 1][0], rows[i - 1][1], rows[i][1], rows[i][0]])
		var hull := Geometry2D.convex_hull(four)
		hull.remove_at(hull.size() - 1)
		# Where it bends, what is on the inside lies over itself.
		found = hull if found.is_empty() else MapFill._largest(Geometry2D.merge_polygons(found, hull))
	# Without the hair-thin cuts that this can leave.
	for by: float in [0.1, -0.1]:
		found = MapFill._largest(Geometry2D.offset_polygon(found, by, Geometry2D.JOIN_MITER))
	return MapFill._tidy(found, false)


func _on_line(place: float) -> Vector2:
	var i := clampi(rise.along.bsearch(place), 1, rise.along.size() - 1)
	return rise.flat[i - 1].lerp(rise.flat[i], (place - rise.along[i - 1]) / maxf(rise.along[i] - rise.along[i - 1], 0.001))


func build(map: PlatformMap, ground: MapGround) -> void:
	made = MapFill.new()
	made.trouble = _trouble
	made.gentle = 1.5
	if map.shape():
		made.max_slope = STEEPEST - 0.1
		made.surface_lift = map.shape().lift
	cut.clear()
	_notes.clear()
	if _trouble.is_empty() and region.size() > 2:
		_fill(map, ground)
	_lay()
	update_configuration_warnings()


func _fill(map: PlatformMap, ground: MapGround) -> void:
	for one in map.platforms():
		if one.solid and one.top <= rise.low + 0.05 and not Geometry2D.intersect_polygons(one.outline(), region).is_empty():
			cut.append(one)
	var ends := _head()
	var outlines: Array[PackedVector2Array] = []
	for one in _cliffs:
		outlines.append(one.outline())
	if Geometry2D.is_polygon_clockwise(region):
		region.reverse()
	region = _with_crossings(region)
	var many := region.size()
	var kinds := PackedInt32Array()
	for i in many:
		var a := region[i]
		var b := region[(i + 1) % many]
		var out := (b - a).orthogonal().normalized() * 0.1
		var side := (a + b) / 2.0
		side = side - out if Geometry2D.is_point_in_polygon(side + out, region) else side + out
		if _is_on(a, ends[0], ends[1]) and _is_on(b, ends[0], ends[1]):
			kinds.append(MapFill.Side.BROW)
		elif MapFill._is_in(side, outlines):
			kinds.append(MapFill.Side.WALL)
		else:
			kinds.append(MapFill.Side.FOOT)
	var given := PackedFloat32Array()
	for i in many:
		var both := [kinds[posmod(i - 1, many)], kinds[i]]
		if both.has(MapFill.Side.BROW):
			given.append(rise.top)
		elif both.has(MapFill.Side.FOOT):
			given.append(rise.low)
		else:
			var on: Vector2 = rise.nearest(region[i])
			given.append(rise.height_along(on.x) if on.y < rise.half_along(on.x) + 0.3 else NAN)
	var lines: Array[PackedVector3Array] = []
	for side: float in [1.0, -1.0]:
		var line := PackedVector3Array()
		var steps := maxi(roundi(rise.long / map.spacing), 2)
		for k in steps + 1:
			var place: float = rise.long * k / steps
			var out: Vector2 = (_on_line(place + 0.5) - _on_line(place - 0.5)).normalized().orthogonal()
			var p: Vector2 = _on_line(place) + out * rise.half_along(place) * side
			line.append(Vector3(p.x, rise.height_along(place), p.y))
		lines.append(line)
	if map.shape():
		made.into_walls = MapFill.INTO_ROCK
		made.river = map.river
	made.fill(region, kinds, given, lines, map.spacing, ground)
	highest_seam = rise.top
	if not made.trouble.is_empty():
		return
	# Where its foot hangs out over lower ground, a wall closes it.
	for i in many:
		if kinds[i] != MapFill.Side.FOOT:
			continue
		var a := region[i]
		var b := region[(i + 1) % many]
		var below := -INF
		for one in cut:
			below = maxf(below, one.height_at((a.x + b.x) / 2.0, (a.y + b.y) / 2.0))
		if below > -INF and below < rise.low - 0.02:
			_notes.append("Its foot hangs out over lower ground at X %d, Z %d." % [roundi(a.x), roundi(a.y)])
			_close(Vector3(a.x, rise.low, a.y), Vector3(b.x, rise.low, b.y), below, Vector3(b.y - a.y, 0.0, a.x - b.x))


## The way up has a colour of its own.
func _color_of(three: PackedVector3Array) -> Color:
	var normal := (three[2] - three[0]).cross(three[1] - three[0]).normalized()
	if absf(normal.y) < 0.3:
		return MapPlatform.WALLS[kind]
	var middle := (three[0] + three[1] + three[2]) / 3.0
	var on: Vector2 = rise.nearest(Vector2(middle.x, middle.z))
	return MapPlatform.RAMP if on.y < rise.half_along(on.x) + 0.05 else MapPlatform.TOPS[kind]


func state() -> Array:
	var its: RefCounted = null
	for one in get_children():
		if one.get_script() == Rise and one.visible:
			its = one.heights()
	return [its.state() if its else [], position, kind, visible, foot_width, head_width, side_steepness, cascade]


func _get_configuration_warnings() -> PackedStringArray:
	return super()
