@tool
class_name HighBasinLand
extends ModelLand
## The basin once more, roomier and taller. It rises in broad levels: beach, meadow (3 m),
## upper meadow (7.5), the plateau with the lift of act 1 in the middle (11) and the open
## sawmill inner left (15). Grass slopes lead from one to the next, with small cliffs
## between them, and the stream falls over each edge. Inner right a narrow cleft in the
## mountain with goblin building and the gate at its end. On the right a bluff of its own
## with a natural arch of rock, where the valley ends. Behind it a steep wall with small
## ledges goes up to a high valley inside the mountain, the place of act 2 with its lift.
## Buildings are plain blocks. North (-Z) is inland and the middle of the beach is at the
## origin. Sizes are in metres. The land is a list of flat-topped ROCKS standing on the
## meadows. Move a point or change a height and the rest follows.

@export var shape_seed := 7: set = _set_shape_seed
## How crumpled the rock is. 0 gives straight walls.
@export_range(0.0, 2.0) var roughness := 1.0: set = _set_roughness

## The model is cut off here.
const BOARD: Array[Vector2] = [Vector2(-215, -240), Vector2(-170, -285), Vector2(230, -285), Vector2(275, -240), Vector2(275, 50), Vector2(240, 85), Vector2(-175, 85), Vector2(-215, 45)]
const FLOOR := -16.0

const RIM := 34.0
const SHELF := 15.0
const MEADOW := 3.0
const UPPER := 7.5
const LIFT_ROCK := 11.0
const ENTRANCE := 17.5
const HIGH_VALLEY := 52.0

## "pale" are the smooth walls that hold pitons: a point on the edge above, and how wide
## as Z. No such wall is higher than 12 m. "lean" is how far a wall comes out for every
## metre down, and "rough" how crumpled it is.
const ROCKS: Array[Dictionary] = [
	# Low rocks on the beach.
	{"top": 8.0, "outline": [Vector2(-122, -26), Vector2(-104, -17), Vector2(-88, -20), Vector2(-92, -36), Vector2(-108, -42)]},
	{"top": 7.0, "outline": [Vector2(-46, -20), Vector2(-30, -18), Vector2(-22, -28), Vector2(-32, -38), Vector2(-46, -34)]},
	{"top": 9.0, "outline": [Vector2(26, -20), Vector2(46, -16), Vector2(57, -28), Vector2(44, -38), Vector2(28, -34)]},
	# Small cliffs: first where the meadow ends at the beach, then where the upper meadow
	# begins. At the back they run into the grass. The stream falls between them.
	{"top": 3.1, "outline": [Vector2(-90, -30), Vector2(-71, -27), Vector2(-71, -50), Vector2(-90, -50)]},
	{"top": 3.1, "outline": [Vector2(-61, -27), Vector2(-46, -30), Vector2(-46, -50), Vector2(-61, -50)]},
	{"top": UPPER, "outline": [Vector2(-136, -62), Vector2(-118, -50), Vector2(-90, -47), Vector2(-71.5, -51), Vector2(-72, -57), Vector2(-79.5, -65), Vector2(-82, -86), Vector2(-136, -86)]},
	{"top": UPPER, "outline": [Vector2(-61, -51), Vector2(-46, -48), Vector2(-34, -57), Vector2(-34, -86), Vector2(-70, -86), Vector2(-68, -65), Vector2(-61, -57)]},
	{"top": UPPER, "outline": [Vector2(46, -56), Vector2(54, -46), Vector2(72, -45), Vector2(84, -52), Vector2(84, -86), Vector2(46, -86)]},
	# The stage for the lift of act 1.
	{"top": LIFT_ROCK, "pale": Vector3(0, -56, 7), "outline": [Vector2(-22, -64), Vector2(-9, -56), Vector2(9, -56), Vector2(17, -67), Vector2(15, -84), Vector2(3, -92), Vector2(-14, -91), Vector2(-24, -80)]},
	# The bluff: two steps up, the rim on both sides of the river, and forest above it.
	{"top": 15.0, "pale": Vector3(29, -114, 10), "outline": [Vector2(43, -145), Vector2(43, -120), Vector2(35, -114), Vector2(21, -114), Vector2(14, -122), Vector2(14, -145)]},
	{"top": 25.0, "pale": Vector3(18, -128, 9), "outline": [Vector2(18, -150), Vector2(18, -121), Vector2(6, -117), Vector2(-4, -128), Vector2(-5, -150)]},
	{"top": RIM, "wall": Color(0.31, 0.32, 0.35), "lean": 0.02, "outline": [Vector2(-152, 85), Vector2(-150, 30), Vector2(-134, 0), Vector2(-128, -35), Vector2(-130, -70), Vector2(-119, -104), Vector2(-112, -132), Vector2(-102, -152), Vector2(-82, -160),
		Vector2(-82, -198), Vector2(-120, -176), Vector2(-160, -135), Vector2(-182, -80), Vector2(-180, 0), Vector2(-188, 85)]},
	{"top": RIM, "pale": Vector3(6, -139, 9), "outline": [Vector2(-70, -160), Vector2(-50, -162), Vector2(-30, -156), Vector2(-14, -150), Vector2(1, -139), Vector2(11, -139), Vector2(24, -137), Vector2(50, -138), Vector2(66, -130), Vector2(78, -120.3), Vector2(95.5, -139), Vector2(110, -156), Vector2(123.8, -175.7),
		Vector2(131, -190), Vector2(90, -199), Vector2(55, -192), Vector2(20, -200), Vector2(-20, -195), Vector2(-54, -199), Vector2(-70, -191)]},
	{"top": 44.0, "forest": true, "outline": [Vector2(-215, 85), Vector2(-188, 85), Vector2(-180, 0), Vector2(-182, -80), Vector2(-160, -135), Vector2(-120, -176), Vector2(-82, -198), Vector2(-66, -213), Vector2(-20, -209), Vector2(20, -214), Vector2(55, -206), Vector2(92, -213), Vector2(128, -204), Vector2(150, -290), Vector2(-215, -290)]},
	# The shelf with the sawmill, on both sides of its channel, and a ledge above it.
	{"top": SHELF, "outline": [Vector2(-101, -166), Vector2(-102, -128), Vector2(-97, -100), Vector2(-90, -86), Vector2(-80, -84), Vector2(-80, -166)]},
	{"top": SHELF, "outline": [Vector2(-72, -166), Vector2(-72, -84), Vector2(-48, -82), Vector2(-30, -90), Vector2(-24, -108), Vector2(-22, -150), Vector2(-30, -166)]},
	{"top": 31.0, "outline": [Vector2(-64, -168), Vector2(-63, -153), Vector2(-51, -153), Vector2(-49, -168)]},
	# The bluff at the foot of the mountain, and bare stone from the arch and inwards.
	{"top": ENTRANCE, "outline": [Vector2(70, -80), Vector2(66, -64), Vector2(64, -44), Vector2(70, -26), Vector2(82, -12), Vector2(100, -5), Vector2(124, -2), Vector2(124, -82)]},
	{"top": ENTRANCE + 0.05, "cover": "stone", "outline": [Vector2(86, -74), Vector2(81, -60), Vector2(80, -42), Vector2(84, -28), Vector2(94, -14), Vector2(122, -10), Vector2(122, -78)]},
	# The rock on both sides of the wall.
	{"top": 76.0, "lean": 0.05, "cover": "stone", "outline": [Vector2(99, -100), Vector2(98, -84), Vector2(105, -72), Vector2(114, -65), Vector2(134, -72), Vector2(160, -84), Vector2(190, -90), Vector2(190, -104)]},
	{"top": 62.0, "lean": 0.05, "outline": [Vector2(114, 1), Vector2(101, 7), Vector2(97, 20), Vector2(108, 36), Vector2(140, 44), Vector2(172, 44), Vector2(168, 22), Vector2(150, 12), Vector2(132, 3)]},
	# The high valley: open ground inside a ring of rock, with one gap towards the lake,
	# and a step up at the back.
	{"top": HIGH_VALLEY, "lean": 0.0, "rough": 0.0, "high": true, "outline": [Vector2(122, -70), Vector2(122, 8), Vector2(150, 18), Vector2(166, 24), Vector2(170, 46), Vector2(206, 48), Vector2(212, 30), Vector2(270, 30), Vector2(270, -104), Vector2(150, -104)]},
	{"top": HIGH_VALLEY + 5.0, "high": true, "outline": [Vector2(190, -100), Vector2(186, -70), Vector2(192, -40), Vector2(206, -18), Vector2(226, -8), Vector2(270, -8), Vector2(270, -100)]},
	# The right side and the end of the cleft, and the ledge along its left side.
	{"top": 56.0, "lean": 0.05, "cover": "stone", "outline": [Vector2(98, -104), Vector2(112.5, -125), Vector2(126, -144), Vector2(140.2, -164.3), Vector2(123.8, -175.7), Vector2(131, -189), Vector2(172, -186), Vector2(176, -96), Vector2(122, -96)]},
	{"top": 16.0, "pale": Vector3(109, -147.1, 7), "outline": [Vector2(74, -122), Vector2(82, -117), Vector2(99.4, -135.9), Vector2(114, -153), Vector2(108, -160), Vector2(92, -142)]},
	# The mountain. Only to look at.
	{"top": 112.0, "lean": 0.12, "cover": "stone", "outline": [Vector2(162, -165), Vector2(160, -120), Vector2(170, -100), Vector2(200, -102), Vector2(236, -96), Vector2(290, -90), Vector2(290, -178), Vector2(170, -184)]},
	{"top": 88.0, "lean": 0.10, "cover": "stone", "outline": [Vector2(212, 36), Vector2(208, 58), Vector2(218, 90), Vector2(290, 90), Vector2(290, 12), Vector2(236, 18)]},
	{"top": 112.0, "lean": 0.12, "cover": "stone", "outline": [Vector2(138, -209), Vector2(180, -202), Vector2(290, -200), Vector2(290, -290), Vector2(150, -290)]},
	{"top": 150.0, "lean": 0.16, "cover": "stone", "outline": [Vector2(250, 50), Vector2(246, 0), Vector2(248, -50), Vector2(236, -120), Vector2(240, -160), Vector2(290, -166), Vector2(290, 60)]},
	{"top": 205.0, "lean": 0.2, "cover": "snow", "outline": [Vector2(264, -10), Vector2(260, -60), Vector2(264, -120), Vector2(290, -130), Vector2(290, 10)]},
]

## From the gorge in the mountain to the edge above the sawmill, through the yard, and
## from there to the lake.
const RIVER: Array[Vector2] = [Vector2(276, -189), Vector2(170, -193), Vector2(128, -197), Vector2(90, -206), Vector2(55, -199), Vector2(20, -207), Vector2(-20, -202), Vector2(-56, -206), Vector2(-76, -192), Vector2(-76, -160)]
const RIVER_LEVEL := 32.4
const CHANNEL: Array[Vector2] = [Vector2(-76, -158), Vector2(-76, -84)]
const CHANNEL_LEVEL := 13.8
const STREAM: Array[Vector2] = [Vector2(-76, -80), Vector2(-74, -64), Vector2(-66, -50), Vector2(-66, -30), Vector2(-71, -8), Vector2(-64, 14)]
const STREAM_WIDE := 8.0
## Where the stream falls, as Z, and the level of the water above. The last runs into the lake.
const FALLS: Array[Vector2] = [Vector2(-51.5, 7.0), Vector2(-28.0, 2.6)]

## Ways up that can be walked with a load, with X, height and Z: round the back onto the
## plateau with the lift, from there on to the gate of the sawmill, from the upper meadow
## to the bluff with the arch and to the ledge in the cleft, and up the step in the high
## valley.
const STAGE_RAMP: Array[Vector3] = [Vector3(35, 7.4, -92), Vector3(27, 8.3, -98), Vector3(16, 9.8, -99), Vector3(7, 11.03, -94), Vector3(4, 11.05, -86)]
const MILL_RAMP: Array[Vector3] = [Vector3(-14, 11.05, -77), Vector3(-22, 11.3, -77), Vector3(-30, 12.8, -76), Vector3(-36.5, 14.2, -78), Vector3(-39.5, 15.06, -84), Vector3(-40, 15.08, -90)]
const ENTRANCE_RAMP: Array[Vector3] = [Vector3(47, 7.4, -94), Vector3(57, 9.2, -94), Vector3(66, 12.2, -92), Vector3(73, 15.4, -88.5), Vector3(76, 17.54, -82.5), Vector3(76.5, 17.56, -76), Vector3(76, 17.56, -69)]
const STEP_RAMP: Array[Vector3] = [Vector3(163, 52.04, -46), Vector3(171, 53.0, -51), Vector3(179, 54.9, -55), Vector3(187, 57.04, -57), Vector3(194, 57.06, -57)]
const CLEFT_RAMP: Array[Vector3] = [Vector3(47, 7.4, -122), Vector3(55, 9.0, -124), Vector3(63, 11.4, -122.5), Vector3(71, 14.0, -118.5), Vector3(78, 16.05, -119.5), Vector3(82, 16.05, -122)]

## The wall up to the lift of act 2. It faces the valley, and is told as Z along it and the
## height. FACE is where it begins and ends as Z, LEDGES the ledges on it: Z of the middle,
## height, half the width, and how far it sticks out. LINES are the pale lanes between them
## that hold pitons, from and to. The last two are the short, steep way.
const FACE := Vector2(-70, 6)
const FACE_FOOT := 113.0
const FACE_TOP := HIGH_VALLEY
const LEDGES: Array[Vector4] = [Vector4(-49, 24.5, 4.2, 4.2), Vector4(-32, 32.0, 3.0, 3.2), Vector4(-11, 38.0, 8.5, 7.5), Vector4(-27, 46.0, 3.2, 3.4), Vector4(-57, 38.5, 2.0, 2.8)]
const LINES: Array[Array] = [
	[Vector2(-47, 17.0), Vector2(-49, 24.5)], [Vector2(-47, 25.0), Vector2(-33, 32.0)], [Vector2(-31, 32.0), Vector2(-17, 38.0)],
	[Vector2(-16, 38.0), Vector2(-26, 46.0)], [Vector2(-28, 46.0), Vector2(-39, 52.5)],
	[Vector2(-51, 25.0), Vector2(-57, 38.5)], [Vector2(-57, 39.0), Vector2(-51, 52.5)],
]
const LANE := 2.4
## The arch over the way in, from one foot to the other, and how thick it is.
const ARCH: Array[Vector3] = [Vector3(87, 13, -30), Vector3(86, 23, -32), Vector3(84.5, 31, -37), Vector3(84, 36, -45), Vector3(85.5, 37.5, -54), Vector3(89, 35, -63), Vector3(96, 30, -72), Vector3(103, 24, -78)]
const ARCH_THICK: Array[float] = [6.0, 4.9, 4.2, 3.5, 3.3, 4.2, 5.6, 7.0]


## Reach of a nest: within it the spiders come for you.
const NEST_REACH := 19.0
const NESTS: Array[Vector3] = [Vector3(-50, 15, -104), Vector3(-29.5, 18.5, -117), Vector3(-58, 17.5, -127), Vector3(-90, 21, -132), Vector3(-30, 22.5, -146), Vector3(-42, 29, -158.5)]
const BONUS := Vector2(-116, -62)
## Within reach of the first three.
const HOT_SPOT := Vector2(-46, -116)
## The plans of the sawmill have their own origin, with the yard at 12 m.
const MILL := Vector3(-114, SHELF - YARD, 0)
const YARD := 12.0

## The lifts of act 1 and act 2.
const LIFT_FOOT := Vector2(-4, -74)
const LIFT_TOP := Vector2(142, -28)

## The middle of the cleft, from its mouth to the gate.
const CLEFT: Array[Vector2] = [Vector2(88, -112), Vector2(104, -132), Vector2(118, -150), Vector2(132, -170)]

const WAY: Array[Vector2] = [Vector2(0, -6), Vector2(-3, -34), Vector2(14, -46), Vector2(30, -62), Vector2(36, -82), Vector2(35, -92), Vector2(27, -98), Vector2(16, -99), Vector2(7, -94), Vector2(2, -84), Vector2(-14, -78), Vector2(-30, -76), Vector2(-39.5, -84), Vector2(-40, -96), Vector2(-46, -114),
	Vector2(-40, -98), Vector2(-39.5, -84), Vector2(-30, -76), Vector2(-14, -78), Vector2(2, -84), Vector2(7, -94), Vector2(16, -99), Vector2(35, -96), Vector2(66, -102), Vector2(84, -108), Vector2(62, -102), Vector2(50, -96), Vector2(57, -94), Vector2(66, -92), Vector2(73.5, -87), Vector2(76.5, -78), Vector2(74, -64), Vector2(78, -54), Vector2(92, -48), Vector2(107, -47)]
## And above the wall.
const WAY_ON_TOP: Array[Vector2] = [Vector2(121, -39), Vector2(126, -36), Vector2(141, -31), Vector2(163, -46), Vector2(179, -55), Vector2(192, -57), Vector2(212, -48)]
## Trodden ground in the meadows.
const TRAILS: Array[Array] = [
	[Vector2(0, -12), Vector2(-3, -34), Vector2(14, -46), Vector2(30, -62), Vector2(36, -82), Vector2(35, -94)],
	[Vector2(35, -96), Vector2(66, -102), Vector2(88, -112), Vector2(104, -132), Vector2(132, -170)],
	[Vector2(34, -95), Vector2(52, -94)],
]

const GRASS := Color(0.36, 0.55, 0.25)
const FOREST_FLOOR := Color(0.25, 0.41, 0.22)
## Up in the high valley.
const HEATH := Color(0.50, 0.55, 0.28)
const SAND := Color(0.76, 0.69, 0.52)
const LAKE_BED := Color(0.38, 0.45, 0.42)
const EARTH := Color(0.52, 0.43, 0.30)
const ROCK := Color(0.44, 0.44, 0.43)
const PALE := Color(0.76, 0.74, 0.67)
const SNOW := Color(0.92, 0.94, 0.96)
const CUT := Color(0.30, 0.25, 0.23)
const TIMBER := Color(0.46, 0.33, 0.22)
const MASONRY := Color(0.58, 0.55, 0.50)
const DARK := Color(0.10, 0.10, 0.12)
const NEST := Color(0.80, 0.22, 0.38)
const GOBLIN := Color(0.44, 0.24, 0.16)
const BONE := Color(0.82, 0.76, 0.62)

var _queued := false
var _faces := TriangleMesh.new()
var _ground_faces := TriangleMesh.new()
var _stream := PackedVector3Array()
## Added to whatever is being built.
var _origin := Vector3.ZERO


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_queued = false
	_noise.seed = shape_seed
	_noise.frequency = 0.02
	_rng.seed = shape_seed
	_plan_stream()

	var ground := FacetBuilder.new(shape_seed)
	_build_meadow(ground)
	_ground_faces.create_from_faces(ground._verts)
	var rock := FacetBuilder.new(shape_seed)
	for block in _rocks():
		_rock(rock, block)
	_beds(rock)
	_ramp(rock, STAGE_RAMP, 6.0, 0.0)
	_ramp(rock, MILL_RAMP, 6.0, 0.0)
	_ramp(rock, CLEFT_RAMP, 4.5, 0.0)
	_ramp(rock, ENTRANCE_RAMP, 6.0, 0.0)
	_ramp(rock, STEP_RAMP, 7.0, HIGH_VALLEY - 1.0)
	_face(rock)
	_arch(rock)
	var build := FacetBuilder.new(shape_seed)
	_sawmill(build)
	_cleft(build)
	_other_buildings(build)
	_find_faces([ground, rock, build])
	_lift(build)
	_boat(build)
	# Boulders in the high valley: X, Z and size.
	for stone: Vector3 in [Vector3(158, 0, 3.0), Vector3(163, 3, 1.8), Vector3(182, -26, 2.4), Vector3(154, -66, 2.6), Vector3(206, -70, 3.2), Vector3(212, -66, 1.8), Vector3(178, 34, 2.0), Vector3(198, 38, 2.6)]:
		_lump(build, on(Vector2(stone.x, stone.y), stone.z * 0.5), Vector3(stone.z, stone.z, stone.z * 1.2), ROCK.lightened(0.06))
	_find_faces([ground, rock, build])
	ground.commit(_part("Ground"))
	rock.commit(_part("Rock"))
	build.commit(_part("Buildings"))
	_build_water()
	_build_trees()
	_build_marks()


## Level between its falls, and nearly upright where it falls.
func _plan_stream() -> void:
	_stream.clear()
	for p in _smooth(PackedVector2Array(STREAM), 5.0):
		var level := _stream_level(p)
		if not _stream.is_empty() and level < _stream[-1].y - 0.6:
			var before := _stream[-1]
			var way := (Vector3(p.x, before.y, p.y) - before).normalized()
			var edge := before.lerp(Vector3(p.x, before.y, p.y), 0.5)
			_stream.append(edge)
			_stream.append(Vector3(edge.x + way.x, level, edge.z + way.z))
		_stream.append(Vector3(p.x, level, p.y))


func _stream_level(p: Vector2) -> float:
	for fall in FALLS:
		if p.y < fall.x:
			return fall.y
	return maxf(minf(1.0, _meadow(p.x, p.y) - 0.4), -0.05)


func _find_faces(from: Array[FacetBuilder]) -> void:
	var all := PackedVector3Array()
	for builder in from:
		all.append_array(builder._verts)
	_faces.create_from_faces(all)


# --- What the viewer asks for -------------------------------------------------------

func surface(x: float, z: float) -> float:
	return _from_above(_faces, x, z)


func river_depth(p: Vector3) -> float:
	var here := Vector2(p.x, p.z)
	if _to_line(RIVER, here) < 7.0 and p.y > 28.0 and p.y < RIVER_LEVEL:
		return RIVER_LEVEL - p.y
	return 0.0


func places() -> Dictionary:
	return {
		"Beach": on(Vector2(0, -6), 5.0),
		"A1L": on(LIFT_FOOT, 18.0),
		"Sawmill": Vector3(-46, 36, -128),
		"Waterfall": Vector3(-88, 40, -160),
		"Forest": Vector3(-20, 70, -235),
		"Unclimbable wall": Vector3(-142, 38, 30),
		"Bonus\n(undecided)": on(BONUS, 8.0),
		"Goblins": Vector3(98, 26, -122),
		"Gate": Vector3(134, 42, -172),
		"Into the mountain": Vector3(84, 45, -46),
		"Halfway ledge": Vector3(108, 43, -8),
		"A2L": on(LIFT_TOP, 17.0),
		"High valley": Vector3(192, 62, -24),
	}


func about() -> String:
	return "Levels: beach, meadow 3 m, upper meadow 7.5, A1L 11, sawmill 15,\nentrance to the mountain 17.5. The high valley with A2L is at 52 m.\nPale rock can be climbed, dark rock cannot.\nWhite dots: the way through.   Red: nests, and how far they reach."


# --- Ground --------------------------------------------------------------------------

func _inland(x: float, z: float) -> float:
	return -z + 22.0 * minf(pow(x / 130.0, 2.0), 1.3) + 7.0 * _noise.get_noise_2d(x * 1.3, 40.0)


func _meadow(x: float, z: float) -> float:
	var inland := _inland(x, z)
	if inland < 0.0:
		return maxf(inland * 0.12, -8.0)
	var y := smoothstep(0.0, 34.0, inland) * MEADOW
	# A long slope up to the upper meadow, which lies a little over the small cliffs.
	var up := smoothstep(-46.0, -76.0, z)
	return lerpf(y, UPPER, up) + (0.5 + 0.5 * _noise.get_noise_2d(x * 1.5, z * 1.5)) * smoothstep(-70.0, -90.0, z)


func _build_meadow(ground: FacetBuilder) -> void:
	var board := PackedVector2Array(BOARD)
	var points := PackedVector2Array()
	var rim := PackedVector2Array()
	for i in board.size():
		var a := board[i]
		var b := board[(i + 1) % board.size()]
		var pieces := ceili(a.distance_to(b) / 8.0)
		for k in pieces:
			rim.append(a.lerp(b, float(k) / pieces))
	points.append_array(rim)
	for i in _stream.size():
		var along := _stream[mini(i + 1, _stream.size() - 1)] - _stream[maxi(i - 1, 0)]
		var side := Vector2(-along.z, along.x).normalized() * STREAM_WIDE
		for share: float in [-0.62, -0.36, 0.36, 0.62]:
			points.append(Vector2(_stream[i].x, _stream[i].z) + side * share)
	var line: Array = []
	for p in _stream:
		line.append(Vector2(p.x, p.z))
	for x in range(-212, 275, 8):
		for z in range(-190, 85, 8):
			var p := Vector2(x, z) + Vector2(_rng.randf_range(-2, 2), _rng.randf_range(-2, 2))
			if Geometry2D.is_point_in_polygon(p, board) and Geometry2D.is_point_in_polygon(p + p.normalized() * 4.0, board) and _to_line(line, p) > STREAM_WIDE * 0.9:
				points.append(p)
	var corners := PackedVector3Array()
	for p in points:
		var y := _meadow(p.x, p.y)
		var near := _nearest_stream(p)
		if near.x < STREAM_WIDE * 0.45:
			y = near.y - 0.6
		corners.append(Vector3(p.x, y, p.y))
	var picks := Geometry2D.triangulate_delaunay(points)
	for i in range(0, picks.size(), 3):
		var a := corners[picks[i]]
		var b := corners[picks[i + 1]]
		var c := corners[picks[i + 2]]
		var middle := (a + b + c) / 3.0
		ground.top_color = GRASS
		if middle.y < -0.3:
			ground.top_color = LAKE_BED
		elif _inland(middle.x, middle.z) < 22.0:
			ground.top_color = SAND
		elif TRAILS.any(func(trail: Array) -> bool: return _to_line(trail, Vector2(middle.x, middle.z)) < 3.0):
			ground.top_color = EARTH
		ground.side_color = ground.top_color
		ground.tri(a, b, c, Vector3.UP)
	ground.side_color = CUT
	for i in rim.size():
		var a := corners[i]
		var b := corners[(i + 1) % rim.size()]
		ground.quad(a, b, Vector3(b.x, FLOOR, b.z), Vector3(a.x, FLOOR, a.z), a - Vector3(30, a.y, -100))


## Distance to the stream and the level of the water there.
func _nearest_stream(p: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	for point in _stream:
		var away := p.distance_to(Vector2(point.x, point.z))
		if away < best.x:
			best = Vector2(away, point.y)
	return best


func _to_line(line: Array, p: Vector2) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p))
	return best


# --- Rock ----------------------------------------------------------------------------

## For maps that change some of them.
func _rocks() -> Array[Dictionary]:
	return ROCKS


func _rock(rock: FacetBuilder, block: Dictionary) -> void:
	for outline in Geometry2D.intersect_polygons(PackedVector2Array(block.outline), PackedVector2Array(BOARD)):
		_rock_piece(rock, block, outline)


## A flat top with walls of large, crumpled facets under it.
func _rock_piece(rock: FacetBuilder, block: Dictionary, corners: PackedVector2Array) -> void:
	if Geometry2D.is_polygon_clockwise(corners):
		corners.reverse()
	var top: float = block.top
	var cover: String = block.get("cover", "grass")
	var lean: float = block.get("lean", 0.07)
	var rough: float = roughness * block.get("rough", 1.0)
	var pale: Vector3 = block.get("pale", Vector3(INF, INF, 0))
	# Pale walls get a corner at each side.
	var line := PackedVector2Array()
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		line.append(a)
		var on_wall := Geometry2D.get_closest_point_to_segment(Vector2(pale.x, pale.y), a, b)
		if pale.z > 0.0 and on_wall.distance_to(Vector2(pale.x, pale.y)) < 1.5 and a.distance_to(b) > pale.z:
			for side: float in [-0.5, 0.5]:
				line.append(on_wall + (b - a).normalized() * pale.z * side)
	var rim := PackedVector2Array()
	# What each piece of wall is: rock, pale, or where the model is cut.
	var kinds := PackedInt32Array()
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		if a.distance_to(b) < 0.3:
			continue
		var middle := (a + b) / 2.0
		var kind := 0
		if _to_line(BOARD + [BOARD[0]], middle) < 0.5:
			kind = 2
		elif pale.z > 0.0 and middle.distance_to(Vector2(pale.x, pale.y)) < 1.5:
			kind = 1
		var pieces := maxi(roundi(a.distance_to(b) / 9.0), 1) if kind == 0 else 1
		for k in pieces:
			var p := a.lerp(b, float(k) / pieces)
			if k > 0:
				p += (b - a).orthogonal().normalized() * _rng.randf_range(-1.0, 1.0) * rough
			rim.append(p)
			kinds.append(kind)
	var count := rim.size()
	var stone := ROCK.lerp(Color(0.40, 0.44, 0.52), smoothstep(50.0, 130.0, top))
	var levels := maxi(roundi(top / 11.0), 1)
	var above := PackedVector3Array()
	for p in rim:
		above.append(Vector3(p.x, top, p.y))
	for k in range(1, levels + 1):
		var down := (top - FLOOR) * k / levels
		var below := PackedVector3Array()
		for i in count:
			var out := (rim[(i + 1) % count] - rim[i - 1]).orthogonal().normalized()
			var p := rim[i]
			var y := top - down
			if kinds[i] == 2 or kinds[i - 1] == 2:
				pass
			elif kinds[i] == 1 or kinds[i - 1] == 1:
				p += out * down * 0.02
			else:
				p += out * (down * lean + _rng.randf_range(-0.8, 1.2) * rough)
				if k < levels:
					y += _rng.randf_range(-2.0, 2.0) * rough
			below.append(Vector3(p.x, y, p.y))
		for i in count:
			var next := (i + 1) % count
			rock.side_color = [block.get("wall", stone), PALE, CUT][kinds[i]]
			if cover == "snow" and above[i].y > 150.0:
				rock.side_color = SNOW
			rock.top_color = rock.side_color
			var way := (rim[next] - rim[i]).orthogonal()
			var outward := Vector3(way.x, 0.0, way.y)
			rock.tri(above[i], above[next], below[next], outward)
			rock.tri(above[i], below[next], below[i], outward)
		above = below
	match cover:
		"grass": rock.top_color = FOREST_FLOOR if block.has("forest") else HEATH if block.has("high") else GRASS
		"snow": rock.top_color = SNOW
		_: rock.top_color = stone.lightened(0.12)
	var picks := Geometry2D.triangulate_polygon(rim)
	for i in range(0, picks.size(), 3):
		var tri := PackedVector3Array()
		for j in 3:
			var p := rim[picks[i + j]]
			tri.append(Vector3(p.x, top, p.y))
		rock.tri(tri[0], tri[1], tri[2], Vector3.UP)


## What the river and the channel through the sawmill run on.
func _beds(rock: FacetBuilder) -> void:
	rock.side_color = ROCK
	rock.top_color = ROCK.darkened(0.2)
	for bed: Array in [[RIVER, RIVER_LEVEL - 1.8, 16.0], [CHANNEL, CHANNEL_LEVEL - 0.7, 9.5]]:
		var line: Array = bed[0]
		for i in line.size() - 1:
			var a := Vector3(line[i].x, bed[1], line[i].y)
			var b := Vector3(line[i + 1].x, bed[1], line[i + 1].y)
			var tall: float = bed[1] + 2.0
			rock.box(Transform3D(Basis.looking_at(b - a), (a + b) / 2.0 + Vector3.DOWN * tall / 2.0), Vector3(bed[2], tall, a.distance_to(b)))


## How far out the great wall stands (as X) at a place along it. Leans back a little, and
## bulges.
func _face_x(z: float, y: float) -> float:
	return FACE_FOOT + (y - ENTRANCE) * 0.09 + roughness * (_noise.get_noise_2d(z * 3.0, y * 3.0) * 2.8 + _noise.get_noise_2d(z * 11.0 + 200.0, y * 11.0) * 0.35)


## The great wall as a net of facets, pale along its lanes, with the ledges on it.
func _face(rock: FacetBuilder) -> void:
	var across := roundi((FACE.y - FACE.x) / 2.6)
	var up := 17
	var net: Array[PackedVector3Array] = []
	for k in up + 1:
		var row := PackedVector3Array()
		for i in across + 1:
			var z := lerpf(FACE.x, FACE.y, float(i) / across)
			var y := lerpf(8.0, FACE_TOP, float(k) / up)
			if i > 0 and i < across and k > 0 and k < up:
				z += _rng.randf_range(-0.7, 0.7) * roughness
				y += _rng.randf_range(-0.7, 0.7) * roughness
			row.append(Vector3(_face_x(z, y), y, z))
		net.append(row)
	for k in up:
		for i in across:
			for corners: Array in [[net[k][i], net[k][i + 1], net[k + 1][i + 1]], [net[k][i], net[k + 1][i + 1], net[k + 1][i]]]:
				var middle: Vector3 = (corners[0] + corners[1] + corners[2]) / 3.0
				rock.side_color = ROCK.darkened(0.06)
				for lane in LINES:
					if Geometry2D.get_closest_point_to_segment(Vector2(middle.z, middle.y), lane[0], lane[1]).distance_to(Vector2(middle.z, middle.y)) < LANE:
						rock.side_color = PALE
				rock.top_color = rock.side_color
				rock.tri(corners[0], corners[1], corners[2], Vector3.LEFT)
	# From its edge back to the shelf.
	rock.top_color = HEATH
	for i in across:
		var a := net[up][i]
		var b := net[up][i + 1]
		rock.quad(a, b, Vector3(122.0, FACE_TOP, b.z), Vector3(122.0, FACE_TOP, a.z), Vector3.UP)
	for ledge in LEDGES:
		_ledge(rock, ledge)


## A flat piece of rock that grows out of the wall and thins out below.
func _ledge(rock: FacetBuilder, ledge: Vector4) -> void:
	rock.side_color = ROCK.lightened(0.04)
	rock.top_color = GRASS if ledge.z > 4.0 else ROCK.lightened(0.2)
	var rim := PackedVector3Array()
	var under := PackedVector3Array()
	for i in 7:
		var t := i / 6.0 * 2.0 - 1.0
		var z := ledge.x + t * ledge.z
		var out := ledge.w * (1.0 - pow(absf(t), 3.0) * 0.55) + _rng.randf_range(-0.3, 0.3) * roughness
		rim.append(Vector3(_face_x(z, ledge.y) - out, ledge.y, z))
		under.append(Vector3(_face_x(z, ledge.y) - out * 0.75, ledge.y - 1.6, ledge.x + t * ledge.z * 0.9))
	var root := Vector3(FACE_FOOT + 4.0, ledge.y - ledge.w * 1.7 - 1.0, ledge.x)
	for i in 6:
		var inner := Vector3(FACE_FOOT + 7.0, 0, 0)
		rock.quad(rim[i], rim[i + 1], Vector3(inner.x, ledge.y, rim[i + 1].z), Vector3(inner.x, ledge.y, rim[i].z), Vector3.UP)
		rock.quad(rim[i], rim[i + 1], under[i + 1], under[i], Vector3.LEFT)
		rock.tri(under[i], under[i + 1], root, Vector3(-1, -1, 0))
	for i: int in [0, 6]:
		var side := Vector3(0, 0, -1.0 if i == 0 else 1.0)
		var back := Vector3(FACE_FOOT + 7.0, ledge.y, rim[i].z)
		rock.tri(rim[i], under[i], back, side)
		rock.tri(under[i], root, back, side)


## Rock that was left standing where the valley ends.
func _arch(rock: FacetBuilder) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in ARCH.size():
		var along := (ARCH[mini(i + 1, ARCH.size() - 1)] - ARCH[maxi(i - 1, 0)]).normalized()
		var out := along.cross(Vector3.RIGHT).normalized()
		var side := along.cross(out)
		var ring := PackedVector3Array()
		for k in 7:
			var angle := TAU * k / 7.0
			ring.append(ARCH[i] + (out * cos(angle) + side * sin(angle) * 0.85) * ARCH_THICK[i] * (1.0 + _rng.randf_range(-0.16, 0.16) * roughness))
		rings.append(ring)
	# Warmer than the rock around it, so that it shows from the beach.
	rock.side_color = Color(0.56, 0.50, 0.42)
	rock.top_color = rock.side_color
	for i in rings.size() - 1:
		var middle := (ARCH[i] + ARCH[i + 1]) / 2.0
		for k in 7:
			var next := (k + 1) % 7
			var outward := (rings[i][k] + rings[i + 1][next]) / 2.0 - middle
			rock.tri(rings[i][k], rings[i][next], rings[i + 1][next], outward)
			rock.tri(rings[i][k], rings[i + 1][next], rings[i + 1][k], outward)


## Solid down to `foot`, following a line.
func _ramp(rock: FacetBuilder, points: Array[Vector3], width: float, foot: float) -> void:
	var line := PackedVector3Array()
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		for k in 3:
			line.append(a.cubic_interpolate(b, points[i - 1] if i > 0 else a * 2.0 - b, points[i + 2] if i + 2 < points.size() else b * 2.0 - a, k / 3.0))
	line.append(points[-1])
	rock.side_color = ROCK
	rock.top_color = EARTH
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in line.size():
		var along := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var side := Vector3(-along.z, 0, along.x).normalized() * width / 2.0
		left.append(line[i] - side)
		right.append(line[i] + side)
	for i in line.size() - 1:
		rock.quad(left[i], left[i + 1], right[i + 1], right[i], Vector3.UP)
		for edge: PackedVector3Array in [left, right]:
			var out := edge[i] - line[i]
			rock.quad(edge[i], edge[i + 1], Vector3(edge[i + 1].x, foot, edge[i + 1].z), Vector3(edge[i].x, foot, edge[i].z), Vector3(out.x, 0, out.z))


# --- Buildings -----------------------------------------------------------------------

func _paint(build: FacetBuilder, color: Color) -> void:
	build.side_color = color
	build.top_color = color.lightened(0.12)


## A block between two corners.
func _block(build: FacetBuilder, a: Vector3, b: Vector3) -> void:
	build.box(Transform3D(Basis.IDENTITY, (a + b) / 2.0 + _origin), (b - a).abs())


## A straight piece with its top along the line from a to b.
func _beam(build: FacetBuilder, a: Vector3, b: Vector3, wide: float, thick: float) -> void:
	var turned := Basis.looking_at(b - a)
	build.box(Transform3D(turned, (a + b) / 2.0 - turned.y * thick / 2.0 + _origin), Vector3(wide, thick, a.distance_to(b)))


func _lump(build: FacetBuilder, middle: Vector3, size: Vector3, color: Color) -> void:
	_paint(build, color)
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 6.0)
		for up: float in [-1.0, 1.0]:
			var high_a := (a * 0.6 + Vector3.UP * up * 0.75) * size
			var high_b := (b * 0.6 + Vector3.UP * up * 0.75) * size
			build.quad(middle + a * size, middle + b * size, middle + high_b, middle + high_a, a + b + Vector3.UP * up * 0.5)
			build.tri(middle + high_a, middle + high_b, middle + Vector3.UP * up * size, Vector3.UP * up)


## Open to the sky: a walled yard with a saw floor, platforms and walkways above each other.
## From the ledge in the bluff it goes down all the way, over tower, loft and yard. The way
## round on top is walkway, shed, wall, arch, and a ramp down by the front wall.
func _sawmill(build: FacetBuilder) -> void:
	_origin = MILL
	var top := YARD + 6.0
	_paint(build, MASONRY)
	for wall: Array in [
			[Vector2(15.5, -152), Vector2(15, -128), Vector2(19.8, -101), Vector2(26, -88.7), Vector2(33, -87)],
			[Vector2(43, -87), Vector2(66, -85), Vector2(69.5, -86.4)],
			[Vector2(78.5, -90.4), Vector2(82, -92), Vector2(86.6, -106)],
			[Vector2(87.4, -114), Vector2(88.6, -149)]]:
		for i in wall.size() - 1:
			var a := Vector3(wall[i].x, top, wall[i].y)
			var b := Vector3(wall[i + 1].x, top, wall[i + 1].y)
			var along := (b - a).normalized() * 1.2
			_beam(build, a - along, b + along, 2.6, 6.5)
	# The arch over the channel, and the posts of the two gates.
	_block(build, Vector3(31, 14.4, -88.3), Vector3(45, top, -85.7))
	for post: Vector2 in [Vector2(69.5, -86.4), Vector2(78.5, -90.4), Vector2(86.6, -106), Vector2(87.4, -114)]:
		_block(build, Vector3(post.x - 1.9, YARD - 0.5, post.y - 1.9), Vector3(post.x + 1.9, top + 2.5, post.y + 1.9))

	# The saw floor, with what is left of its walls.
	var saw := YARD + 2.5
	_block(build, Vector3(48, YARD - 0.5, -149), Vector3(70, saw, -124))
	_block(build, Vector3(46.8, YARD - 0.5, -137), Vector3(48.4, 17, -124))
	_block(build, Vector3(46.8, YARD - 0.5, -152), Vector3(48.4, 21.5, -143.5))
	_paint(build, TIMBER)
	_beam(build, Vector3(62, YARD + 0.02, -116.5), Vector3(62, saw + 0.02, -124), 6.0, 0.4)
	_paint(build, TIMBER.lightened(0.15))
	_block(build, Vector3(52, saw, -135), Vector3(66, saw + 1.2, -132))
	_paint(build, DARK.lightened(0.3))
	for i in 3:
		build.box(Transform3D(Basis(Vector3.RIGHT, PI / 6.0 * i), Vector3(59, saw + 1.2, -133.5) + MILL), Vector3(0.3, 4.4, 4.4))

	# The tower, the loft and the walkway over to the shed. One goes down into the next.
	var tower := 25.0
	var loft := 19.5
	_paint(build, TIMBER)
	_beam(build, Vector3(57, 28.03, -153.5), Vector3(57, tower + 0.02, -147.5), 3.4, 0.4)
	_block(build, Vector3(51, tower - 0.5, -149), Vector3(61, tower, -143.5))
	_beam(build, Vector3(61, tower, -146.5), Vector3(74, loft, -146.5), 3.4, 0.4)
	_block(build, Vector3(74, loft - 0.5, -149), Vector3(87, loft, -137.5))
	_beam(build, Vector3(81, loft, -137.5), Vector3(81, YARD + 0.02, -120), 3.6, 0.4)
	_beam(build, Vector3(74, loft, -140), Vector3(46, top + 0.02, -140), 3.0, 0.4)
	_beam(build, Vector3(46, top + 0.02, -140), Vector3(31, top + 0.02, -140), 3.0, 0.4)
	for post: Vector3 in [Vector3(51.7, tower, -148.3), Vector3(60.3, tower, -148.3), Vector3(51.7, tower, -144.2), Vector3(60.3, tower, -144.2),
			Vector3(74.7, loft, -138.2), Vector3(86.3, loft, -138.2), Vector3(74.7, loft, -148.3), Vector3(66, loft - 0.6, -140), Vector3(54, loft - 1.2, -140), Vector3(43.5, top, -140)]:
		_block(build, Vector3(post.x - 0.5, YARD - 0.5, post.z - 0.5), Vector3(post.x + 0.5, post.y - 0.4, post.z + 0.5))
	# From the front wall down into the yard.
	_beam(build, Vector3(46, top + 0.02, -89.6), Vector3(62, YARD + 0.02, -89), 2.8, 0.4)
	_block(build, Vector3(43, top - 0.5, -91), Vector3(46, top + 0.02, -87))

	# The crane by the side gate, and logs to stand on.
	_block(build, Vector3(76.4, YARD, -99.6), Vector3(77.6, 25, -98.4))
	_beam(build, Vector3(74, 25.4, -98), Vector3(90, 27, -107), 1.0, 1.0)
	_paint(build, TIMBER.lightened(0.15))
	_block(build, Vector3(48, YARD, -103), Vector3(57, YARD + 1.6, -98))
	_block(build, Vector3(49.5, YARD + 1.6, -102.2), Vector3(55.5, YARD + 3.0, -98.8))

	# The shed across the channel, a low bridge, and the wheel.
	_paint(build, TIMBER)
	_block(build, Vector3(16, YARD - 0.5, -146), Vector3(31, top + 0.02, -122))
	_beam(build, Vector3(33, YARD + 0.04, -106), Vector3(43, YARD + 0.04, -106), 5.0, 0.5)
	_beam(build, Vector3(37, 15.2, -128), Vector3(49, 15.2, -128), 0.8, 0.8)
	for i in 8:
		var turned := Basis(Vector3.RIGHT, TAU * i / 8.0)
		build.box(Transform3D(turned, Vector3(38.5, 14.8, -128) + turned.y * 4.0 + MILL), Vector3(2.6, 0.4, 3.4))
		build.box(Transform3D(turned, Vector3(38.5, 14.8, -128) + turned.y * 2.0 + MILL), Vector3(0.5, 4.0, 0.5))
	# Spiders on the walls.
	for spider: Vector3 in [Vector3(86.0, 14.5, -124), Vector3(85.8, 16.6, -131), Vector3(48.8, 16.2, -130), Vector3(48.8, 19, -147), Vector3(60.8, 21, -144.2), Vector3(66, 26, -159.6), Vector3(79, 24, -154.5), Vector3(17, 15, -112), Vector3(66, 14, -86.8)]:
		_lump(build, spider + MILL, Vector3(0.9, 0.9, 0.9), DARK)
	_origin = Vector3.ZERO
	for nest in NESTS:
		_lump(build, nest + Vector3.UP * 0.8, Vector3(2.0, 2.2, 2.0), NEST)


## A place in the cleft: how far in, from 0 to 1, how far to the right of the middle, and
## the height. Looks inwards.
func _in_cleft(t: float, side: float, y: float) -> Transform3D:
	var at := t * (CLEFT.size() - 1)
	var i := mini(floori(at), CLEFT.size() - 2)
	var p := CLEFT[i].lerp(CLEFT[i + 1], at - i)
	var turned := Basis.looking_at(Vector3(CLEFT[i + 1].x - CLEFT[i].x, 0, CLEFT[i + 1].y - CLEFT[i].y))
	return Transform3D(turned, Vector3(p.x, y, p.y) + turned.x * side)


## Goblin building all over both walls, and the great gate of the clan behind it.
func _cleft(build: FacetBuilder) -> void:
	var gate := _in_cleft(1.0, 0.0, 0.0)
	_paint(build, MASONRY.darkened(0.12))
	for side: float in [-8.0, 8.0]:
		build.box(gate * Transform3D(Basis.IDENTITY, Vector3(side, 17, -0.5)), Vector3(4, 34, 5))
	build.box(gate * Transform3D(Basis.IDENTITY, Vector3(0, 32, -0.5)), Vector3(22, 5, 6))
	_paint(build, DARK)
	build.box(gate * Transform3D(Basis.IDENTITY, Vector3(0, 16, 0.3)), Vector3(13, 28, 2))
	_paint(build, DARK.lightened(0.25))
	build.box(gate * Transform3D(Basis.IDENTITY, Vector3(0, 16, 1.4)), Vector3(0.6, 27, 0.4))
	# Fences that leave a gap on one side and then on the other: how far in, from and to.
	for fence: Vector3 in [Vector3(0.05, -1, 13), Vector3(0.36, -5, 5), Vector3(0.62, 1.5, 11)]:
		var x := fence.y
		while x < fence.z:
			_paint(build, GOBLIN * _rng.randf_range(0.8, 1.15))
			var post := _in_cleft(fence.x, x, 8.5 + _rng.randf_range(0.0, 2.0))
			build.box(post * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.12, 0.12)), Vector3.ZERO), Vector3(1.3, 9, 0.8))
			x += 1.5
	# Huts and boards on the walls: how far in, side, height, and size.
	for hut: Array in [[0.12, 11.5, 13.0, Vector3(5, 4, 7)], [0.27, 11.0, 19.0, Vector3(5, 5, 8)], [0.45, 10.5, 12.5, Vector3(4, 4, 8)], [0.55, 10.0, 22.0, Vector3(5, 5, 6)], [0.74, 9.8, 15.0, Vector3(4, 5, 7)],
			[0.10, -11.5, 24.0, Vector3(5, 5, 7)], [0.33, -11.0, 26.0, Vector3(4, 4, 8)], [0.56, -10.5, 23.0, Vector3(5, 5, 7)], [0.80, -9.8, 13.0, Vector3(4, 4, 6)]]:
		_paint(build, GOBLIN * _rng.randf_range(0.85, 1.1))
		var place := _in_cleft(hut[0], hut[1], hut[2]) * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.1, 0.1)), Vector3.ZERO)
		build.box(place, hut[3])
		_paint(build, TIMBER)
		build.box(place.translated_local(Vector3(-signf(hut[1]) * 1.0, -hut[3].y / 2.0, 0)), Vector3(hut[3].x + 2.0, 0.5, hut[3].z + 1.5))
		_paint(build, BONE)
		build.box(place.translated_local(Vector3(-signf(hut[1]) * hut[3].x / 2.0, hut[3].y / 2.0 + 0.8, 0)), Vector3(0.4, 2.4, 0.4))
	# Gangways across, high up.
	_paint(build, TIMBER)
	for gangway: Vector2 in [Vector2(0.22, 20.0), Vector2(0.52, 23.5)]:
		build.box(_in_cleft(gangway.x, 0.0, gangway.y) * Transform3D(Basis(Vector3.BACK, 0.06), Vector3.ZERO), Vector3(24, 0.5, 2.6))
	# A heap of scrap in front of the gate.
	_lump(build, _in_cleft(0.86, 4.5, 7.9).origin, Vector3(3.0, 1.8, 2.6), DARK.lightened(0.35))
	_lump(build, _in_cleft(0.80, 5.5, 7.5).origin, Vector3(1.8, 1.2, 1.8), GOBLIN.darkened(0.2))


func _other_buildings(build: FacetBuilder) -> void:
	# The log that holds the river back.
	_paint(build, TIMBER)
	_beam(build, Vector3(-83.5, 35.6, -166), Vector3(-68.5, 35.6, -163), 3.0, 3.0)
	_beam(build, Vector3(-83, 34.4, -169), Vector3(-69, 34.4, -170), 2.0, 2.0)
	# Marks the spot for whatever comes there.
	_paint(build, BONE)
	_block(build, Vector3(BONUS.x - 3, 5, BONUS.y - 3), Vector3(BONUS.x + 3, 11, BONUS.y + 3))
	# An arm over each ledge, where a basket would hang.
	_paint(build, TIMBER)
	for ledge in LEDGES.slice(0, 4):
		var foot := Vector3(_face_x(ledge.x, ledge.y) - 0.8, ledge.y, ledge.x + ledge.z * 0.7)
		_block(build, foot + Vector3(-0.2, -0.3, -0.2), foot + Vector3(0.2, 3.6, 0.2))
		_beam(build, foot + Vector3(0.6, 3.4, 0), foot + Vector3(-ledge.w - 1.2, 3.8, 0), 0.35, 0.35)
		_block(build, foot + Vector3(-ledge.w - 1.1, -3.0, -0.06), foot + Vector3(-ledge.w - 1.0, 3.6, 0.06))
		_block(build, foot + Vector3(-ledge.w - 1.8, -4.4, -0.8), foot + Vector3(-ledge.w - 0.3, -3.0, 0.8))


## The lifts of act 1 and act 2, and the cable on over the mountain.
func _lift(build: FacetBuilder) -> void:
	var foot := on(LIFT_FOOT)
	var top := on(LIFT_TOP)
	for stop: Vector3 in [foot, top]:
		var turned := Basis.looking_at((top - foot) * Vector3(1, 0, 1))
		_paint(build, MASONRY)
		build.box(Transform3D(turned, stop), Vector3(12, 1.4, 12))
		_paint(build, TIMBER)
		for side: float in [-3.5, 3.5]:
			build.box(Transform3D(turned, stop + turned * Vector3(side, 5.5, 0)), Vector3(1.0, 11, 1.0))
		build.box(Transform3D(turned, stop + Vector3.UP * 11.4), Vector3(9.5, 1.0, 2.0))
		# The great wheel the cable runs over.
		_paint(build, DARK.lightened(0.25))
		for i in 4:
			build.box(Transform3D(turned * Basis(Vector3.RIGHT, PI / 4.0 * i), stop + Vector3.UP * 11.4), Vector3(0.6, 5.4, 1.2))
	_paint(build, DARK.lightened(0.15))
	_cable(build, foot + Vector3.UP * 11, top + Vector3.UP * 11, 1.0)
	_cable(build, top + Vector3.UP * 11, Vector3(250, 146, -40), 0.0)


func _boat(build: FacetBuilder) -> void:
	var foot := on(Vector2(4, 1), 0.7)
	_paint(build, TIMBER)
	build.box(Transform3D(Basis(Vector3.UP, 0.25), foot), Vector3(2.4, 1.1, 5.0))
	build.box(Transform3D(Basis(Vector3.UP, 0.25 + PI / 4.0), foot + Vector3(-0.6, 0.1, -2.4)), Vector3(1.7, 1.2, 1.7))


# --- Water ---------------------------------------------------------------------------

func _build_water() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var board := PackedVector2Array(BOARD)
	for i in Geometry2D.triangulate_polygon(board):
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(board[i].x, -0.02, board[i].y))
	var lake := _mesh_part("Lake")
	lake.mesh = tool.commit()
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.20, 0.42, 0.50, 0.88)
	blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blue.cull_mode = BaseMaterial3D.CULL_DISABLED
	blue.roughness = 0.4
	lake.material_override = blue

	var river := PackedVector3Array()
	for p in _smooth(PackedVector2Array(RIVER), 7.0):
		river.append(Vector3(p.x, RIVER_LEVEL, p.y))
	_ribbon("River", river, 13.0, 2.0)
	# Off the bluff into the channel, and off the shelf into the stream.
	_ribbon("Fall", PackedVector3Array([Vector3(-76, RIVER_LEVEL, -161), Vector3(-76, RIVER_LEVEL - 0.4, -158), Vector3(-76, RIVER_LEVEL - 4, -156.5), Vector3(-76, CHANNEL_LEVEL, -155)]), 10.0, 9.0)
	_ribbon("Channel", PackedVector3Array([Vector3(-76, CHANNEL_LEVEL, -157), Vector3(-76, CHANNEL_LEVEL, -110), Vector3(-76, CHANNEL_LEVEL, -83.5)]), 8.0, 2.6)
	_ribbon("LowerFall", PackedVector3Array([Vector3(-76, CHANNEL_LEVEL, -84), Vector3(-76, CHANNEL_LEVEL - 0.4, -82.5), Vector3(-76, _stream[0].y, -80.5)]), 7.6, 8.0)
	_ribbon("Stream", _stream, STREAM_WIDE, 1.6)


# --- Trees ---------------------------------------------------------------------------

## Few and large in the meadow, where they are landmarks. Close together above the bluff.
func _build_trees() -> void:
	var wood := FacetBuilder.new(shape_seed)
	for tree: Vector3 in [Vector3(-116, -92, 2.4), Vector3(-108, -80, 2.0), Vector3(-126, -72, 1.8), Vector3(-46, -60, 2.2), Vector3(-54, -72, 1.8), Vector3(-104, -30, 1.6), Vector3(-36, -30, 1.5),
			Vector3(50, -80, 1.8), Vector3(-10, -112, 2.4), Vector3(-2, -106, 1.8), Vector3(54, -112, 1.8),
			Vector3(130, -58, 1.8), Vector3(138, -62, 1.4), Vector3(130, -4, 1.8), Vector3(110, 20, 1.8), Vector3(118, 28, 2.2), Vector3(150, 30, 1.8), Vector3(176, 8, 1.5), Vector3(170, -74, 1.7), Vector3(178, -80, 1.4), Vector3(218, -30, 1.6), Vector3(210, 6, 1.7), Vector3(203, 14, 1.3), Vector3(110, -5.5, 0.8),
			Vector3(-30, -172, 2.4), Vector3(-6, -180, 2.2), Vector3(44, -164, 2.4), Vector3(54, -156, 2.0), Vector3(66, -170, 2.4), Vector3(100, -178, 2.0), Vector3(-146, -90, 2.4), Vector3(-160, -40, 2.2), Vector3(-160, 10, 2.4), Vector3(-116, -156, 2.0)]:
		_tree(wood, on(Vector2(tree.x, tree.y), -0.3), tree.z)
	var forest := PackedVector2Array()
	for block in _rocks():
		if block.has("forest"):
			forest = Geometry2D.offset_polygon(PackedVector2Array(block.outline), -4.0)[0]
	for x in range(-210, 150, 9):
		for z in range(-280, 85, 9):
			var p := Vector2(x, z) + Vector2(_rng.randf(), _rng.randf()) * 7.0
			if Geometry2D.is_point_in_polygon(p, forest) and Geometry2D.is_point_in_polygon(p, PackedVector2Array(BOARD)):
				_tree(wood, on(p, -0.3), _rng.randf_range(1.8, 2.9))
	wood.commit(_part("Trees"))


# --- Marks ---------------------------------------------------------------------------

## The way through as dots, and a ring in the yard for how far each nest reaches.
func _build_marks() -> void:
	marks = _part("Marks")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for way: Array[Vector2] in [WAY, WAY_ON_TOP]:
		for i in way.size() - 1:
			var pieces := maxi(roundi(way[i].distance_to(way[i + 1]) / 5.0), 1)
			for k in pieces:
				_disc(tool, on(way[i].lerp(way[i + 1], float(k) / pieces), 0.6), 0.0, 0.8, Color(1, 1, 0.94))
	for nest in NESTS:
		# What is left of the reach down on the ground of the yard.
		var flat := NEST_REACH * NEST_REACH - pow(nest.y - SHELF, 2.0)
		if flat > 0.0:
			_disc(tool, Vector3(nest.x, SHELF + 0.5, nest.z), sqrt(flat) - 0.5, sqrt(flat), Color(1.0, 0.25, 0.35))
	var drawn := _mesh_part("Marks/Drawn") if marks.has_node(^"Drawn") else MeshInstance3D.new()
	if drawn.get_parent() == null:
		drawn.name = "Drawn"
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drawn.set_meta(&"no_look", true)
		marks.add_child(drawn)
	drawn.mesh = tool.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	drawn.material_override = paint


## Flat, or a ring if `inner` is more than 0.
func _disc(tool: SurfaceTool, middle: Vector3, inner: float, outer: float, color: Color) -> void:
	var corners := 6 if inner == 0.0 else 48
	tool.set_color(color)
	for i in corners:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / corners)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / corners)
		for corner: Vector3 in [a * inner, a * outer, b * outer, a * inner, b * outer, b * inner]:
			tool.add_vertex(middle + corner)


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
