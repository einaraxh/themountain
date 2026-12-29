@tool
class_name ShoreLand
extends ModelLand
## The starting zone in rough blocks: a lake with a beach and a basin inside a bluff.
## On the right the bluff comes down in terraces. A river runs along the top of it, with
## tall forest behind, and falls into the basin at the left edge. Upstream it lies at the
## bottom of a ravine that curves into the mountain.
## North (-Z) is inland and the middle of the beach is at the origin. Sizes are in metres.
## The ground is worked out from the lines and heights below (_height), and the mountain
## is a list of BLOCKS. Change a point or a height and the rest follows.

@export var shape_seed := 4: set = _set_shape_seed
## How crumpled the rock is. 0 gives straight walls.
@export_range(0.0, 2.0) var roughness := 1.0: set = _set_roughness
@export var river_width := 14.0: set = _set_river_width
## Along the top of the bluff, from the mouth of the ravine to the waterfall: X and Z.
@export var upper_bends := PackedVector2Array([Vector2(84, -176), Vector2(48, -200), Vector2(8, -182), Vector2(-32, -206), Vector2(-76, -178), Vector2(-116, -186), Vector2(-162, -156), Vector2(-176, -118), Vector2(-166, -84), Vector2(-136, -72)]): set = _set_upper_bends
## From the pool under the waterfall to the lake.
@export var lower_bends := PackedVector2Array([Vector2(-117, -70), Vector2(-100, -52), Vector2(-108, -24), Vector2(-92, 0), Vector2(-100, 26)]): set = _set_lower_bends
## Metres between the trees of the tall forest.
@export var forest_spacing := 8.5: set = _set_forest_spacing
## Groups of trees in the basin, on the terraces and on the bluff: X, Z and the radius.
@export var groves := PackedVector3Array([Vector3(-20, -56, 15), Vector3(-66, -40, 12), Vector3(-6, -108, 14), Vector3(-62, -104, 13), Vector3(28, -58, 8), Vector3(76, -14, 9), Vector3(72, -66, 7), Vector3(48, -108, 6), Vector3(-88, -146, 10), Vector3(-10, -164, 8), Vector3(66, -154, 7)]): set = _set_groves

## The foot of the zone's wall, from the headland in the lake to the back of the basin.
## The same line for all levels, so that it is one cliff.
const BLUFF: Array[Vector2] = [Vector2(-290, 82), Vector2(-196, 66), Vector2(-164, 50), Vector2(-146, 20), Vector2(-152, -14), Vector2(-132, -44), Vector2(-138, -78), Vector2(-114, -106), Vector2(-90, -114), Vector2(-64, -140), Vector2(-28, -132), Vector2(4, -146)]

## From there each level goes its own way to the mountain, which opens the cliff into
## terraces. "slope" is where it can be walked: a point on its edge, and how long.
const LEVELS: Array[Dictionary] = [
	{"top": 9.0, "edge": [Vector2(22, -112), Vector2(46, -94), Vector2(44, -68), Vector2(66, -48), Vector2(92, -44), Vector2(108, -30), Vector2(150, -30)],
		"slope": Vector2(45, -78), "length": 25.0},
	{"top": 17.0, "edge": [Vector2(26, -128), Vector2(56, -112), Vector2(68, -90), Vector2(92, -82), Vector2(104, -64), Vector2(150, -62)],
		"slope": Vector2(97, -73), "length": 23.0},
	{"top": 26.0, "edge": [Vector2(34, -144), Vector2(64, -134), Vector2(84, -118), Vector2(104, -114), Vector2(150, -106)],
		"slope": Vector2(76, -124), "length": 25.0},
]

## The bottom of the ravine, from its mouth on the bluff to the cavern at its head.
const RAVINE: Array[Vector2] = [Vector2(112, -184), Vector2(142, -196), Vector2(176, -190), Vector2(206, -166), Vector2(220, -128), Vector2(218, -88), Vector2(228, -50), Vector2(234, -28)]
const NEAR := -1.0
const FAR := 1.0

## Each block of the mountain: the outline of its flat top as X and Z, the height of the
## top, how far the walls lean out for every metre down, and what lies on top.
## "ravine" lets a side follow the ravine: which wall, from and to (0 is the mouth, 1 the
## head) and how far from the middle. "outline" goes on from there. "base" is how far
## down a peak on top of another block reaches.
const BLOCKS: Array[Dictionary] = [
	# The near side: the first stop at 62 m and the second at 105 m.
	{"top": 62.0, "lean": 0.25, "cover": "rock", "ravine": [NEAR, 0.07, 1.0, 19.0], "outline": [Vector2(236, -12), Vector2(264, -6), Vector2(250, 40), Vector2(200, 58), Vector2(152, 48), Vector2(128, 20), Vector2(136, -20), Vector2(124, -60), Vector2(130, -100), Vector2(121, -138), Vector2(124, -162)]},
	{"top": 105.0, "lean": 0.25, "cover": "snow", "ravine": [NEAR, 0.40, 1.0, 22.0], "outline": [Vector2(236, -9), Vector2(264, -4), Vector2(244, 26), Vector2(205, 34), Vector2(176, 20), Vector2(168, -20), Vector2(177, -60), Vector2(164, -110), Vector2(168, -146)]},
	{"top": 146.0, "base": 98.0, "lean": 0.34, "cover": "snow", "outline": [Vector2(182, -132), Vector2(187, -130), Vector2(190, -135), Vector2(184, -139)]},
	{"top": 138.0, "base": 98.0, "lean": 0.30, "cover": "snow", "outline": [Vector2(199, 8), Vector2(204, 10), Vector2(207, 4), Vector2(201, 0)]},
	# The other side, higher the further in.
	{"top": 48.0, "lean": 0.25, "cover": "rock", "ravine": [FAR, 0.05, 0.45, 19.0], "outline": [Vector2(225, -215), Vector2(200, -262), Vector2(150, -276), Vector2(112, -258), Vector2(104, -226), Vector2(108, -210)]},
	{"top": 84.0, "lean": 0.22, "cover": "rock", "ravine": [FAR, 0.20, 0.55, 22.0], "outline": [Vector2(262, -170), Vector2(240, -240), Vector2(190, -258), Vector2(152, -244), Vector2(146, -224)]},
	{"top": 124.0, "lean": 0.20, "cover": "snow", "ravine": [FAR, 0.34, 0.53, 25.0], "outline": [Vector2(290, -140), Vector2(290, -200), Vector2(236, -232), Vector2(200, -224)]},
	{"top": 178.0, "lean": 0.12, "cover": "snow", "ravine": [FAR, 0.48, 1.0, 44.0], "outline": [Vector2(280, 28), Vector2(320, 16), Vector2(345, -40), Vector2(345, -130), Vector2(306, -188), Vector2(256, -196)]},
	# The wall that carries the later stop, and the mountain cut off above it, because it goes on.
	{"top": 118.0, "lean": 0.05, "cover": "snow", "ravine": [FAR, 0.46, 1.0, 21.0], "outline": [Vector2(292, -8), Vector2(292, -160)]},
	{"top": 245.0, "lean": 0.18, "cover": "cut", "outline": [Vector2(284, -4), Vector2(280, -60), Vector2(284, -110), Vector2(280, -164), Vector2(308, -164), Vector2(334, -120), Vector2(334, -50), Vector2(314, -4)]},
]

## Ledges along the walls of the ravine: which wall, from and to, and the heights there.
const LEDGES: Array[Array] = [
	[NEAR, 0.10, 0.50, 25.3, 56.0],
	[FAR, 0.50, 0.88, 58.0, 82.0],
	[NEAR, 0.88, 0.66, 84.0, 105.2],
]
const LEDGE_STEPS := 24
## Bridges between the ends of two ledges.
const BRIDGES: Array[float] = [0.50, 0.88]

## Walls meant for climbing, drawn as zigzag lines: a point on the edge above, the way
## the wall faces, and the height of that edge.
const CLIMBS: Array[Dictionary] = [
	{"at": Vector2(122, -130), "faces": Vector2(-1, 0), "to": 62.0},
	{"at": Vector2(168, -100), "faces": Vector2(-1, 0), "to": 105.0},
	{"at": Vector2(-44, -136), "faces": Vector2(0.1, 1), "to": 26.0},
]

const GRASS := Color(0.42, 0.60, 0.30)
const FOREST_FLOOR := Color(0.30, 0.46, 0.27)
const EARTH := Color(0.60, 0.52, 0.38)
const SAND := Color(0.86, 0.77, 0.55)
const LAKE_BED := Color(0.42, 0.50, 0.48)
const ROCK := Color(0.52, 0.52, 0.56)
const MOUNTAIN_ROCK := Color(0.42, 0.48, 0.62)
const SNOW := Color(0.92, 0.95, 1.0)
const IRON := Color(0.25, 0.22, 0.22)
const CUT := Color(0.30, 0.25, 0.23)
const FLOOR := -20.0

## The model is cut off along an oval.
const EDGE_MIDDLE := Vector2(75, -90)
const EDGE_SIZE := Vector2(300, 225)

## How wide the foot of a cliff is, for each level.
const STEEP := 2.3

## At the head of the ravine: where the river leaves the rock, and the way it faces.
const CAVERN := Vector3(234, 31.0, -17)
const CAVERN_FACES := Vector3(0, 0, -1)
const CAVERN_WIDTH := 17.0
const CAVERN_HEIGHT := 14.0

const FIRST_STOP := Vector2(138, -62)
const SECOND_STOP := Vector2(187, -66)
const LATER_STOP := Vector2(250, -72)
const LIFT_FOOT := Vector2(26, -24)

## The middle of each ledge in the ravine, from its start to its end.
var ledges: Array[PackedVector3Array] = []

var _queued := false
## The edge of each level, closed around everything that is at least that high.
var _edges: Array[PackedVector2Array] = []
## Water, with its level as Y. The upper river starts at the head of the ravine.
var _upper := PackedVector3Array()
var _lower := PackedVector3Array()
var _ravine := PackedVector2Array()
## Everything on this side of the upper river; beyond it is tall forest.
var _hither := PackedVector2Array()
## For finding the surface without waiting for physics.
var _ground_faces: TriangleMesh
var _rock_faces: TriangleMesh


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_queued = false
	_noise.seed = shape_seed
	_noise.frequency = 0.02
	_rng.seed = shape_seed
	_plan_edges()
	_plan_rivers()
	_build_ground()
	_build_rock()
	_build_water()
	_build_trees()
	_build_boat()
	_build_lift()
	_build_climbs()


func places() -> Dictionary:
	return {
		"Beach": on(Vector2(-45, -4), 5.0),
		"Lake": Vector3(-20, 3, 75),
		"Tall forest": on(Vector2(-90, -240), 24.0),
		"Waterfall": on(Vector2(-148, -72), 12.0),
		"Bluff": on(Vector2(-10, -156), 9.0),
		"Terraces": on(Vector2(82, -100), 8.0),
		"Old lift": on(LIFT_FOOT, 15.0),
		"First stop": on(FIRST_STOP, 16.0),
		"Second stop": on(SECOND_STOP, 16.0),
		"Ravine": Vector3(150, 66, -196),
		"Later stop": on(LATER_STOP, 22.0),
	}


func about() -> String:
	return "The basin is about 280 m wide and 140 m deep, inside a 26 m bluff.\nYellow zigzags: walls to climb."


# --- Lines on the map --------------------------------------------------------------

func _plan_edges() -> void:
	_edges.clear()
	for k in LEVELS.size():
		# Lower levels stand a little further out, so the cliff has steps in it.
		var out := (LEVELS.size() - 1 - k) * (STEEP + 0.5)
		var line := PackedVector2Array()
		var shared := _smooth(PackedVector2Array(BLUFF), 5.0)
		for i in shared.size():
			var along := shared[mini(i + 1, shared.size() - 1)] - shared[maxi(i - 1, 0)]
			line.append(shared[i] + Vector2(-along.y, along.x).normalized() * out)
		var own := PackedVector2Array([line[-1]])
		own.append_array(PackedVector2Array(LEVELS[k].edge))
		var rest := _smooth(own, 5.0)
		for i in range(1, rest.size()):
			line.append(rest[i])
		for i in line.size():
			line[i] += Vector2(_noise.get_noise_2d(line[i].x * 4.0, line[i].y * 4.0), _noise.get_noise_2d(line[i].y * 4.0, line[i].x * 4.0 + 500.0)) * 5.0 * roughness
		line.append_array([Vector2(600, line[-1].y), Vector2(600, -600), Vector2(-600, -600), Vector2(-600, 82)])
		_edges.append(line)


func _plan_rivers() -> void:
	_ravine = _smooth(PackedVector2Array(RAVINE), 6.0)
	_upper.clear()
	_lower.clear()
	# Down the ravine, then along the bluff to the point of its edge nearest the last bend.
	var course := _ravine.duplicate()
	course.reverse()
	var bends := PackedVector2Array([_ravine[1], _ravine[0]])
	bends.append_array(upper_bends)
	var over := bends[-1]
	var lip := _edges[-1][0]
	for i in _edges[-1].size() - 5:
		var p := Geometry2D.get_closest_point_to_segment(over, _edges[-1][i], _edges[-1][i + 1])
		if p.distance_to(over) < lip.distance_to(over):
			lip = p
	bends[-1] = lip
	var outside := _smooth(bends, 7.0)
	for i in range(2, outside.size()):
		course.append(outside[i])
	var mouth := _ravine.size()
	for i in course.size():
		# Falls a few metres in the ravine and hardly at all on the bluff.
		var level := lerpf(30.0, 25.4, float(i) / mouth) if i < mouth else lerpf(25.4, 24.8, float(i - mouth) / (course.size() - mouth))
		_upper.append(Vector3(course[i].x, level, course[i].y))
	var level := INF
	for p in _smooth(lower_bends, 7.0):
		level = minf(level, _basin_floor(p.x, p.y) - 0.8)
		_lower.append(Vector3(p.x, maxf(level, -0.2), p.y))

	_hither.clear()
	_hither.append(Vector2(600, _ravine[0].y))
	for i in range(mouth, course.size()):
		_hither.append(course[i])
	_hither.append_array([Vector2(-140, -60), Vector2(-148, 20), Vector2(-164, 56), Vector2(-164, 600), Vector2(600, 600)])


## The middle of the ravine, from 0 at the mouth to 1 at the head.
func ravine_at(t: float) -> Vector2:
	var at := clampf(t, 0.0, 1.0) * (_ravine.size() - 1)
	var i := mini(floori(at), _ravine.size() - 2)
	return _ravine[i].lerp(_ravine[i + 1], at - i)


## Straight towards one of its walls.
func _ravine_side(t: float, wall: float) -> Vector2:
	var along := (ravine_at(t + 0.03) - ravine_at(t - 0.03)).normalized()
	return Vector2(-along.y, along.x) * -wall


# --- The shape of the land ---------------------------------------------------------

## The highest ground or rock at a point.
func surface(x: float, z: float) -> float:
	return maxf(_from_above(_ground_faces, x, z), _from_above(_rock_faces, x, z))


## How deep a point is under one of the rivers, 0 when it is not.
func river_depth(p: Vector3) -> float:
	for river: PackedVector3Array in [_upper, _lower]:
		var near := _nearest(river, p.x, p.z)
		if near.x < river_width * 0.6 and p.y < near.y and p.y > near.y - 5.0:
			return near.y - p.y
	return 0.0


## Metres from the lake shore, below 0 out in the lake.
func _inland(x: float, z: float) -> float:
	return -z + 24.0 * minf(pow(x / 140.0, 2.0), 1.2) + 9.0 * _noise.get_noise_2d(x * 1.2, 40.0)


## Beach and grass, before anything stands on it.
func _basin_floor(x: float, z: float) -> float:
	var inland := _inland(x, z)
	if inland < 0.0:
		return maxf(inland * 0.09, -8.0)
	var y := minf(inland, 30.0) * 0.06 + maxf(inland - 30.0, 0.0) * 0.02
	return y + _noise.get_noise_2d(x * 1.4, z * 1.4) * 2.4 * smoothstep(18.0, 50.0, inland)


func _height(x: float, z: float) -> float:
	var here := Vector2(x, z)
	var ground := _basin_floor(x, z)
	for k in LEVELS.size():
		var top: float = LEVELS[k].top + _noise.get_noise_2d(x * 1.6 + 70.0 * k, z * 1.6) * 1.0
		if Geometry2D.is_point_in_polygon(here, _edges[k]):
			ground = top
			continue
		var wide := _slope_length(k, here)
		var away := _distance(_edges[k], here, wide)
		if away < wide:
			ground = lerpf(top, ground, away / wide)
	var near := _nearest(_upper, x, z)
	if ground > 20.0:
		if not Geometry2D.is_point_in_polygon(here, _hither):
			# Uphill behind the river, where the tall forest stands.
			ground += smoothstep(river_width * 0.7, 80.0, near.x) * 18.0
		ground = lerpf(maxf(near.y + 0.7, 25.0), ground, smoothstep(river_width * 0.7, river_width * 1.6, near.x))
	else:
		near = _nearest(_lower, x, z)
		if ground > near.y + 5.0:
			return ground
	return lerpf(minf(near.y - 2.4, ground), ground, smoothstep(river_width * 0.36, river_width * 0.56, near.x))


## How far out from its edge a level reaches the one below: a few metres where it is
## cliff, and a long way where it can be walked.
func _slope_length(level: int, p: Vector2) -> float:
	var away := p.distance_to(LEVELS[level].slope)
	# Measured along the edge as well as out from it, so the slope fans out.
	return lerpf(LEVELS[level].length, STEEP, smoothstep(17.0, 31.0, away))


func _distance(line: PackedVector2Array, p: Vector2, most: float) -> float:
	var best := INF
	for i in line.size() - 4:
		var a := line[i]
		if absf(a.x - p.x) > most + 9.0 or absf(a.y - p.y) > most + 9.0:
			continue
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, line[i + 1]).distance_squared_to(p))
	return sqrt(best)


## Distance to a river, and the water level there.
func _nearest(river: PackedVector3Array, x: float, z: float) -> Vector2:
	var here := Vector2(x, z)
	var best := Vector2(INF, 0)
	for i in river.size() - 1:
		var a := Vector2(river[i].x, river[i].z)
		var b := Vector2(river[i + 1].x, river[i + 1].z)
		var t := clampf((here - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var away := here.distance_squared_to(a.lerp(b, t))
		if away < best.x:
			best = Vector2(away, lerpf(river[i].y, river[i + 1].y, t))
	return Vector2(sqrt(best.x), best.y)


# --- Ground ----------------------------------------------------------------------------

## Points along every edge, foot and river bank, and loose ones in between, joined into
## triangles. That keeps the cliffs sharp however few triangles there are.
func _build_ground() -> void:
	var points := PackedVector2Array()
	var taken := {}
	var rim := PackedVector2Array()
	for i in 192:
		rim.append(EDGE_MIDDLE + Vector2.from_angle(TAU * i / 192.0) * EDGE_SIZE)
		_take(points, taken, rim[i], 0.5)
	for k in LEVELS.size():
		var line := _edges[k]
		for i in line.size() - 4:
			var along := line[mini(i + 1, line.size() - 5)] - line[maxi(i - 1, 0)]
			_take(points, taken, line[i], 1.3)
			_take(points, taken, line[i] + Vector2(-along.y, along.x).normalized() * _slope_length(k, line[i]), 1.3)
	for river: PackedVector3Array in [_upper, _lower]:
		for i in river.size():
			var along := river[mini(i + 1, river.size() - 1)] - river[maxi(i - 1, 0)]
			var side := Vector2(-along.z, along.x).normalized() * river_width
			for share: float in [-0.57, -0.35, 0.35, 0.57]:
				_take(points, taken, Vector2(river[i].x, river[i].z) + side * share, 1.8)
	var z := EDGE_MIDDLE.y - EDGE_SIZE.y
	while z < EDGE_MIDDLE.y + EDGE_SIZE.y:
		var x := EDGE_MIDDLE.x - EDGE_SIZE.x
		while x < EDGE_MIDDLE.x + EDGE_SIZE.x:
			_take(points, taken, Vector2(x, z) + Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5)), 4.2)
			x += 8.0
		z += 8.0

	var corners := PackedVector3Array()
	for p in points:
		corners.append(Vector3(p.x, _height(p.x, p.y), p.y))
	var soil := FacetBuilder.new(shape_seed)
	var picks := Geometry2D.triangulate_delaunay(points)
	for i in range(0, picks.size(), 3):
		_soil(soil, corners[picks[i]], corners[picks[i + 1]], corners[picks[i + 2]])
	# The cut sides, as if sliced out of the world.
	soil.side_color = CUT
	for i in rim.size():
		var a := corners[i]
		var b := corners[(i + 1) % rim.size()]
		soil.quad(a, b, Vector3(b.x, FLOOR, b.z), Vector3(a.x, FLOOR, a.z), a - Vector3(EDGE_MIDDLE.x, 0, EDGE_MIDDLE.y))
	_ground_faces = TriangleMesh.new()
	_ground_faces.create_from_faces(soil._verts)
	soil.commit(_part("Ground"))


## Adds a point unless there is one closer than `room` already.
func _take(points: PackedVector2Array, taken: Dictionary, p: Vector2, room: float) -> void:
	if ((p - EDGE_MIDDLE) / EDGE_SIZE).length() > (1.001 if room < 1.0 else 0.985):
		return
	var cell := Vector2i((p / 5.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other: Vector2 in taken.get(cell + Vector2i(x, y), []):
				if other.distance_to(p) < room:
					return
	if not taken.has(cell):
		taken[cell] = []
	taken[cell].append(p)
	points.append(p)


func _soil(soil: FacetBuilder, a: Vector3, b: Vector3, c: Vector3) -> void:
	var middle := (a + b + c) / 3.0
	var here := Vector2(middle.x, middle.z)
	soil.side_color = ROCK
	soil.top_color = GRASS
	var bare := _noise.get_noise_2d(middle.x * 5.0, middle.z * 5.0)
	# Rockier towards the mountain.
	var stony := smoothstep(20.0, 115.0, middle.x) * smoothstep(5.0, 9.0, middle.y)
	if middle.y > 23.0 and not Geometry2D.is_point_in_polygon(here, _hither):
		soil.top_color = FOREST_FLOOR
	elif middle.y < -0.4:
		soil.top_color = LAKE_BED
	elif _inland(middle.x, middle.z) < 16.0 and middle.y < 7.0:
		soil.top_color = SAND
	elif bare > 0.45 - stony * 0.55:
		soil.top_color = ROCK
	var up := (c - a).cross(b - a).normalized()
	if absf(up.y) < 0.965 and absf(up.y) > 0.7 and middle.y > 3.0 and middle.y < 27.0:
		for level in LEVELS:
			if here.distance_to(level.slope) < level.length + 4.0:
				soil.top_color = EARTH
	soil.tri(a, b, c, Vector3.UP)


# --- Rock ------------------------------------------------------------------------------

func _build_rock() -> void:
	var rock := FacetBuilder.new(shape_seed)
	for block in BLOCKS:
		_block(rock, block)
	_cavern(rock)
	_rock_faces = TriangleMesh.new()
	_rock_faces.create_from_faces(rock._verts)
	# These find the walls of the ravine by themselves.
	# All of them before any is built, so that they follow the walls and not each other.
	ledges.clear()
	for i in LEDGES.size():
		ledges.append(_plan_ledge(i))
	for i in LEDGES.size():
		_ledge(rock, i)
	_stone_arch(rock, 0.27, 58.0)
	_stone_arch(rock, 0.75, 92.0)
	_rock_faces.create_from_faces(rock._verts)
	# Boulders, most of them on the terraces and under the mountain.
	for area: Rect2 in [Rect2(42, -140, 78, 104), Rect2(66, -130, 50, 76), Rect2(130, -130, 26, 150), Rect2(-10, -120, 60, 100), Rect2(-100, -170, 200, 40)]:
		for i in 12:
			var p := area.position + area.size * Vector2(_rng.randf(), _rng.randf())
			if _is_flat(p) and not _in_the_way(p):
				_boulder(rock, on(p), _rng.randf_range(0.7, 2.6))
	rock.commit(_part("Rock"))


## A flat top with crumpled walls under it that lean outwards on the way down.
func _block(rock: FacetBuilder, block: Dictionary) -> void:
	var top: float = block.top
	var cover: String = block.cover
	var corners := PackedVector2Array()
	if block.has("ravine"):
		for i in 25:
			var t := lerpf(block.ravine[1], block.ravine[2], i / 24.0)
			corners.append(ravine_at(t) + _ravine_side(t, block.ravine[0]) * block.ravine[3])
	# Its walls in the ravine stand nearly straight.
	var straight := corners.size()
	corners.append_array(PackedVector2Array(block.outline))
	var rim := PackedVector2Array()
	var leans := PackedFloat32Array()
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var pieces := maxi(roundi(a.distance_to(b) / 7.0), 1)
		for k in pieces:
			leans.append(0.05 if i < straight or (straight > 0 and i == corners.size() - 1) else block.lean)
			rim.append(a.lerp(b, float(k) / pieces) + (b - a).orthogonal().normalized() * _rng.randf_range(-1.5, 1.5) * (roughness if pieces > 1 else 0.0))
	var count := rim.size()
	var out := PackedVector2Array()
	for i in count:
		out.append((rim[(i + 1) % count] - rim[i - 1]).orthogonal().normalized())
	if Geometry2D.is_polygon_clockwise(rim) != Geometry2D.is_polygon_clockwise(PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1)])):
		for i in count:
			out[i] = -out[i]

	var tall: float = top - block.get("base", -12.0)
	var levels := maxi(roundi(tall / 8.0), 3)
	var above := PackedVector3Array()
	for p in rim:
		above.append(Vector3(p.x, top, p.y))
	var edge := above.duplicate()
	for k in range(1, levels + 1):
		var down := tall * k / levels
		var below := PackedVector3Array()
		for i in count:
			var p := rim[i] + out[i] * (down * leans[i] + _rng.randf_range(-1.3, 1.3) * roughness)
			below.append(Vector3(p.x, top - down + _rng.randf_range(-1.5, 1.5) * roughness, p.y))
		for i in count:
			var next := (i + 1) % count
			var y := above[i].y
			rock.side_color = ROCK.lerp(MOUNTAIN_ROCK, smoothstep(25.0, 60.0, y))
			if y > 128.0 + 14.0 * _noise.get_noise_2d(above[i].x * 4.0, above[i].z * 4.0) and cover != "cut":
				rock.side_color = SNOW
			rock.top_color = rock.side_color
			var outward := Vector3(out[i].x, 0.2, out[i].y)
			if _in_cavern((above[i] + above[next] + below[i] + below[next]) / 4.0):
				continue
			rock.tri(above[i], above[next], below[next], outward)
			rock.tri(above[i], below[next], below[i], outward)
		above = below

	# The top, with a few loose points so that its facets are not all slivers.
	var points := rim.duplicate()
	var bounds := Rect2(rim[0], Vector2.ZERO)
	for p in rim:
		bounds = bounds.expand(p)
	var x := bounds.position.x
	while x < bounds.end.x:
		var z := bounds.position.y
		while z < bounds.end.y:
			var p := Vector2(x, z) + Vector2(_rng.randf_range(-2, 2), _rng.randf_range(-2, 2))
			if Geometry2D.is_point_in_polygon(p, rim) and Geometry2D.is_point_in_polygon(p + Vector2(3, 0), rim) and Geometry2D.is_point_in_polygon(p - Vector2(3, 0), rim):
				points.append(p)
				edge.append(Vector3(p.x, top + _rng.randf_range(-0.2, 0.25) * roughness, p.y))
			z += 8.0
		x += 8.0
	var picks := Geometry2D.triangulate_delaunay(points)
	for i in range(0, picks.size(), 3):
		var middle := (points[picks[i]] + points[picks[i + 1]] + points[picks[i + 2]]) / 3.0
		if not Geometry2D.is_point_in_polygon(middle, rim):
			continue
		var stone := ROCK.lerp(MOUNTAIN_ROCK, smoothstep(25.0, 60.0, top))
		var bare := _noise.get_noise_2d(middle.x * 5.0, middle.y * 5.0)
		match cover:
			"grass": rock.top_color = GRASS if bare < 0.22 else stone
			"patchy": rock.top_color = GRASS.lerp(stone, 0.25) if bare < -0.05 else stone
			"snow": rock.top_color = SNOW if bare < 0.15 else stone
			"cut": rock.top_color = CUT
			_: rock.top_color = stone.lightened(0.08)
		rock.tri(edge[picks[i]], edge[picks[i + 1]], edge[picks[i + 2]], Vector3.UP)


## The wall of the ravine at a height, and the way from it back to the middle.
func _ravine_wall(t: float, wall: float, y: float) -> Vector3:
	var middle := ravine_at(t)
	var side := _ravine_side(t, wall)
	var hit := _rock_faces.intersect_ray(Vector3(middle.x, y, middle.y), Vector3(side.x, 0, side.y))
	return hit.position if not hit.is_empty() else Vector3(middle.x + side.x * 18.0, y, middle.y + side.y * 18.0)


## The middle of a ledge, point by point: LEDGES[index] with two flat pieces more at each
## end, to turn onto a bridge.
func _plan_ledge(index: int) -> PackedVector3Array:
	var ledge := LEDGES[index]
	var far := PackedFloat32Array()
	for i in range(-2, LEDGE_STEPS + 3):
		# The nearest rock around this point, so that no spur sticks out over the path.
		var nearest := 25.0
		for part: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			var t := _ledge_at(ledge, i + part)
			for up: float in [0.5, 2.0]:
				var wall := _ravine_wall(t, ledge[0], minf(_ledge_height(ledge, i) + up, 104.0 if ledge[0] == NEAR else INF))
				nearest = minf(nearest, Vector2(wall.x, wall.z).distance_to(ravine_at(t)))
		far.append(nearest)
	var path := PackedVector3Array()
	for i in far.size():
		# Even out the bumps in the wall, or the path would break up at them. Averaging
		# what is nearest close by never ends up inside the rock.
		var sum := 0.0
		for k in range(-2, 3):
			var nearest := INF
			for j in range(-2, 3):
				nearest = minf(nearest, far[clampi(i + k + j, 0, far.size() - 1)])
			sum += nearest
		var t := _ledge_at(ledge, i - 2)
		var p := ravine_at(t) + _ravine_side(t, ledge[0]) * (sum / 5.0 - 2.4)
		path.append(Vector3(p.x, _ledge_height(ledge, i - 2), p.y))
	return path


func _ledge_at(ledge: Array, i: float) -> float:
	return lerpf(ledge[1], ledge[2], i / LEDGE_STEPS)


func _ledge_height(ledge: Array, i: int) -> float:
	return lerpf(ledge[3], ledge[4], clampf(float(i) / LEDGE_STEPS, 0.0, 1.0))


## A path along the wall of the ravine, going up.
func _ledge(rock: FacetBuilder, index: int) -> void:
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	var path := ledges[index]
	for i in path.size():
		var side := _ravine_side(_ledge_at(LEDGES[index], i - 2), LEDGES[index][0])
		inner.append(path[i] + Vector3(side.x, 0, side.y) * 6.5)
		outer.append(path[i] - Vector3(side.x, 0, side.y) * _rng.randf_range(2.2, 3.2))
	rock.side_color = MOUNTAIN_ROCK
	rock.top_color = EARTH.lerp(MOUNTAIN_ROCK, 0.5)
	for i in inner.size() - 1:
		rock.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], Vector3.UP)
		var from := (outer[i] - inner[i]) * Vector3(1, 0, 1)
		rock.quad(outer[i], outer[i + 1], outer[i + 1] + Vector3.DOWN * 1.6, outer[i] + Vector3.DOWN * 1.6, from)
		rock.quad(outer[i] + Vector3.DOWN * 1.6, outer[i + 1] + Vector3.DOWN * 1.6, inner[i + 1] + Vector3.DOWN * 9.0, inner[i] + Vector3.DOWN * 9.0, from + Vector3.DOWN * 5.0)
	for i: int in [0, inner.size() - 1]:
		rock.quad(outer[i], outer[i] + Vector3.DOWN * 1.6, inner[i] + Vector3.DOWN * 9.0, inner[i], (outer[i] - outer[1 if i == 0 else i - 1]))


## Rock that has stayed behind between the walls.
func _stone_arch(rock: FacetBuilder, t: float, y: float) -> void:
	var from := _ravine_wall(t, NEAR, y - 8.0)
	var to := _ravine_wall(t + 0.02, FAR, y - 8.0)
	rock.side_color = MOUNTAIN_ROCK.darkened(0.08)
	rock.top_color = MOUNTAIN_ROCK.lightened(0.1)
	var before := from
	for i in range(-1, 10):
		var share := i / 8.0
		var p := from.lerp(to, share) + Vector3.UP * (sin(clampf(share, 0, 1) * PI) * 8.0)
		if i >= 0:
			var thick := 4.0 + 5.0 * absf(share - 0.5)
			rock.box(Transform3D(Basis.looking_at(p - before), (p + before) / 2.0), Vector3(thick, thick, p.distance_to(before) + 1.6))
		before = p


func _boulder(rock: FacetBuilder, foot: Vector3, size: float) -> void:
	rock.side_color = ROCK.lerp(MOUNTAIN_ROCK, smoothstep(25.0, 60.0, foot.y)).darkened(0.08)
	rock.top_color = rock.side_color.lightened(0.12)
	var turn := _rng.randf() * TAU
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / 5.0)
		low.append(foot + way * size * _rng.randf_range(0.9, 1.3) + Vector3.DOWN * 0.6)
		high.append(foot + way * size * _rng.randf_range(0.5, 0.8) + Vector3.UP * size * _rng.randf_range(0.8, 1.2))
	for i in 5:
		var j := (i + 1) % 5
		rock.quad(low[i], low[j], high[j], high[i], (low[i] + low[j]) / 2.0 - foot)
		rock.tri(high[i], high[j], foot + Vector3.UP * size * 1.1, Vector3.UP)


## Where the wall is left open for the cavern.
func _in_cavern(p: Vector3) -> bool:
	var from := p - CAVERN
	var side := CAVERN_FACES.cross(Vector3.UP)
	return absf(from.dot(CAVERN_FACES)) < 14.0 and absf(from.dot(side)) < CAVERN_WIDTH * 0.5 and from.y > -6.0 and from.y < CAVERN_HEIGHT - 3.0


## A rough arch around the opening and a dark hall behind it.
func _cavern(rock: FacetBuilder) -> void:
	var side := CAVERN_FACES.cross(Vector3.UP)
	var corners := 9
	var hall: Array[PackedVector3Array] = []
	var shell: Array[PackedVector3Array] = []
	for step: float in [6.0, 0.0, -9.0, -20.0, -34.0]:
		var ring := PackedVector3Array()
		var outer := PackedVector3Array()
		for i in corners:
			var turn := PI * i / (corners - 1)
			var way := side * cos(turn) * CAVERN_WIDTH / 2.0 + Vector3.UP * (sin(turn) * CAVERN_HEIGHT - 4.0)
			var at := CAVERN + CAVERN_FACES * step
			ring.append(at + way * _rng.randf_range(0.92, 1.06))
			outer.append(at + way * _rng.randf_range(1.45, 1.65) + Vector3.DOWN * (6.0 if i % (corners - 1) == 0 else 0.0))
		hall.append(ring)
		shell.append(outer)
	for k in hall.size() - 1:
		for i in corners - 1:
			var axis := CAVERN + Vector3.UP * 3.0
			var middle := (hall[k][i] + hall[k + 1][i + 1]) / 2.0
			var inward := axis - middle
			inward -= CAVERN_FACES * inward.dot(CAVERN_FACES)
			rock.side_color = MOUNTAIN_ROCK.darkened(0.45 + 0.13 * k)
			rock.top_color = rock.side_color
			rock.quad(hall[k][i], hall[k][i + 1], hall[k + 1][i + 1], hall[k + 1][i], inward)
			if k < 2:
				rock.side_color = ROCK.lerp(MOUNTAIN_ROCK, 0.5)
				rock.top_color = rock.side_color
				rock.quad(shell[k][i], shell[k][i + 1], shell[k + 1][i + 1], shell[k + 1][i], -inward)
	rock.side_color = ROCK.lerp(MOUNTAIN_ROCK, 0.5)
	for i in corners - 1:
		rock.quad(hall[0][i], hall[0][i + 1], shell[0][i + 1], shell[0][i], CAVERN_FACES)
	# The lip the water runs over, and the end of the hall.
	rock.quad(hall[0][0], hall[0][-1], hall[-1][-1], hall[-1][0], Vector3.UP)
	rock.quad(hall[0][0], hall[0][-1], shell[0][-1], shell[0][0], CAVERN_FACES)
	rock.side_color = Color(0.05, 0.06, 0.10)
	for i in range(1, corners - 1):
		rock.tri(hall[-1][0], hall[-1][i], hall[-1][i + 1], CAVERN_FACES)


func _is_flat(p: Vector2) -> bool:
	var y := surface(p.x, p.y)
	return absf(surface(p.x + 3.0, p.y) - y) < 1.5 and absf(surface(p.x - 3.0, p.y) - y) < 1.5 \
			and absf(surface(p.x, p.y + 3.0) - y) < 1.5 and absf(surface(p.x, p.y - 3.0) - y) < 1.5


## Slopes, rivers and the lift stay clear.
func _in_the_way(p: Vector2) -> bool:
	for level in LEVELS:
		if p.distance_to(level.slope) < 20.0:
			return true
	for stop: Vector2 in [FIRST_STOP, LIFT_FOOT]:
		if p.distance_to(stop) < 11.0:
			return true
	return minf(_nearest(_upper, p.x, p.y).x, _nearest(_lower, p.x, p.y).x) < river_width * 0.9


# --- Water -----------------------------------------------------------------------------

func _build_water() -> void:
	var lake := _mesh_part("Lake")
	var disc := CylinderMesh.new()
	disc.top_radius = 0.999
	disc.bottom_radius = 0.999
	disc.height = 0.02
	disc.radial_segments = 192
	disc.rings = 0
	lake.mesh = disc
	lake.position = Vector3(EDGE_MIDDLE.x, -0.02, EDGE_MIDDLE.y)
	lake.scale = Vector3(EDGE_SIZE.x, 1, EDGE_SIZE.y)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.22, 0.50, 0.66, 0.88)
	blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blue.roughness = 0.35
	lake.material_override = blue

	_ribbon("UpperRiver", _upper, river_width, 2.2)
	_ribbon("LowerRiver", _lower, river_width, 1.6)
	var pool := _mesh_part("Pool")
	var round_disc := disc.duplicate() as CylinderMesh
	round_disc.top_radius = river_width * 0.72
	round_disc.bottom_radius = round_disc.top_radius
	round_disc.radial_segments = 14
	pool.mesh = round_disc
	pool.position = _lower[0] + Vector3.DOWN * 0.03
	var foam := StandardMaterial3D.new()
	foam.albedo_color = Color(0.60, 0.80, 0.90)
	pool.material_override = foam

	# Over the edge of the bluff, down its steps and into the pool.
	var lip := _upper[-1]
	var out := ((_lower[0] - lip) * Vector3(1, 0, 1)).normalized()
	var fall := PackedVector3Array([_upper[-2], lip])
	var before := 0.0
	for i in range(1, 13):
		# In front of the rock, wherever that is at this height.
		var y := lerpf(lip.y - 0.3, _lower[0].y - 0.1, i / 12.0)
		for across: float in [-0.4, 0.0, 0.4]:
			var from := Vector3(lip.x, y, lip.z) + out * 24.0 + out.cross(Vector3.UP) * across * river_width
			var hit := _ground_faces.intersect_ray(from, -out)
			if not hit.is_empty():
				before = maxf(before, (hit.position - lip).dot(out) + 0.7)
		fall.append(Vector3(lip.x, y, lip.z) + out * before)
	_ribbon("Waterfall", fall, river_width * 0.85, 9.0)
	# Out of the dark at the head of the ravine.
	var spring := PackedVector3Array([CAVERN - CAVERN_FACES * 30.0, CAVERN + CAVERN_FACES * 6.0, CAVERN + CAVERN_FACES * 8.0 + Vector3.DOWN * 0.9])
	_ribbon("Spring", spring, CAVERN_WIDTH * 0.72, 3.0)
	# A thin one over the wall of the ravine.
	var high := _ravine_wall(0.34, FAR, 82.0)
	var in_ravine := _ravine_side(0.34, NEAR)
	var away := Vector3(in_ravine.x, 0, in_ravine.y)
	_ribbon("SideFall", PackedVector3Array([high - away * 3.0 + Vector3.UP * 2.6, high + away * 1.5 + Vector3.UP * 2.4, high + away * 4.0 + Vector3.DOWN * 12.0, high + away * 5.5 + Vector3.DOWN * 57.0]), 3.5, 12.0)


# --- Trees -----------------------------------------------------------------------------

func _build_trees() -> void:
	var wood := FacetBuilder.new(shape_seed)
	for grove in groves:
		_grove(wood, Vector2(grove.x, grove.y), grove.z)
	# The tall forest beyond the upper river.
	var x := -225.0
	while x < 150.0:
		var z := -305.0
		while z < 130.0:
			var p := Vector2(x, z) + Vector2(_rng.randf(), _rng.randf()) * forest_spacing * 0.8
			var from_middle := (p - EDGE_MIDDLE) / EDGE_SIZE
			if from_middle.length() < 0.97 and not Geometry2D.is_point_in_polygon(p, _hither) and _nearest(_upper, p.x, p.y).x > river_width * 0.95:
				var y := _from_above(_ground_faces, p.x, p.y)
				if y > 23.0 and _is_flat(p) and _from_above(_rock_faces, p.x, p.y) < y:
					_tree(wood, Vector3(p.x, y - 0.5, p.y), _rng.randf_range(1.5, 2.5))
			z += forest_spacing
		x += forest_spacing
	wood.commit(_part("Trees"))


func _grove(wood: FacetBuilder, middle: Vector2, radius: float) -> void:
	var placed: Array[Vector2] = []
	for i in roundi(radius * radius * 0.14):
		var p := middle + Vector2.from_angle(_rng.randf() * TAU) * radius * sqrt(_rng.randf())
		if placed.any(func(other: Vector2) -> bool: return other.distance_to(p) < 3.4) \
				or _in_the_way(p) or not _is_flat(p):
			continue
		placed.append(p)
		_tree(wood, on(p, -0.4), _rng.randf_range(0.8, 1.4))


# --- Things ----------------------------------------------------------------------------

## Pulled up on the sand, with the bow inland.
func _build_boat() -> void:
	var boat := FacetBuilder.new(shape_seed)
	boat.side_color = WOOD
	boat.top_color = WOOD.lightened(0.15)
	var bottom: Array[Vector3] = [Vector3(-0.5, 0, 1.9), Vector3(0.5, 0, 1.9), Vector3(0.6, 0, -0.6), Vector3(0, 0.15, -2.2), Vector3(-0.6, 0, -0.6)]
	var rim: Array[Vector3] = [Vector3(-0.8, 0.85, 2.2), Vector3(0.8, 0.85, 2.2), Vector3(1.05, 0.85, -0.6), Vector3(0, 1.2, -3.0), Vector3(-1.05, 0.85, -0.6)]
	for i in 5:
		var j := (i + 1) % 5
		var out := (rim[i] + rim[j]) * Vector3(1, 0, 1)
		boat.quad(bottom[i], bottom[j], rim[j], rim[i], out)
		boat.quad(bottom[i] * 0.93 + Vector3.UP * 0.05, bottom[j] * 0.93 + Vector3.UP * 0.05, rim[j] * 0.93 + Vector3.UP * 0.06, rim[i] * 0.93 + Vector3.UP * 0.06, -out)
	for i in range(1, 4):
		boat.tri(bottom[0] + Vector3.UP * 0.1, bottom[i] + Vector3.UP * 0.1, bottom[i + 1] + Vector3.UP * 0.1, Vector3.UP)
	boat.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0.5)), Vector3(1.7, 0.08, 0.4))
	var part := _part("Boat")
	boat.commit(part)
	part.position = Vector3(3.0, surface(3.0, 0.5) + 0.1, 0.5)
	part.rotation = Vector3(0.05, 0.25, 0.06)


## The old lift: the first stretch has come down, the next ones still hang. The last
## tower stands across the ravine.
func _build_lift() -> void:
	var lift := FacetBuilder.new(shape_seed)
	var stops: Array[Vector3] = [on(LIFT_FOOT), on(FIRST_STOP), on(SECOND_STOP), on(LATER_STOP)]
	var facing: Array[Basis] = []
	for i in stops.size():
		var along := (stops[mini(i + 1, 3)] - stops[maxi(i - 1, 0)]) * Vector3(1, 0, 1)
		facing.append(Basis.looking_at(along.normalized()))
		lift.side_color = WOOD
		lift.top_color = WOOD.lightened(0.1)
		for side: float in [-2.6, 2.6]:
			lift.box(Transform3D(facing[i], stops[i] + facing[i] * Vector3(side, 4.0, 0)), Vector3(0.8, 11.0, 0.8))
		lift.box(Transform3D(facing[i], stops[i] + Vector3.UP * 9.2), Vector3(7.2, 0.8, 1.0))
		lift.box(Transform3D(facing[i], stops[i] + Vector3.UP * 0.15), Vector3(9.0, 0.5, 9.0))
	# The platform where it came down, on the grass before the first plateau.
	var fallen := on(LIFT_FOOT + Vector2(-13, -15), 1.0)
	lift.box(Transform3D(Basis.from_euler(Vector3(0.35, 0.5, 0.3)), fallen), Vector3(6.0, 0.5, 7.0))
	lift.side_color = IRON
	lift.top_color = IRON
	for stop in stops:
		lift.box(Transform3D(Basis.IDENTITY, stop + Vector3.UP * 7.8), Vector3(0.5, 2.0, 2.0))
	_cable(lift, stops[1] + Vector3.UP * 8.6, stops[2] + Vector3.UP * 8.6, 2.5)
	_cable(lift, stops[2] + Vector3.UP * 8.6, stops[3] + Vector3.UP * 8.6, 4.0)
	# The snapped end hangs down the wall from the first stop.
	var end := Vector3(108.0, 26.0, -58)
	_cable(lift, stops[1] + Vector3.UP * 8.6, Vector3(122.0, 63.2, -61), 0.3)
	_cable(lift, Vector3(122.0, 63.2, -61), end, 0.0)
	_cable(lift, stops[0] + Vector3.UP * 8.6, fallen + Vector3.UP * 0.6, 1.5)
	_later_gate(lift)
	for bridge in BRIDGES:
		# From the ledge that ends or starts here on one side to that on the other.
		var ends: Array[Vector3] = []
		for wall: float in [NEAR, FAR]:
			var side := _ravine_side(bridge, wall)
			for i in LEDGES.size():
				for k: int in [2, LEDGE_STEPS + 2]:
					if LEDGES[i][0] == wall and is_equal_approx(LEDGES[i][1 if k == 2 else 2], bridge):
						ends.append(ledges[i][k] - Vector3(side.x * 2.0, 0.15, side.y * 2.0))
		_bridge(lift, ends[0], ends[1])
	# From the second stop over to the later one.
	var near_rim := ravine_at(0.70) + _ravine_side(0.70, NEAR) * 24.0
	var far_rim := ravine_at(0.70) + _ravine_side(0.70, FAR) * 23.0
	_bridge(lift, Vector3(near_rim.x, 104.9, near_rim.y), Vector3(far_rim.x, 117.9, far_rim.y))
	lift.commit(_part("Lift"))


## Planks and rope, hanging a little, with a lantern at each end.
func _bridge(lift: FacetBuilder, from: Vector3, to: Vector3) -> void:
	var flat := ((to - from) * Vector3(1, 0, 1)).normalized()
	var side := flat.cross(Vector3.UP)
	var before := from
	var pieces := ceili(from.distance_to(to) / 1.6)
	for i in range(1, pieces + 1):
		var t := float(i) / pieces
		var p := from.lerp(to, t) + Vector3.DOWN * 5.0 * t * (1.0 - t)
		var turned := Transform3D(Basis.looking_at(p - before), (p + before) / 2.0)
		lift.side_color = WOOD * _rng.randf_range(0.85, 1.1)
		lift.top_color = lift.side_color.lightened(0.12)
		lift.box(turned, Vector3(3.4, 0.25, p.distance_to(before) - 0.12))
		lift.side_color = IRON
		lift.top_color = IRON
		for s: float in [-1.7, 1.7]:
			lift.box(turned.translated(side * s + Vector3.UP * 1.1), Vector3(0.14, 0.14, p.distance_to(before)))
			if i % 3 == 0:
				lift.box(Transform3D(Basis.IDENTITY, p + side * s + Vector3.UP * 0.5), Vector3(0.12, 1.2, 0.12))
		before = p
	for end: Vector3 in [from, to]:
		for s: float in [-1.8, 1.8]:
			lift.side_color = WOOD
			lift.top_color = WOOD
			lift.box(Transform3D(Basis.IDENTITY, end + side * s + Vector3.UP), Vector3(0.35, 2.6, 0.35))
			lift.side_color = Color(1.0, 0.72, 0.30)
			lift.top_color = lift.side_color
			lift.box(Transform3D(Basis.IDENTITY, end + side * s + Vector3.UP * 2.6), Vector3.ONE * 0.6)


## A dwarven gate on the far ledge: something to wonder about for later.
func _later_gate(lift: FacetBuilder) -> void:
	var foot := Vector3(257, 118, -102)
	lift.side_color = MOUNTAIN_ROCK.darkened(0.25)
	lift.top_color = SNOW
	lift.box(Transform3D(Basis.IDENTITY, foot + Vector3(3, 8, 0)), Vector3(9, 18, 20))
	lift.box(Transform3D(Basis.IDENTITY, foot + Vector3(1, 18, 0)), Vector3(13, 3, 24))
	for z: float in [-7.5, 7.5]:
		lift.box(Transform3D(Basis.IDENTITY, foot + Vector3(-2.5, 8, z)), Vector3(3, 18, 3))
	lift.side_color = Color(1.0, 0.72, 0.30)
	for z: float in [-4.0, 4.0]:
		lift.box(Transform3D(Basis.IDENTITY, foot + Vector3(-1.5, 11, z)), Vector3(0.6, 3.5, 1.4))
	lift.box(Transform3D(Basis.IDENTITY, foot + Vector3(-1.5, 3.4, 0)), Vector3(0.6, 7, 4))


## Zigzag lines on the rock, at the climbing walls.
func _build_climbs() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for climb in CLIMBS:
		var faces := Vector3(climb.faces.x, 0, climb.faces.y).normalized()
		var side := Vector3.UP.cross(faces)
		# From whatever ground lies in front of the wall.
		var low := Vector2(climb.at) + Vector2(faces.x, faces.z) * 17.0
		var bottom := surface(low.x, low.y)
		var tall: float = climb.to - bottom
		var turns := maxi(roundi(tall / 5.0), 2)
		var before := Vector3.INF
		for i in turns * 5 + 1:
			var t := i / 5.0
			var swing := pingpong(t, 1.0) * 2.0 - 1.0
			var y := lerpf(bottom + 1.0, climb.to - 0.4, t / turns)
			var from := Vector3(climb.at.x, y, climb.at.y) + side * swing * minf(tall * 0.22, 6.0) + faces * 24.0
			var hit := _rock_faces.intersect_ray(from, -faces)
			if hit.is_empty():
				hit = _ground_faces.intersect_ray(from, -faces)
			if hit.is_empty():
				before = Vector3.INF
				continue
			var p: Vector3 = hit.position + faces * 0.35
			if before != Vector3.INF:
				var wide := (p - before).cross(faces).normalized() * 0.55
				for corner: Vector3 in [before - wide, before + wide, p + wide, before - wide, p + wide, p - wide]:
					tool.add_vertex(corner)
			before = p
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(1.0, 0.80, 0.16)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := _mesh_part("Climbs")
	part.mesh = tool.commit()
	part.material_override = paint


func _queue() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


func _set_shape_seed(v: int) -> void:
	shape_seed = v
	_queue()


func _set_roughness(v: float) -> void:
	roughness = v
	_queue()


func _set_river_width(v: float) -> void:
	river_width = v
	_queue()


func _set_upper_bends(v: PackedVector2Array) -> void:
	upper_bends = v
	_queue()


func _set_lower_bends(v: PackedVector2Array) -> void:
	lower_bends = v
	_queue()


func _set_forest_spacing(v: float) -> void:
	forest_spacing = v
	_queue()


func _set_groves(v: PackedVector3Array) -> void:
	groves = v
	_queue()
