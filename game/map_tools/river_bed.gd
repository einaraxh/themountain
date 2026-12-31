class_name RiverBed
extends RefCounted
## The bed of a painted river (MapStream) in stage 2 of a map: what it does to the land round it.
##
## - Everything along the line sinks by the same profile, tops and what they stand on alike. So a
##   cliff keeps its height, and a step that is to be 1 m is still 1 m where the river falls down it.
## - Where the river goes over an edge, the edge goes in too, so that there is a notch to fall from.
## - The swell of the map may only fall along the river, never rise, or water would run uphill.
##
## - The banks go in and out by themselves, each side in its own way. Near an edge that the river
##   falls over, and at the end of the map, it is as wide as it is drawn.
##
## The surfaces ask for `lanes`, lines along the river whose points they take in, so that the
## banks are clean lines however the other triangles lie.

## Metres from the brink of a bank to the flat bed.
const BANK := 1.6
## The rest of the land takes up what the river changed of the swell within this many metres.
const VALLEY := 14.0
## Metres an edge goes in, for each metre of depth.
const NOTCH := 1.0
const SQUARE := 8.0
## Metres that a bank goes in or out at most, and about how far it is from one bay to the next.
const ROUGH := 1.1
const BAY := 4.5
## The same for the small corners along it.
const NOOK := 0.5
const NOOK_LONG := 1.3
## Metres along the river from an edge before that begins, and from there until all of it is there.
const EVEN := 1.5
const SOFT := 3.0
## Metres between two places on its line.
const STEP := 1.0

var half := 3.0
var depth := 1.0
var line := PackedVector2Array()
## Points along the river, one line for each side of the bed and the banks, and one in the middle.
var lanes: Array[PackedVector2Array] = []
var box := Rect2()

## How far out the banks are at most.
var reach := 3.0
var flat := 1.4
## How far along the water falls over an edge, found by RiverWater.
var falls := PackedFloat32Array()
var long := 0.0
var _spacing := 1.5
var _bridges := {}
## For each place on its line, how much the swell is changed there.
var _change := PackedFloat32Array()
## How high the swell is along it, after that.
var _swell := PackedFloat32Array()
var _by_square := {}
var _bays := FastNoiseLite.new()
## How far along it runs over an edge, leaves the map or comes into an area.
var edges := PackedFloat32Array()


## The bed of the map's river, or null if there is none or it is only painted.
static func of(map: PlatformMap) -> RiverBed:
	for one in map.get_children():
		if one is MapStream and one.visible and one.depth > 0.0:
			return RiverBed.new(one, map)
	return null


func _init(stream: MapStream, map: PlatformMap) -> void:
	half = stream.width / 2.0
	reach = half + ROUGH
	_bays.seed = map.shape().chance + 90
	_bays.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bays.fractal_octaves = 2
	_bays.frequency = 1.0 / (BAY * 2.0)
	depth = stream.depth
	_spacing = map.spacing
	flat = maxf(half - BANK, half * 0.3)
	long = stream.curve.get_baked_length()
	var many := maxi(roundi(long / STEP), 1)
	for i in many + 1:
		var p := stream.transform * stream.curve.sample_baked(long * i / many)
		line.append(Vector2(p.x, p.z))
	_change.resize(line.size())
	_swell.resize(line.size())
	box = Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	box = box.grow(half + VALLEY)
	for i in line.size() - 1:
		var its := Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(half + VALLEY)
		for x in range(floori(its.position.x / SQUARE), floori(its.end.x / SQUARE) + 1):
			for z in range(floori(its.position.y / SQUARE), floori(its.end.y / SQUARE) + 1):
				_by_square.get_or_add(Vector2i(x, z), PackedInt32Array()).append(i)
	var all := map.platforms().filter(func(one: MapPlatform) -> bool: return one.solid)
	for one in all:
		if one.has_method(&"lay_out") or _is_bridge(one, all):
			_bridges[one] = true
		else:
			_find_edges(Transform2D(0.0, one._at()) * one.polygon)
	for area in map.areas():
		_find_edges(Transform2D(0.0, Vector2(area.position.x, area.position.z)) * area.polygon)
	_lay_lanes()


func _find_edges(around: PackedVector2Array) -> void:
	for i in around.size():
		for k in line.size() - 1:
			var hit: Variant = Geometry2D.segment_intersects_segment(around[i], around[(i + 1) % around.size()], line[k], line[k + 1])
			if hit != null:
				edges.append((k + line[k].distance_to(hit) / line[k].distance_to(line[k + 1])) / (line.size() - 1) * long)


## From 0 at the edges it falls over to 1 where its banks are free to go in and out.
func freedom(along: float) -> float:
	var nearest := INF
	for edge in edges:
		nearest = minf(nearest, absf(edge - along))
	return smoothstep(half * 0.5 + EVEN, half * 0.5 + EVEN + SOFT, nearest)


## How far out the brink of a bank is. `side` is -1 or 1.
func half_at(along: float, side: float) -> float:
	var by := clampf(_bays.get_noise_2d(along, side * 60.0) * 2.4, -1.0, 1.0) * (ROUGH - NOOK)
	by += clampf(_bays.get_noise_2d(along * BAY / NOOK_LONG, side * 60.0 + 900.0) * 2.4, -1.0, 1.0) * NOOK
	return half + by * freedom(along)


## Metres from the brink of the nearest bank, less than 0 in the river.
func to_bank(p: Vector2) -> float:
	var on := _nearest(p)
	return on.x - _half_of(on) if on.x < reach + SQUARE else on.x - half


func _half_of(on: Vector3) -> float:
	return half_at(on.y / (line.size() - 1) * long, on.z)


## Whether a platform goes over the river without touching what the river runs on.
func is_over(one: MapPlatform) -> bool:
	return _bridges.has(one)


func _is_bridge(one: MapPlatform, all: Array[MapPlatform]) -> bool:
	var crosses := false
	for p in line:
		if not Geometry2D.is_point_in_polygon(p - one._at(), one.polygon):
			continue
		crosses = true
		for other in all:
			if other != one and other.solid and other.top < one.top and other.top >= one.foot - 0.05 and Geometry2D.is_point_in_polygon(p - other._at(), other.polygon):
				return false
	return crosses and one.foot > all.reduce(func(low: float, other: MapPlatform) -> float: return minf(low, other.foot), INF)


## Beside each other the points are half a step apart, which makes even triangles.
func _lay_lanes() -> void:
	# Closer than elsewhere, for the small corners.
	var many := maxi(roundi(long / (_spacing * 0.62)), 1)
	for n in 5:
		var off: float = [-half, -flat, 0.0, flat, half][n]
		var lane := PackedVector2Array()
		for i in many + 1:
			var along := minf((i + 0.5 * (n % 2)) * long / many, long)
			if absf(off) > 0.0:
				off = signf(off) * (half_at(along, signf(off)) - (0.0 if n == 0 or n == 4 else half - flat))
			var p := beside(along, off)
			# On the inside of a bend they come closer together.
			if (lane.is_empty() or lane[-1].distance_to(p) > _spacing * 0.36) and to_line(p) > absf(off) - 0.1:
				lane.append(p)
		lanes.append(lane)


## A place on the river: so far along, and so far to its side.
func beside(along: float, off: float) -> Vector2:
	var at := along / long * (line.size() - 1)
	var i := clampi(floori(at), 0, line.size() - 2)
	var way := line[i + 1] - line[i]
	# Turning evenly from piece to piece.
	var before := line[i] - line[maxi(i - 1, 0)]
	var after := line[mini(i + 2, line.size() - 1)] - line[i + 1]
	var share := at - i
	var turned := (way + before).normalized().lerp((way + after).normalized(), clampf(share, 0.0, 1.0)).normalized()
	return line[i].lerp(line[i + 1], share) + turned.orthogonal() * off


## How far it is to the middle of the river (X), and how far along that is as a number of places
## (Y). Z is the side it lies on. X is INF if it is out of its reach.
func _nearest(p: Vector2) -> Vector3:
	var best := INF
	var at := 0.0
	var side := 1.0
	for i: int in _by_square.get(Vector2i((p / SQUARE).floor()), PackedInt32Array()):
		var way := line[i + 1] - line[i]
		var share := clampf((p - line[i]).dot(way) / way.length_squared(), 0.0, 1.0)
		var far := p.distance_squared_to(line[i] + way * share)
		if far < best:
			best = far
			at = i + share
			side = -1.0 if (p - line[i]).dot(way.orthogonal()) < 0.0 else 1.0
	return Vector3(sqrt(best), at, side)


func to_line(p: Vector2) -> float:
	return _nearest(p).x


## Works out how the swell has to change. `swell` is asked for its height at a place.
func settle(swell: Callable) -> void:
	var lowest := INF
	for i in line.size():
		var its: float = swell.call(line[i].x, line[i].y)
		lowest = minf(lowest, its)
		_change[i] = lowest - its
		_swell[i] = lowest


## How much lower the land is at a place because of the river, as a number below 0.
func sinks(x: float, z: float) -> float:
	var on := _nearest(Vector2(x, z))
	if on.x >= half + VALLEY:
		return 0.0
	var i := mini(floori(on.y), line.size() - 2)
	var change := lerpf(_change[i], _change[i + 1], on.y - i) * (1.0 - smoothstep(half, half + VALLEY, on.x))
	return change - depth * clampf((_half_of(on) - on.x) / (half - flat), 0.0, 1.0) if on.x < reach else change


## What the swell of the map is in the middle of the river.
func swell_at(along: float) -> float:
	var at := clampf(along / long, 0.0, 1.0) * (line.size() - 1)
	var i := mini(floori(at), line.size() - 2)
	return lerpf(_swell[i], _swell[i + 1], at - i)


## Whether a place is so close to a bank or in the river that the surfaces have no points of their
## own there.
func takes(p: Vector2) -> bool:
	return to_bank(p) < _spacing * 0.6


## The outline of a platform with a notch wherever the river goes over it. Along `border`, the end
## of the map, it only gets the points.
func notch(outline: PackedVector2Array, border: Rect2) -> PackedVector2Array:
	var found := outline
	var ways := []
	for i in outline.size():
		for k in line.size() - 1:
			if Geometry2D.segment_intersects_segment(outline[i], outline[(i + 1) % outline.size()], line[k], line[k + 1]) != null:
				ways.append(k)
	for k: int in ways:
		found = _notch_at(found, k, border)
	return found


func _notch_at(outline: PackedVector2Array, place: int, border: Rect2) -> PackedVector2Array:
	var walk := OutlineWalk.new(outline)
	var middle := NAN
	var hits := []
	for off: float in [0.0, -half, -flat, flat, half]:
		var best := INF
		var on := NAN
		var before := beside(_at(place - half * 2.0), off)
		for i in range(1, ceili(half * 4.0 / STEP) + 1):
			var after := beside(_at(place - half * 2.0 + i * STEP), off)
			for n in outline.size():
				var hit: Variant = Geometry2D.segment_intersects_segment(before, after, outline[n], outline[(n + 1) % outline.size()])
				if hit != null and (hit as Vector2).distance_to(line[place]) < best:
					best = (hit as Vector2).distance_to(line[place])
					on = walk.corners[n] + outline[n].distance_to(hit)
			before = after
		if is_nan(on):
			# It only runs along the edge here.
			return outline
		if off == 0.0:
			middle = on
		hits.append([wrapf(on - middle, -walk.length / 2.0, walk.length / 2.0), walk.at(on), off])
	hits.sort()
	if absf(hits[0][2]) != half or absf(hits[4][2]) != half or hits[4][0] - hits[0][0] > half * 5.0:
		return outline
	var across: Vector2 = (hits[4][1] - hits[0][1]).normalized()
	var way := across.orthogonal()
	if Geometry2D.is_point_in_polygon((hits[2][1] as Vector2) - way * 0.1, outline):
		way = -way
	var is_end: bool = not border.grow(-0.05).has_point(hits[2][1])
	var found := PackedVector2Array()
	# Round from the last of them to the first, and then the five.
	for i in outline.size():
		var off: float = wrapf(walk.corners[i] - middle, -walk.length / 2.0, walk.length / 2.0)
		if off < hits[0][0] - _spacing * 0.4 or off > hits[4][0] + _spacing * 0.4:
			found.append(outline[i])
	var after_all := 0
	for i in found.size():
		var off := wrapf(walk.nearest(found[i]) - middle, -walk.length / 2.0, walk.length / 2.0)
		var next := wrapf(walk.nearest(found[(i + 1) % found.size()]) - middle, -walk.length / 2.0, walk.length / 2.0)
		if off < 0.0 and next > 0.0:
			after_all = i + 1
	for k in 5:
		var p: Vector2 = hits[k][1]
		found.insert(after_all + k, p + way * (depth * NOTCH if k > 0 and k < 4 and not is_end else 0.0))
	return found


func _at(place: float) -> float:
	return clampf(place / (line.size() - 1), 0.0, 1.0) * long
