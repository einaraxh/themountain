@tool
class_name MapShape
extends Node3D
## Stage 2 of a map: put one beside the platforms, and its flat layers become land. It changes
## no platform, and Stage on the map (PlatformMap) shows the flat layers again.
##
## - The swell lifts and lowers the whole map together, softly, so a step of 1 m stays 1 m.
## - Large tops also get a height of their own from place to place. It is nothing at all near
##   what has to be exact: steps, jumps, grabs, ramps and seams.
## - Walls become rock (RockWall), with overhangs that grow with their height. The top edge stays.
##
## - A river (MapStream) with a Depth gets a bed, and the swell never rises along it (RiverBed).
##
## The end of the map stays level, so that two maps fit side by side, but for where a river goes over it.

## Metres between the places where the height of a top is worked out.
const CELL := 3.0
## Nothing moves this close to what has to be exact, and beyond FREE all of it does.
const EXACT_WITHIN := 4.5
const FREE := 16.0
## Lower than this an edge is one he walks up, jumps or grabs, or that looks like it.
const STRICT := 3.0
const LEAST_UNEVEN := 0.3
const UNEVEN_LENGTH := 34.0
## Metres from the end of the map before all of the swell is there.
const TO_BORDER := 18.0
## How deep a wall may go in, by its height. The last holds for all higher ones.
const DEPTHS: Array[Vector2] = [Vector2(3.0, 0.0), Vector2(4.0, 0.5), Vector2(8.0, 1.1), Vector2(16.0, 1.7), Vector2(28.0, 2.4)]
const TO_RAMP := 2.5
## The ground has to go on this much further in under a wall.
const ROOM := 0.4

## Metres up and down that the whole map swells, and how long the swells are.
@export_range(0.0, 4.0, 0.1) var swell := 1.2
@export_range(20.0, 200.0, 5.0) var swell_length := 70.0
## How much higher or lower an edge may be than drawn, as a share of its height, and in metres.
@export_range(0.0, 0.3, 0.01) var uneven := 0.12
@export_range(0.0, 3.0, 0.1) var most_uneven := 1.2
## 1 is a mild overhang, 0 leaves the walls straight.
@export_range(0.0, 2.0, 0.05) var rock := 1.0
## How rough the edges are, seen from above: 1 is up to a metre in and out on high walls and less on
## low ones, 0 leaves them as smooth as they are drawn (OutlineJag).
@export_range(0.0, 2.0, 0.05) var jagged := 1.0
## Another number gives another land.
@export var chance := 1

## On a coast facing +Z the swell fades out before the sand begins.
@export var coast_start := INF
## Height added to the interior of a bluff, away from edges and joins.
@export_range(0.0, 2.0, 0.05) var crown := 0.0

@export_group("Stage 3")
## How long the turf over the edges is: 1 is as it was made to be, 0 is none.
@export_range(0.0, 2.0, 0.05) var turf := 1.0
## How much rubble there is under the walls.
@export_range(0.0, 2.0, 0.05) var rubble := 1.0
## How many trees, bushes, ferns and flowers grow on the grass.
@export_range(0.0, 2.0, 0.05) var greenery := 1.0

var _border := Rect2()
var _swells := FastNoiseLite.new()
var _tops := FastNoiseLite.new()
## For each platform: "exact" places, the "grid" of heights with its "box", and for each point of
## the outline how deep the wall may go in there ("deep") and how high it is ("high").
var _of := {}
## The bed of a river, if the map has one that is deeper than paint.
var _river: RiverBed


func state() -> Array:
	return [swell, swell_length, uneven, most_uneven, rock, jagged, chance, visible, turf, rubble, greenery, coast_start, crown]


## Has to be done before anything is asked for.
func begin(map: PlatformMap) -> void:
	_border = Rect2()
	for one in map.platforms():
		if one.solid:
			_border = one.bounds() if not _border.has_area() else _border.merge(one.bounds())
	for noise: FastNoiseLite in [_swells, _tops]:
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_swells.seed = chance
	_swells.frequency = 1.0 / swell_length
	_tops.seed = chance + 7
	_tops.frequency = 1.0 / UNEVEN_LENGTH
	_of.clear()
	_river = map.river
	if _river:
		_river.settle(_swell_at)


## How much all of the map is lifted at a place, or `one` platform, that may go over the river.
func lift(x: float, z: float, one: MapPlatform = null) -> float:
	var by := _swell_at(x, z)
	return by + _river.sinks(x, z) if _river and not (one and _river.is_over(one)) else by


func _swell_at(x: float, z: float) -> float:
	var in_x := minf(x - _border.position.x, _border.end.x - x)
	var in_z := minf(z - _border.position.y, _border.end.y - z)
	return _noise_share(Vector2(x, z)) * swell * _swells.get_noise_2d(x, z) * smoothstep(0.0, TO_BORDER, in_x) * smoothstep(0.0, TO_BORDER, in_z)


func _noise_share(p: Vector2) -> float:
	var share := 1.0 - smoothstep(coast_start - FREE, coast_start, p.y) if is_finite(coast_start) else 1.0
	if _river:
		share *= smoothstep(2.0, FREE, _river.to_bank(p))
	return share


## How much higher than drawn a platform's own top is at a place.
func own(one: MapPlatform, x: float, z: float) -> float:
	return own_height(_of.get(one, {}), x, z)


static func own_height(it: Dictionary, x: float, z: float) -> float:
	if it.is_empty():
		return 0.0
	var box: Rect2i = it.box
	var at := Vector2(x, z) / CELL - Vector2(box.position)
	var cell := Vector2i(clampi(floori(at.x), 0, box.size.x - 2), clampi(floori(at.y), 0, box.size.y - 2))
	var part := (at - Vector2(cell)).clampf(0.0, 1.0)
	var grid: PackedFloat32Array = it.grid
	var first := cell.y * box.size.x + cell.x
	return lerpf(lerpf(grid[first], grid[first + 1], part.x), lerpf(grid[first + box.size.x], grid[first + box.size.x + 1], part.x), part.y)


func about(one: MapPlatform) -> Dictionary:
	return _of.get(one, {})


## Finds out what has to stay exact, and how much the rest may move.
func plan(map: PlatformMap) -> void:
	var all: Array[MapPlatform] = map.platforms().filter(func(one: MapPlatform) -> bool: return one.solid)
	var lowest := INF
	for one in all:
		lowest = minf(lowest, one.top)
		_of[one] = {"exact": PackedVector2Array(), "bounds": one.bounds(), "top": one.top}
	var ground := MapGround.new(map, false, map.slopes() != null)
	var slopes: MapHeightField = map.slopes().heights if map.slopes() else null
	for one in all:
		_look_round(one, all, ground, slopes, one.top == lowest)
	for one in all:
		for ramp in one.ramps():
			for cut in ramp.cuts:
				for p: Vector2 in [cut.outer, cut.inner]:
					_keep_exact(all, p + one._at(), one.top)
	if map.slopes():
		for slope in map.slopes().slopes:
			for p in slope.seam:
				_keep_exact(all, p, slope.seam_height + MapSlope.HALF * 2.0)
	for area in map.areas():
		if area.is_filled():
			for i in area.made.seam.size():
				_keep_exact(all, area.made.seam[i], area.highest_seam)
	if _river:
		# Water can't run uphill.
		for p in _river.line:
			_keep_exact(all, p, INF)
	for one in all:
		if one.has_method(&"lay_out") and one.rise:
			_of[one].bridge = true
			for edge: PackedVector2Array in [one.rise.from, one.rise.to]:
				for p in edge:
					_keep_exact(all, p, INF)
		if crown > 0.0 and one.top > lowest and not one.has_method(&"lay_out"):
			var rim := one.outline()
			rim.append(rim[0])
			_of[one].rim = rim
	var plans := all.map(func(one: MapPlatform) -> Dictionary: return _of[one])
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: _lay_grid(plans[i], lowest), all.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)


func _keep_exact(all: Array[MapPlatform], p: Vector2, top: float) -> void:
	for one in all:
		if one.top <= top + 0.1 and one.bounds().grow(EXACT_WITHIN).has_point(p):
			_of[one].exact.append(p)


## Goes round the edge of a platform. Where it is low, both what is above and what is below it are
## to stay as they are.
func _look_round(one: MapPlatform, all: Array[MapPlatform], ground: MapGround, slopes: MapHeightField, is_lowest: bool) -> void:
	# As it is drawn, since the notches in it face all ways.
	var line := one.smooth_outline()
	var real_line := one.outline()
	var walk := OutlineWalk.new(line)
	var map_areas := (get_parent() as PlatformMap).filled
	var deep := PackedFloat32Array()
	var high := PackedFloat32Array()
	for i in line.size():
		var p := line[i]
		var out := walk.outwards(walk.corners[i], map_soft(walk, i))
		var beside := p + out * (0.3 + p.distance_to(real_line[i]))
		var below: MapPlatform = null
		var level := -INF
		for other in all:
			if other != one and not (other.foot > one.top):
				var its := other.height_at(beside.x, beside.y)
				if its > level:
					level = its
					below = other
		if below and absf(one.top - level) < STRICT:
			_of[one].exact.append(p)
			_of[below].exact.append(p)
		if below == null and is_lowest:
			_of[one].exact.append(p)
		var real := ground.height_under(beside, one.foot)
		if map_areas and map_areas.at(beside.x, beside.y) > real:
			real = map_areas.at(beside.x, beside.y)
		var on_slope := false
		if slopes and slopes.at(beside.x, beside.y) > real:
			real = slopes.at(beside.x, beside.y)
			on_slope = true
		var height := one.top - real if real > -INF else 0.0
		var may := depth(height) if one.foot < real - 0.1 else 0.0
		if may > 0.0 and not on_slope:
			# There has to be ground in there, or one could look in under the map.
			var inside := p - out * (may + ROOM)
			var ground_in := -INF
			for other in all:
				if other != one:
					ground_in = maxf(ground_in, other.height_at(inside.x, inside.y))
			var area_there := map_areas != null and map_areas.at(beside.x, beside.y) >= real - 0.05
			if ground_in < real - 0.3 and not area_there:
				may = 0.0
		# A ramp has straight sides.
		for ramp in one.ramps():
			if ramp.height_at(beside - one._at()) > -INF:
				may = 0.0
			for cut in ramp.cuts:
				if may > 0.0 and p.distance_to(cut.outer + one._at()) < TO_RAMP:
					may = 0.0
		# And rock behind that.
		if may > 0.0 and not Geometry2D.is_point_in_polygon(p - out * (may * 2.0 + 1.0), line):
			may *= 0.3
		deep.append(may)
		high.append(height)
	# Less already before a place that can have less.
	var soft := deep.duplicate()
	for i in deep.size():
		for k in range(-2, 3):
			soft[i] = minf(soft[i], deep[posmod(i + k, deep.size())] + absf(k) * 0.25)
	_of[one].deep = soft
	_of[one].high = high


## Half the shorter of the two edges at a corner.
static func map_soft(walk: OutlineWalk, i: int) -> float:
	var line := walk.line
	return maxf(minf(line[i].distance_to(line[(i + 1) % line.size()]), line[i].distance_to(line[posmod(i - 1, line.size())])) * 0.5, 0.05)


func depth(height: float) -> float:
	if height <= DEPTHS[0].x:
		return 0.0
	for i in range(1, DEPTHS.size()):
		if height < DEPTHS[i].x:
			return rock * remap(height, DEPTHS[i - 1].x, DEPTHS[i].x, DEPTHS[i - 1].y, DEPTHS[i].y)
	return rock * DEPTHS[-1].y


func _lay_grid(it: Dictionary, lowest: float) -> void:
	var exact: PackedVector2Array = it.exact
	var box: Rect2 = it.bounds
	var from := Vector2i((box.position / CELL).floor())
	var size := Vector2i((box.end / CELL).ceil()) - from + Vector2i(2, 2)
	var grid := PackedFloat32Array()
	var by := clampf((it.top - lowest) * uneven, minf(LEAST_UNEVEN, most_uneven), most_uneven) if uneven > 0.0 else 0.0
	if it.has("bridge") or (it.top == lowest and is_finite(coast_start)):
		by = 0.0
	for z in size.y:
		for x in size.x:
			var p := Vector2(from + Vector2i(x, z)) * CELL
			var near := FREE * FREE
			for q in exact:
				near = minf(near, p.distance_squared_to(q))
			var share := smoothstep(EXACT_WITHIN, FREE, sqrt(near)) * _noise_share(p)
			var dome := 0.0
			if it.has("rim"):
				var rim: PackedVector2Array = it.rim
				dome = crown * smoothstep(0.0, FREE, MapFill._to_line(p, rim))
			# Each its own land, or all tops would rise and fall alike.
			grid.append(share * (dome + by * clampf(_tops.get_noise_3d(p.x, it.top * 5.0, p.y) * 1.6, -1.0, 1.0)))
	it.box = Rect2i(from, size)
	it.grid = grid


## Three corners to a triangle, as they are on the finished map.
func lifted(corners: PackedVector3Array, one: MapPlatform = null) -> PackedVector3Array:
	var found := corners.duplicate()
	for i in found.size():
		found[i].y += lift(found[i].x, found[i].z, one)
	return found


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if get_parent() is PlatformMap and get_parent().spacing > 0.0 else PackedStringArray(["It only works right under a map with a Spacing."])
