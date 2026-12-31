class_name MapGround
extends RefCounted
## The ground of a map as it is now, for whoever asks for its height in many places. It answers
## the same as PlatformMap.surface(), only much faster, but it doesn't follow changes.

const SQUARE := 8.0
## Metres. What begins this much above what is under it hangs in the air. Less is a hollow that
## nobody sees.
const AIR := 3.0

## What fills the areas, or null.
var _areas: MapHeightField
## The highest first.
var _all: Array[Dictionary] = []
var _by_square := {}
## Whether anything there hangs in the air.
var _hangs := {}


## Of all platforms, or only what can be stood on, or only what isn't to be a slope.
func _init(map: PlatformMap, water_too := false, without_marked := false, areas_too := true) -> void:
	if areas_too:
		_areas = map.filled
	for one in map.platforms():
		if (one.solid or water_too) and not (without_marked and one.to_be_smoothed):
			_all.append({"at": Vector2(one.position.x, one.position.z), "outline": one.line, "open": one.open, "top": one.top, "rise": one.rise, "foot": one.foot, "ramps": one.ramps().map(func(ramp: MapRamp) -> Array[Dictionary]: return ramp.cuts), "box": one.bounds().grow(0.01), "platform": one})
	_all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.top > b.top)
	for one in _all:
		one.hangs = false
		for i in range(0, one.outline.size(), 3):
			var below := -INF
			for other in _all:
				if other.foot < one.foot:
					below = maxf(below, _height_of(other, one.outline[i] + one.at))
			if below > -INF and below < one.foot - AIR:
				one.hangs = true
				break


func height(p: Vector2) -> float:
	var best := _areas.at(p.x, p.y) if _areas else -INF
	for one: Dictionary in near(p):
		# Nothing that is left can be higher.
		if one.top <= best:
			break
		best = maxf(best, _height_of(one, p))
	return best


## The same, but not what hangs in the air above `from`, as a bridge does.
func height_under(p: Vector2, from: float) -> float:
	near(p)
	if not _hangs[Vector2i((p / SQUARE).floor())]:
		return height(p)
	var here: Array[Vector2] = []
	for one: Dictionary in near(p):
		var its := _height_of(one, p)
		if its > -INF:
			here.append(Vector2(one.foot, its))
	if _areas:
		var its := _areas.at(p.x, p.y)
		if its > -INF:
			here.append(Vector2(its, its))
	here.sort()
	var best := -INF
	for one in here:
		if best > -INF and one.x > maxf(best, from) + AIR:
			break
		best = maxf(best, one.y)
	return best


## Whether what is on top there is a half layer that is to be a slope.
func is_marked(p: Vector2) -> bool:
	for one: Dictionary in near(p):
		if _height_of(one, p) > -INF:
			return one.platform.to_be_smoothed
	return false


## What there may be at a place.
func near(p: Vector2) -> Array:
	var square := Vector2i((p / SQUARE).floor())
	if not _by_square.has(square):
		var box := Rect2(Vector2(square) * SQUARE, Vector2.ONE * SQUARE)
		_by_square[square] = _all.filter(func(one: Dictionary) -> bool: return one.box.intersects(box, true))
		_hangs[square] = _by_square[square].any(func(one: Dictionary) -> bool: return one.hangs)
	return _by_square[square]


func _height_of(one: Dictionary, p: Vector2) -> float:
	if not one.box.has_point(p):
		return -INF
	for piece: PackedVector2Array in one.open:
		if Geometry2D.is_point_in_polygon(p, piece):
			return -INF
	var on: Vector2 = p - one.at
	var ramp_height := -INF
	for cuts: Array[Dictionary] in one.ramps:
		ramp_height = maxf(ramp_height, MapRamp.height_on(cuts, on))
	if ramp_height > -INF:
		return ramp_height
	if not Geometry2D.is_point_in_polygon(on, one.outline):
		return -INF
	return one.rise.at(p) if one.rise else one.top
