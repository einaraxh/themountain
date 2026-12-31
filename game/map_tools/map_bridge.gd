@tool
extends MapPlatform
## A natural bridge of rock between two ledges. Put two markers under it, From and To, each at the
## ledge that it is to hold on to. It finds the edges there and sews itself to both, point for point,
## as wide as From Width and To Width say. In between it is as narrow as Width, bends softly out from
## both walls, and has an arch under it. Its outline, Top and Foot come by themselves.
##
## With a Height it doesn't hang between the edges but between the walls below them, as an arch over a
## gate. Then nobody comes up on it from the ledges.
##
## Its rock goes on into both cliffs under its top (Margin), so no crack shows where they meet, also
## when the walls are made rough later on.
##
## The two ledges may be at different heights. Move a ledge or a marker, and the bridge follows.

## A ledge has to be this close to its marker. Of several, the highest is meant.
const CLOSE := 8.0
## How late it gets wider towards the walls. The higher, the rounder it leaves them.
const FLARE := 3.5

@export_range(2.0, 40.0, 0.5) var from_width := 20.0
@export_range(2.0, 40.0, 0.5) var to_width := 20.0
## Where it is narrowest.
@export_range(2.0, 40.0, 0.5) var width := 8.0
## Metres that the middle of its top is higher than a straight line between the ledges.
@export_range(0.0, 10.0, 0.25) var arch := 1.0
## Metres of rock in the middle, and how much more there is where it holds on to the walls.
@export_range(1.0, 20.0, 0.5) var thickness := 3.0
@export_range(0.0, 40.0, 0.5) var brace := 7.0
## Metres above the ground where its top meets the walls. 0 is up at the edges, sewn to them.
@export_range(0.0, 200.0, 0.5) var height := 0.0
## Metres that it goes on inside the cliffs.
@export_range(0.0, 10.0, 0.5) var margin := 3.0

var _trouble := "It is not worked out yet."
var _span: Span
var _from_bank: MapPlatform
var _to_bank: MapPlatform


## Its heights, in the way that MapPlatform and MapSkin ask for them (map_rise_heights.gd).
class Span extends RefCounted:
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	var from_heights := PackedFloat32Array()
	var to_heights := PackedFloat32Array()
	var arch := 0.0
	var thickness := 0.0
	var brace := 0.0
	var low := 0.0
	var top := 0.0
	var fall := 0.0
	var rails := PackedVector2Array()
	## How far it goes on into the walls, and whether its top does too.
	var margin := 0.0
	var hung := false

	## 0 all along the first ledge, 1 all along the other.
	func share(p: Vector2) -> float:
		var a := MapFill._to_line(p, from)
		var b := MapFill._to_line(p, to)
		return a / maxf(a + b, 0.0001)

	func at(p: Vector2) -> float:
		var t := share(p)
		return lerpf(_along_edge(p, from, from_heights), _along_edge(p, to, to_heights), smoothstep(0.0, 1.0, t)) + arch * pow(sin(PI * t), 2.0)

	static func _along_edge(p: Vector2, edge: PackedVector2Array, heights: PackedFloat32Array) -> float:
		var best := INF
		var height := heights[0]
		for i in range(1, edge.size()):
			var near := Geometry2D.get_closest_point_to_segment(p, edge[i - 1], edge[i])
			var off := p.distance_squared_to(near)
			if off < best:
				best = off
				var share := edge[i - 1].distance_to(near) / maxf(edge[i - 1].distance_to(edge[i]), 0.0001)
				height = lerpf(heights[i - 1], heights[i], share)
		return height

	func under(p: Vector2) -> float:
		return at(p) - thickness - brace * pow(absf(2.0 * share(p) - 1.0), 2.5)

	## Move inside the receiving wall, away from the opposite ledge.
	func root_direction(edge: PackedVector2Array, opposite: PackedVector2Array) -> Vector2:
		var inward := (edge[-1] - edge[0]).normalized().orthogonal()
		return -inward if inward.dot((opposite[0] + opposite[-1]) * 0.5 - edge[0]) > 0 else inward


	func state() -> Array:
		return [from, to, from_heights, to_heights, arch, thickness, brace, margin, hung]


func _find_rise() -> RefCounted:
	return _span


## The deck and the receiving bank have no drop along this shared edge.
func joins_ledge(one: MapPlatform, p: Vector2) -> bool:
	if not _span or _span.hung or not bounds().grow(0.02).has_point(p):
		return false
	return ((one == self or one == _from_bank) and MapFill._to_line(p, _span.from) <= 0.01
		or (one == self or one == _to_bank) and MapFill._to_line(p, _span.to) <= 0.01)


## Near a landing, sample the side of the span without stepping onto the bank.
func ledge_probe_distance(p: Vector2, normal_distance: float) -> float:
	if not _span or _span.hung:
		return normal_distance
	var off := minf(MapFill._to_line(p, _span.from), MapFill._to_line(p, _span.to))
	return minf(normal_distance, off * 0.5)


## Sample the inside end of the support where it should be buried in the baked rock.
func exposed_roots() -> PackedVector2Array:
	var patch := PackedVector2Array()
	if not _span:
		return patch
	_check_root(_from_bank, _span.from, _span.to, patch)
	_check_root(_to_bank, _span.to, _span.from, patch)
	return patch


func _check_root(bank: MapPlatform, edge: PackedVector2Array, opposite: PackedVector2Array, patch: PackedVector2Array) -> void:
	var line := bank.outline()
	var inward := _span.root_direction(edge, opposite)
	var offsets := inward * _span.margin
	for i in range(1, edge.size()):
		var p := edge[i - 1].lerp(edge[i], 0.5)
		var end := p + offsets
		var bottom := _span.under(p)
		var top := _span.at(p)
		if _span.margin <= 0.0 or not Geometry2D.is_point_in_polygon(end, line) or bank.is_open(end) or bottom < bank.foot:
			patch.append(p)
			continue
		# Wall recesses vary with height. Test the underside and two points above it.
		for y: float in [bottom, lerpf(bottom, top, 0.33), lerpf(bottom, top, 0.67)]:
			if y >= bank.level(end) or (not bank.rocks.is_empty() and not bank.rocks.any(func(wall: RockWall) -> bool: return wall.covers(end, y, 0.1))):
				patch.append(p)
				break


func lay_out(all: Array[MapPlatform], spacing: float) -> void:
	_span = null
	_trouble = ""
	var from := _ledge(^"From", from_width, all)
	var to := _ledge(^"To", to_width, all)
	if _trouble.is_empty() and from[1] == to[1] and Geometry2D.is_point_in_polygon((_middle(from[0]) + _middle(to[0])) / 2.0, from[1].outline()):
		_trouble = "Both markers are at the same ledge."
	if not _trouble.is_empty():
		rise = null
		update_configuration_warnings()
		return
	var a: PackedVector2Array = from[0]
	var b: PackedVector2Array = to[0]
	# So that its sides don't cross.
	if a[0].distance_to(b[0]) + a[-1].distance_to(b[-1]) > a[0].distance_to(b[-1]) + a[-1].distance_to(b[0]):
		b.reverse()
	var start := _middle(a)
	var end := _middle(b)
	var far := start.distance_to(end)
	var out: Vector2 = from[2] * far * 0.33
	var back: Vector2 = to[2] * far * 0.33
	var sides: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var many := maxi(roundi(far / spacing) if spacing > 0.0 else 12, 4)
	for side in 2:
		var first := a[0] if side == 0 else a[-1]
		var last := b[0] if side == 0 else b[-1]
		for k in range(1, many):
			var t := float(k) / many
			var here := start.bezier_interpolate(start + out, end + back, end, t)
			var along := start.bezier_derivative(start + out, end + back, end, t).normalized().orthogonal()
			if along.dot(first - start) < 0.0:
				along = -along
			var wide := lerpf(first.distance_to(start), last.distance_to(end), t)
			var p := here + along * lerpf(width / 2.0, wide, pow(absf(2.0 * t - 1.0), FLARE))
			# Exactly to the ends.
			var from_off := first - (start + out.normalized().orthogonal() * signf(out.orthogonal().dot(first - start)) * first.distance_to(start))
			var to_off := last - (end + back.normalized().orthogonal() * signf(back.orthogonal().dot(last - end)) * last.distance_to(end))
			sides[side].append(p + from_off * pow(1.0 - t, 3.0) + to_off * pow(t, 3.0))
	var ring := a.duplicate()
	ring.append_array(sides[1])
	var far_edge := b.duplicate()
	far_edge.reverse()
	ring.append_array(far_edge)
	sides[0].reverse()
	ring.append_array(sides[0])
	if Geometry2D.triangulate_polygon(ring).is_empty():
		rise = null
		_trouble = "Its sides cross each other. Move the markers, or make From Width and To Width smaller."
		update_configuration_warnings()
		return
	_span = Span.new()
	_span.from = a
	_span.to = b
	_from_bank = from[1]
	_to_bank = to[1]
	for p in a:
		_span.from_heights.append(height if height > 0.0 else _from_bank.level(p))
	for p in b:
		_span.to_heights.append(height if height > 0.0 else _to_bank.level(p))
	_span.margin = margin
	_span.hung = height > 0.0
	_span.arch = arch
	_span.thickness = thickness
	_span.brace = brace
	_span.low = INF
	for y in _span.from_heights + _span.to_heights:
		_span.low = minf(_span.low, y)
	_span.top = -INF
	var lowest := INF
	for k in 41:
		var p := start.lerp(end, k / 40.0)
		_span.top = maxf(_span.top, _span.at(p))
		lowest = minf(lowest, _span.under(p))
	for p in ring:
		_span.top = maxf(_span.top, _span.at(p))
		lowest = minf(lowest, _span.under(p))
	rise = _span
	top = _span.top
	foot = lowest
	line = Transform2D(0.0, -_at()) * ring
	polygon = line
	update_configuration_warnings()


static func _middle(line: PackedVector2Array) -> Vector2:
	return (line[0] + line[-1]) / 2.0


## The stretch of edge nearest to a marker, from corner to corner of it, its platform, and the way out.
func _ledge(path: NodePath, wide: float, all: Array[MapPlatform]) -> Array:
	var marker := get_node_or_null(path) as Node3D
	if marker == null:
		_trouble = "It needs two markers under it, From and To, each at a ledge."
		return []
	# How high the marker is says nothing, since it goes along when the bridge does.
	var place := transform * marker.position
	var p := Vector2(place.x, place.z)
	var best := -INF
	var whose: MapPlatform = null
	var walk: OutlineWalk
	for one in all:
		if one == self or not one.solid or one.has_method(&"lay_out"):
			continue
		var its := OutlineWalk.new(one.outline())
		var on := its.at(its.nearest(p))
		var high := one.level(on)
		# Not an edge that is buried in something else.
		if on.distance_to(p) < CLOSE and high > best and not all.any(func(other: MapPlatform) -> bool: return other != one and other.solid and not other.has_method(&"lay_out") and other.level(on) > high + 0.1 and Geometry2D.is_point_in_polygon(on, other.outline())):
			best = high
			whose = one
			walk = its
	if whose == null:
		_trouble = "There is no ledge near its marker %s." % path
		return []
	var middle := walk.nearest(p)
	var from := walk.nearest_corner(middle - wide / 2.0)
	var to := walk.nearest_corner(middle + wide / 2.0)
	var found := PackedVector2Array()
	for s in walk.places(from, from + fposmod(to - from, walk.length), INF):
		found.append(walk.at(s))
	return [found, whose, walk.outwards(middle, 0.1)]


func state() -> Array:
	return [from_width, to_width, width, arch, thickness, brace, height, margin, get_children().map(func(one: Node) -> Variant: return one.transform if one is Marker3D else null)]


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if _trouble.is_empty() else PackedStringArray([_trouble])
