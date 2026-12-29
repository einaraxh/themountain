class_name BasinPlan
extends RefCounted
## Act 1 on the map: where everything lies and how high the ground is. North (-Z) is
## inland, east (+X) is where the mountain begins, and the middle of the beach is at the
## origin. Metres. Move a point here and rock, grass, paths and trees follow.

const BLUFF_TOP := 20.0
const LOW := 11.0
const MIDDLE := 21.0
const HIGH := 31.0

## Rock with a flat top. `outline` goes round it. Only the first `walls` sides are built
## as cliffs (all of them if left out); the rest are never seen. `climb` are the places
## where the wall is pale and smooth and can be climbed: X, Z and how far it reaches.
## `dry` is how far the grass has turned from green to autumn and bare stone, 0 to 1.
const BLOCKS: Array[Dictionary] = [
	{"name": "Bluff", "top": BLUFF_TOP, "dry": 0.12, "walls": 30, "outline": [
		Vector2(-140, 84), Vector2(-122, 62), Vector2(-112, 40), Vector2(-103, 16), Vector2(-98, -8), Vector2(-102, -30), Vector2(-93, -50),
		Vector2(-82, -66), Vector2(-71, -77), Vector2(-66, -83), Vector2(-60, -83.5), Vector2(-54, -87), Vector2(-42, -94), Vector2(-31, -96),
		Vector2(-30, -97), Vector2(-30, -124), Vector2(-12, -124), Vector2(-12, -97), Vector2(-11, -96), Vector2(0, -99), Vector2(9, -101), Vector2(22, -101), Vector2(34, -99.5),
		Vector2(45, -95), Vector2(52, -99), Vector2(55, -112), Vector2(63, -130), Vector2(78, -150), Vector2(84, -176), Vector2(96, -200), Vector2(120, -230),
		Vector2(130, -300), Vector2(-60, -330), Vector2(-300, -260), Vector2(-330, -60), Vector2(-300, 84)],
		"climb": [Vector3(36, -99, 5.5)]},
	{"name": "FirstStep", "top": 8.6, "dry": 0.05, "outline": [Vector2(7, -103), Vector2(5, -95), Vector2(11, -91.5), Vector2(20, -90.5), Vector2(29, -92), Vector2(32, -103)],
		"climb": [Vector3(15, -91, 6.0)]},
	{"name": "SecondStep", "top": 14.4, "dry": 0.1, "outline": [Vector2(26, -103), Vector2(25.5, -92.5), Vector2(32, -87.5), Vector2(41, -87), Vector2(46, -92), Vector2(46, -103)],
		"climb": [Vector3(25.5, -96, 5.0)]},
	# The terraces, up along the foot of the mountain.
	{"name": "T1", "top": LOW, "dry": 0.35, "outline": [Vector2(50, -61), Vector2(60, -65), Vector2(70, -61), Vector2(74, -50), Vector2(74.5, -40), Vector2(68, -33.5), Vector2(56, -34), Vector2(48, -42), Vector2(46, -53)],
		"climb": []},
	{"name": "T2", "top": LOW, "dry": 0.5, "outline": [Vector2(83, -62), Vector2(95, -70), Vector2(108, -68), Vector2(116, -50), Vector2(112, -36), Vector2(100, -29), Vector2(88, -33), Vector2(83, -44)],
		"climb": []},
	{"name": "T3", "top": MIDDLE, "dry": 0.72, "outline": [Vector2(107, -66), Vector2(124, -76), Vector2(142, -68), Vector2(146, -42), Vector2(140, -25), Vector2(126, -22.5), Vector2(114, -22.5), Vector2(107.5, -32), Vector2(105, -47)],
		"climb": [Vector3(105.5, -48, 7.5)]},
	{"name": "T4", "top": MIDDLE, "dry": 0.82, "outline": [Vector2(106, -11), Vector2(115, -13.5), Vector2(127, -13.5), Vector2(136, -12), Vector2(148, 2), Vector2(142, 20), Vector2(126, 26), Vector2(109, 18), Vector2(102, 4)],
		"climb": []},
	{"name": "T5", "top": HIGH, "dry": 1.0, "outline": [Vector2(139, -12), Vector2(152, -20), Vector2(182, -26), Vector2(190, 24), Vector2(170, 36), Vector2(150, 32), Vector2(139, 20), Vector2(136, 4)],
		"climb": []},
	# Side platforms, for whoever looks up: something to find on top of each.
	{"name": "Needle", "top": 9.4, "dry": 0.2, "outline": [Vector2(26, -20), Vector2(32, -23), Vector2(37, -19), Vector2(36, -12), Vector2(29, -11), Vector2(25, -14)],
		"climb": [Vector3(26, -16, 5.5)]},
	{"name": "Perch", "top": 14.6, "dry": 0.6, "outline": [Vector2(95, -70.5), Vector2(99, -78), Vector2(107, -78), Vector2(109, -69), Vector2(103, -64), Vector2(97, -65)],
		"climb": [Vector3(100, -64.3, 5.0)]},
	{"name": "Lookout", "top": 25.8, "dry": 0.8, "outline": [Vector2(124, -61), Vector2(129, -66), Vector2(138, -65), Vector2(140, -56), Vector2(133, -51), Vector2(126, -53)],
		"climb": [Vector3(125, -56, 5.0)]},
	{"name": "WestStep", "top": 8.0, "dry": 0.0, "outline": [Vector2(-104, 14), Vector2(-94, 17), Vector2(-89, 11), Vector2(-90, 2), Vector2(-96, -3), Vector2(-104, -2)],
		"climb": [Vector3(-89, 7, 5.0)]},
	# The mountain itself starts here. Nobody gets up it, for now.
	{"name": "Foot1", "top": 52.0, "dry": 1.0, "walls": 10, "outline": [Vector2(186, 60), Vector2(176, 34), Vector2(172, 8), Vector2(168, -14), Vector2(158, -26), Vector2(147, -44), Vector2(144, -70), Vector2(124, -94), Vector2(94, -120), Vector2(92, -165), Vector2(112, -245), Vector2(260, -250), Vector2(280, 60)]},
	{"name": "Foot2", "top": 88.0, "dry": 1.0, "walls": 6, "outline": [Vector2(214, 80), Vector2(200, 30), Vector2(190, -20), Vector2(172, -60), Vector2(156, -110), Vector2(140, -190), Vector2(330, -220), Vector2(330, 80)]},
]

## The clan's hall lies behind the gate: a hole in the bluff, with a roof of rock.
const HALL := Rect2(-30, -124, 18, 27)
const HALL_FLOOR := 3.6
const HALL_HIGH := 12.0

const POOL := Vector3(-60, -69, 11.5)
## Upper river, then the stream from the pool to the lake.
const RIVER: Array[Vector2] = [Vector2(130, -290), Vector2(80, -236), Vector2(46, -204), Vector2(16, -176), Vector2(-14, -158), Vector2(-42, -134), Vector2(-58, -108), Vector2(-63, -92), Vector2(-63, -80)]
const RIVER_WIDE := 9.0
const RIVER_LEVEL := 19.3
const STREAM: Array[Vector2] = [Vector2(-60, -68), Vector2(-53, -56), Vector2(-50, -42), Vector2(-56, -26), Vector2(-66, -12), Vector2(-60, 2), Vector2(-54, 18)]
const STREAM_WIDE := 6.5

## Trodden ground: it leads the eye, and the feet.
const PATHS: Array[Array] = [
	[Vector2(-8, -4), Vector2(-14, -20), Vector2(-20, -34), Vector2(-22, -48)],
	[Vector2(-18, -30), Vector2(2, -46), Vector2(22, -56), Vector2(37, -62)],
	[Vector2(-20, -60), Vector2(-21, -78), Vector2(-21, -98)],
	[Vector2(2, -46), Vector2(4, -66), Vector2(12, -80), Vector2(14, -89)],
	[Vector2(37, -4), Vector2(20, -10), Vector2(-8, -8)],
]
## The old way up onto the first terrace, winding along its wall: X, height, Z.
const RAMP: Array[Vector3] = [Vector3(34, 3.2, -66), Vector3(39, 4.0, -58), Vector3(41.5, 5.6, -48), Vector3(43, 7.0, -39), Vector3(50, 8.6, -30.5), Vector3(60, 10.0, -29), Vector3(66, 11.0, -31.5), Vector3(66, 11.05, -38)]
## The stairs from the fourth terrace to the lift.
const STAIRS: Array[Vector3] = [Vector3(114, 21.05, 0), Vector3(120, 21.15, -3), Vector3(125, 22.6, -5), Vector3(131, 27.0, -6.5), Vector3(136, 30.9, -7), Vector3(141, 31.1, -7), Vector3(146, 31.05, -6)]

const YARD := Vector2(-30, -50)
const YARD_WIDE := 24.0
const YARD_LEVEL := 3.4

const JETTY := Vector3(-12, 0.9, 6)
const LIFT_LOW := Vector3(13, 4.6, -33)
const LIFT_HIGH := Vector3(132.4, 31.2, 9)

static var _noise := _make_noise()


static func _make_noise() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.02
	return noise


static func noise(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z)


## Metres from the lake, below 0 out in it.
static func inland(x: float, z: float) -> float:
	return -z + 20.0 * minf(pow(x / 105.0, 2.0), 1.4) + 8.0 * noise(x * 1.5, 300.0) + 2.0


## The ground of the basin, under everything that stands on it.
static func ground(x: float, z: float) -> float:
	var here := Vector2(x, z)
	var from_lake := inland(x, z)
	if from_lake < 0.0:
		return maxf(from_lake * 0.11, -7.0)
	var y := minf(from_lake, 24.0) * 0.095 + maxf(from_lake - 24.0, 0.0) * 0.012
	y += noise(x * 2.2, z * 2.2) * 2.6 * smoothstep(20.0, 45.0, from_lake) + noise(x * 7.0, z * 7.0) * 0.4 * smoothstep(8.0, 20.0, from_lake)
	# Level where people have worked.
	y = lerpf(YARD_LEVEL, y, smoothstep(YARD_WIDE * 0.75, YARD_WIDE * 1.25, ((here - YARD) * Vector2(0.85, 1.0)).length()))
	y = lerpf(HALL_FLOOR, y, smoothstep(9.0, 20.0, here.distance_to(Vector2(-21, -97))))
	y = lerpf(HALL_FLOOR, y, smoothstep(0.0, 3.0, _outside(HALL, here)))
	y = lerpf(RAMP[0].y, y, smoothstep(4.0, 11.0, here.distance_to(Vector2(RAMP[0].x, RAMP[0].z))))
	y = lerpf(LIFT_LOW.y - 1.0, y, smoothstep(5.0, 11.0, here.distance_to(Vector2(LIFT_LOW.x, LIFT_LOW.z))))
	# Up towards every wall, so that the rock grows out of the ground.
	var stream := to_line(STREAM, here)
	var pool := here.distance_to(Vector2(POOL.x, POOL.y)) - POOL.z
	var wet := minf(stream - STREAM_WIDE * 0.5, pool)
	var bed := minf(y - 1.5, 1.2) if from_lake > 12.0 else y - 0.8
	if pool < 1.0:
		bed = 0.7
	return lerpf(bed, y, smoothstep(-2.0, 1.6, wet + noise(x * 9.0, z * 9.0)))


static func _outside(area: Rect2, p: Vector2) -> float:
	var off := (p - area.get_center()).abs() - area.size / 2.0
	return maxf(off.x, off.y)


## The top of a block. Level at its rim, uneven inside.
static func top_of(block: Dictionary, p: Vector2, from_rim: float) -> float:
	var y: float = block.top
	var rough := clampf((from_rim - 2.5) / 8.0, 0.0, 1.0)
	y += (noise(p.x * 3.0, p.y * 3.0) * 1.1 + 0.25) * rough
	if block.name == "Bluff":
		var river := to_line(RIVER, p)
		# Behind the river the land goes on upwards, under tall trees.
		if beyond_river(p):
			y += smoothstep(8.0, 120.0, river) * 26.0
		y = lerpf(BLUFF_TOP - 2.6, y, smoothstep(RIVER_WIDE * 0.32, RIVER_WIDE * 0.62, river))
	elif block.name.begins_with("Foot"):
		y += noise(p.x * 2.0, p.y * 2.0) * 9.0 * rough
	return y


static func beyond_river(p: Vector2) -> bool:
	var best := INF
	var side := false
	for i in RIVER.size() - 1:
		var near := Geometry2D.get_closest_point_to_segment(p, RIVER[i], RIVER[i + 1])
		if near.distance_to(p) < best:
			best = near.distance_to(p)
			side = (RIVER[i + 1] - RIVER[i]).cross(p - RIVER[i]) > 0.0
	return side and p.y < -40.0 or (p.x < -66.0 and p.y > -92.0)


static func to_line(line: Array, p: Vector2) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_squared_to(p))
	return sqrt(best)


static func to_path(p: Vector2) -> float:
	var best := INF
	for path in PATHS:
		best = minf(best, to_line(path, p))
	return best


## Rounds a line and puts a point every few metres.
static func smooth(points: Array, every: float) -> PackedVector3Array:
	var line := PackedVector3Array()
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var pieces := maxi(roundi(a.distance_to(b) / every), 1)
		for k in pieces:
			line.append(a.cubic_interpolate(b, points[i - 1] if i > 0 else a * 2.0 - b,
					points[i + 2] if i + 2 < points.size() else b * 2.0 - a, float(k) / pieces))
	line.append(points[-1])
	return line


static func smooth_flat(points: Array, every: float) -> PackedVector2Array:
	var high: Array = points.map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y))
	var line := PackedVector2Array()
	for p in smooth(high, every):
		line.append(Vector2(p.x, p.z))
	return line


## From green to straw, to rust, to bare stone.
static func grass(dry: float) -> Color:
	var tones: Array[Color] = [Color(0.36, 0.53, 0.20), Color(0.58, 0.60, 0.25), Color(0.76, 0.60, 0.28), Color(0.66, 0.42, 0.28), Color(0.60, 0.56, 0.56)]
	var at := clampf(dry, 0.0, 1.0) * (tones.size() - 1)
	var i := mini(floori(at), tones.size() - 2)
	return tones[i].lerp(tones[i + 1], at - i)
