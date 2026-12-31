class_name OutlineJag
extends RefCounted
## Breaks up the smooth outlines of platforms in stage 2, so that their edges look like cliffs: every
## point is moved in or out, and some have another between them. What is drawn stays as simple as it
## was. The higher the edge, the rougher.
##
## Some edges have to stay as they are drawn, with a soft way over to the rest: where there is a
## ramp, a climb, a river or a slope, where an area has its seams, and at the end of the map.
##
## Where two platforms share an edge they get the same one, since a place is only moved once.

## Metres in or out at most for edges he walks up, for those he jumps and grabs, and for walls of one
## layer and of two or more.
const STEP := 0.2
const LOW := 0.42
const LAYER := 0.7
const CLIFF := 1.0
## Metres from one notch to the next, and the length of the wider bends under them.
const NOTCH := 2.7
const BEND := 9.0
## How much of it is along the edge, and how often there is another point in between.
const ALONG := 0.35
const MORE := 0.05
## Metres from what has to stay as it is, and from there on to where all of it is there.
const CLEAR := 1.2
const SOFT := 3.0

var _by := 1.0
var _noise := FastNoiseLite.new()
## Lines with how far out from them nothing is moved.
var _keep: Array[Array] = []
var _keep_in: Array[PackedVector2Array] = []
var _border: Rect2
## Outlines that are done, with their heights. The lowest come first.
var _under: Array[Array] = []
var _moved := {}


## Null in maps that don't have it.
static func of(map: PlatformMap, border: Rect2) -> OutlineJag:
	return OutlineJag.new(map, border) if map.shape() and map.shape().jagged > 0.0 else null


func _init(map: PlatformMap, border: Rect2) -> void:
	_by = map.shape().jagged
	_border = border
	_noise.seed = map.shape().chance + 60
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_noise.frequency = 1.0
	if map.river:
		_keep.append([map.river.line, map.river.reach + CLEAR])
	# Keep the landing edges of spans and the shoulders of independent ramps
	# smooth before their builders sample or cut the supporting outlines.
	for platform in map.platforms():
		if platform.has_method(&"lay_out"):
			for marker in platform.get_children():
				if marker is Marker3D:
					var at: Vector3 = platform.transform * marker.position
					var width: float = platform.from_width if marker.name == &"From" else platform.to_width
					_keep.append([PackedVector2Array([Vector2(at.x, at.z)]), width * 0.5 + CLEAR + map.spacing])
	for area in map.areas():
		if area.has_method(&"cut_cliffs"):
			for path in area.get_children():
				if path.has_method(&"points"):
					var route := PackedVector2Array()
					for point: Vector3 in path.points():
						route.append(Vector2(point.x, point.z))
					if route.size() > 1:
						_keep.append([route, maxf(area.foot_width, area.head_width) * 0.5 + CLEAR])
			continue
		_keep_in.append(OutlineCurve.fine(Transform2D(0.0, Vector2(area.position.x, area.position.z)) * area.polygon, area.roundness, map.spacing, PackedInt32Array()))
	for one in map.platforms():
		if one.solid and one.to_be_smoothed:
			_keep_in.append(Transform2D(0.0, one._at()) * one.polygon)
			# The shoulders extend beyond the drawn half layer. Keep its full
			# contact with the upper wall straight while the slope is fitted.
			if map.slopes():
				var edge: PackedVector2Array = _keep_in[-1]
				_keep.append([edge + PackedVector2Array([edge[0]]), map.slopes().foot_width + CLEAR])
	for around in _keep_in:
		_keep.append([around + PackedVector2Array([around[0]]), CLEAR + 1.0])


## `line` is a finished outline on the map. The platform gets to know how far each of its points is moved.
func roughen(one: MapPlatform, line: PackedVector2Array) -> PackedVector2Array:
	var walk := OutlineWalk.new(line)
	var own := _keep_of(one, walk)
	var found := PackedVector2Array()
	one.shifts = {}
	for i in line.size():
		var next := line[(i + 1) % line.size()]
		found.append(_move(one, line[i], walk, walk.corners[i], own))
		var middle := (line[i] + next) / 2.0
		if line[i].distance_to(next) > 1.0 and _noise.get_noise_2d(middle.x * 1.7, middle.y * 1.7) > MORE and _share(middle, own) > 0.0:
			found.append(_move(one, middle, walk, walk.corners[i] + line[i].distance_to(middle), own))
	_under.append([line, one.top, one.foot])
	return found


## Its climbs and ramps.
func _keep_of(one: MapPlatform, walk: OutlineWalk) -> Array[Array]:
	var own: Array[Array] = []
	for climb in one.climbs():
		own.append([PackedVector2Array([walk.at(walk.nearest(climb.place() + one._at()))]), climb.width / 2.0 + MapClimb.RECESS + CLEAR])
	for ramp in one.ramps():
		var lower := ramp.mark(^"Lower") + one._at()
		var upper := ramp.mark(^"Upper") + one._at()
		var from := walk.nearest(lower)
		var ahead := fposmod(walk.nearest(upper) - from, walk.length)
		if (ahead <= walk.length / 2.0) == ramp.long_way:
			ahead -= walk.length
		var wide := maxf(walk.at(from).distance_to(lower), walk.at(from + ahead).distance_to(upper))
		var beside := PackedVector2Array()
		for place in walk.places(from - signf(ahead) * wide * MapRamp.BITE, from + ahead, 1.0):
			beside.append(walk.at(place))
		own.append([beside, wide + CLEAR])
	# What lies along the same edge has to keep out of them too.
	_keep.append_array(own)
	return own


## How much of it there may be at a place, from 0 to 1.
func _share(p: Vector2, _own: Array[Array]) -> float:
	var share := smoothstep(CLEAR, CLEAR + SOFT, minf(minf(p.x - _border.position.x, _border.end.x - p.x), minf(p.y - _border.position.y, _border.end.y - p.y)))
	for one in _keep:
		if share <= 0.0:
			return 0.0
		var line: PackedVector2Array = one[0]
		var far := INF
		for i in maxi(line.size() - 1, 1):
			far = minf(far, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[mini(i + 1, line.size() - 1)])))
		share *= smoothstep(one[1], one[1] + SOFT, sqrt(far))
	if share > 0.0 and _keep_in.any(func(around: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, around)):
		return 0.0
	return share


func _move(one: MapPlatform, p: Vector2, walk: OutlineWalk, place: float, own: Array[Array]) -> Vector2:
	var key := MapPlatform.place_key(p)
	if not _moved.has(key):
		var out := walk.outwards(place, 1.5)
		var by := _share(p, own) * _by * _most(p + out * 0.4, one.top)
		var notch := _noise.get_noise_2d(p.x / NOTCH, p.y / NOTCH) * 1.1
		var bend := _noise.get_noise_2d(p.x / BEND + 70.0, p.y / BEND) * 0.6
		var along := _noise.get_noise_2d(p.x / NOTCH + 300.0, p.y / NOTCH)
		_moved[key] = (out * clampf(notch + bend, -1.0, 1.0) + out.orthogonal() * clampf(along, -1.0, 1.0) * ALONG) * by
	var shift: Vector2 = _moved[key]
	if shift != Vector2.ZERO:
		one.shifts[MapPlatform.place_key(p + shift)] = shift
	return p + shift


## By the height of the edge.
func _most(out: Vector2, top: float) -> float:
	var ground := -INF
	for it in _under:
		if it[1] < top and it[1] > ground and Geometry2D.is_point_in_polygon(out, it[0]):
			ground = it[1]
	if ground == -INF:
		return LAYER
	var height := top - ground
	if height < 0.75:
		return STEP
	return LOW if height < MapShape.STRICT else clampf(remap(height, 4.0, 8.0, LAYER, CLIFF), LAYER, CLIFF)
