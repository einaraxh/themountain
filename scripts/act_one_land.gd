class_name ActOneLand
extends Node3D
## The land of act 1, built from the tiles of the showroom: beach, meadow (3 m), upper meadow
## (7.5), the rock with the first lift (11), the bluff behind it in steps up to the river
## (34), the goblins' yard inner right, and on the right the way into the mountain (17.5) and
## the high ground with the second lift (52). North (-Z) is inland, the middle of the beach
## is at the origin. Metres.
##
## Two places belong to others and are left open: the sawmill (MILL) and the gorge (GORGE).
##
## The land is worked out once and saved in BAKED, since that takes a while. After a change
## here, run test-tools/bake_act_one.sh. Without that file it is worked out on the spot.

const BAKED := "res://scenes/act_one_land.scn"

const MILL := Rect2(-104, -152, 84, 68)
const GORGE := Rect2(84, -98, 116, 72)

const MEADOW := 3.0
const UPPER := 7.5
const STAGE := 11.0
const SHELF := 15.0
const ENTRANCE := 17.5
const RIM := 34.0
const HIGH := 52.0
const YARD := 8.0
const DOOR_ROCK := 11.5
const LAKE := -0.16

## Out of the forest and along the edge of the bluff to the brink above the mill.
const RIVER: Array[Vector2] = [Vector2(120, -204), Vector2(90, -196), Vector2(55, -187), Vector2(20, -190), Vector2(-20, -184), Vector2(-54, -188), Vector2(-72, -178), Vector2(-76, -164), Vector2(-76, -150)]
const RIVER_LEVEL := 33.2
const RIVER_WIDE := 5.0
## Below the mill: from the foot of its fall, over the edge of the upper meadow, to the lake.
const POOL_LEVEL := 6.9
const LIP := -50.0
const STREAM: Array[Vector2] = [Vector2(-76, -84), Vector2(-75, -74), Vector2(-68, -62), Vector2(-66, -50)]
const LOWER: Array[Vector2] = [Vector2(-66, -50), Vector2(-66.5, -40), Vector2(-68, -28), Vector2(-72, -12), Vector2(-68, 2), Vector2(-66, 12)]

const TRAILS: Array[Array] = [
	[Vector2(0, 2), Vector2(-3, -14), Vector2(-4, -34), Vector2(12, -45), Vector2(28, -60), Vector2(36, -78), Vector2(34, -92), Vector2(28, -96)],
	[Vector2(34, -92), Vector2(52, -101), Vector2(74, -106), Vector2(88, -112), Vector2(104, -131), Vector2(118, -146), Vector2(134, -146), Vector2(138, -166)],
	[Vector2(37, -90), Vector2(48, -89), Vector2(74, -89), Vector2(75, -78), Vector2(74, -62), Vector2(84, -56)],
	[Vector2(28, -96), Vector2(6, -96), Vector2(3, -86), Vector2(-10, -79), Vector2(-24, -79.5), Vector2(-40, -79.5), Vector2(-40, -86)],
	[Vector2(160, -28), Vector2(150, -18), Vector2(124, -14), Vector2(98, -10)],
]
const TRAIL_WIDE := 1.5
const BENCH := Vector2(5, -10)
const STAGE_BENCH := Vector2(9, -83)

## Trees one by one: X, Z, size and kind.
const TREES: Array[Array] = [
	[-16, -14, 0.9, "birch"], [24, -14, 1.0, "birch"], [27.5, -11, 0.75, "birch"], [-31, -44, 1.15, "oak"], [16, -38, 0.8, "birch"], [40, -46, 1.0, "oak"],
	[-108, -14, 1.0, "spruce"], [-114, -8, 0.8, "spruce"], [-102, -38, 1.1, "oak"], [-88, -44, 0.9, "birch"], [-52, -14, 1.0, "birch"], [-49, -11, 0.8, "birch"],
	[-120, -62, 1.3, "spruce"], [-126, -70, 1.1, "spruce"], [-114, -72, 1.0, "spruce"], [-108, -62, 0.9, "spruce"], [-96, -58, 1.2, "oak"], [-50, -62, 1.2, "oak"], [-44, -56, 0.8, "birch"], [-88, -74, 1.0, "spruce"], [-56, -76, 0.9, "spruce"],
	[-10, -108, 1.3, "spruce"], [-16, -112, 1.0, "spruce"], [-3, -104, 1.1, "spruce"], [7, -109, 0.9, "spruce"], [52, -66, 1.2, "oak"], [56, -74, 0.9, "birch"], [50, -110, 1.1, "spruce"], [58, -113, 1.3, "spruce"], [46, -116, 0.9, "spruce"],
	[68, -20, 1.0, "spruce"], [72, -14, 0.8, "spruce"], [66, -46, 0.9, "birch"], [79, -33, 0.9, "oak"],
	[16, -144, 1.0, "spruce"], [-14, -146, 1.1, "spruce"], [-8, -141, 0.8, "spruce"], [38, -141, 0.9, "spruce"],
	[122, -5, 0.9, "spruce"], [128, 0, 0.7, "spruce"], [150, 2, 1.0, "spruce"], [172, -6, 0.8, "birch"], [178, -2, 1.0, "spruce"], [110, 2, 0.8, "spruce"],
]

## Where nothing is to grow, since something stands there: X, Z and how far.
const KEPT_CLEAR: Array[Vector3] = [Vector3(-4, -74, 4.0), Vector3(-10, -82.5, 2.6), Vector3(-14.5, -77, 2.0), Vector3(84, -15.5, 6.0), Vector3(94, -10, 6.0), Vector3(-9, -8, 3.0), Vector3(12, -76, 3.0), Vector3(69, -58, 3.0), Vector3(129, -20, 3.0),
		Vector3(5, -10, 2.0), Vector3(9, -83, 2.0), Vector3(-7, -33, 1.6), Vector3(31.5, -86, 1.4)]

## Holes in the goblins' yard, X, Z and which way they face. Each is put against the rock
## behind it, wherever that turned out to be.
const HOLES: Array[Vector3] = [Vector3(157.5, -173, 0.0), Vector3(126, -173, 0.0), Vector3(162, -150, -PI / 2.0), Vector3(162, -128, -PI / 2.0), Vector3(150, -105, PI), Vector3(131, -105, PI),
		Vector3(118, -112, PI / 2.0), Vector3(107, -145, 0.88), Vector3(118.5, -160, 0.95)]
## Their floors on the rock: X, Z, which way it faces, and how high up.
const PERCHES: Array[Vector4] = [Vector4(162, -139, -PI / 2.0, 14.5), Vector4(162, -119, -PI / 2.0, 17.0), Vector4(123, -105, PI, 13.5), Vector4(140.5, -105, PI, 16.5), Vector4(157, -105, PI, 13.0),
		Vector4(158, -173, 0.0, 19.0), Vector4(124.5, -173, 0.0, 18.0), Vector4(118, -119, PI / 2.0, 14.5), Vector4(101, -138, 0.88, 14.0)]
## The clan's last door.
const DOOR := Vector3(143, DOOR_ROCK, -172.4)
const HEAP := HighActLand.HEAP

var kit: ActOneKit
## What is built on the land, made when the land itself is known.
var dress: ActOneKit
var _faces := TriangleMesh.new()
var _blocks: Array[Dictionary] = []
var _noise := FastNoiseLite.new()
var _tops := {}
var _trail_boxes: Array[Rect2] = []


func _init() -> void:
	_noise.seed = 7
	_noise.frequency = 0.02
	for trail in TRAILS:
		_trail_boxes.append(_box(PackedVector2Array(trail)).grow(3.0))


## Everything stands when this returns, but shade is only there from a saved land.
func build(fresh := false) -> void:
	_plan()
	if not fresh and ResourceLoader.exists(BAKED):
		var saved := (load(BAKED) as PackedScene).instantiate()
		saved.name = "Baked"
		for shown: GeometryInstance3D in saved.find_children("*", "GeometryInstance3D", true, false):
			if shown.material_override == null:
				shown.material_override = TilePaint.surface()
		add_child(saved)
		ActOneGreen.grow(saved, saved.get_meta(&"plants"))
	else:
		var made := Node3D.new()
		made.name = "Baked"
		add_child(made)
		_make(made)
	_know_faces()


func _know_faces() -> void:
	var faces := PackedVector3Array()
	for body in get_node(^"Baked").find_children("*", "StaticBody3D", true, false):
		if body.has_meta(&"trunk"):
			continue
		body.add_to_group(&"climbable" if String(body.name).begins_with("Climbable") else &"no_climb")
		body.add_to_group(&"walkable")
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			faces.append_array((shape.shape as ConcavePolygonShape3D).get_faces())
	_faces.create_from_faces(faces)


# --- What others ask -----------------------------------------------------------------------

func surface(x: float, z: float) -> float:
	var hit := _faces.intersect_ray(Vector3(x, 500, z), Vector3.DOWN)
	return -INF if hit.is_empty() else hit.position.y


func on(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, surface(p.x, p.y) + up, p.y)


func river_depth(p: Vector3) -> float:
	var here := Vector2(p.x, p.z)
	return RIVER_LEVEL - p.y if p.y > 28.0 and p.y < RIVER_LEVEL and _away(RIVER, here) < RIVER_WIDE else 0.0


## Where a goblin comes out.
func hole(which: int) -> Transform3D:
	var at: Transform3D = get_node(^"Baked").get_meta(&"holes")[which]
	return at.translated_local(Vector3(0, 0.1, 1.7))


## Something with its back to the rock: Z points out of it. `up` is how high to feel for it.
func _against(x: float, z: float, turn: float, up: float) -> Vector3:
	var out := Basis(Vector3.UP, turn).z
	var from := Vector3(x, up, z) + out * 7.0
	var hit := _faces.intersect_ray(from, -out)
	return Vector3(x, up, z) if hit.is_empty() or from.distance_to(hit.position) > 13.0 else hit.position


## Whether a trail goes here. Only looks closely near one.
func _on_trail(p: Vector2) -> bool:
	for i in TRAILS.size():
		if _trail_boxes[i].has_point(p) and _away(TRAILS[i], p) < TRAIL_WIDE + _noise.get_noise_2d(p.x * 12.0, p.y * 12.0):
			return true
	return false


static func _away(line: Array, p: Vector2) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_squared_to(p))
	return sqrt(best)


# --- The plan ----------------------------------------------------------------------------------

## The low ground, without the rocks that stand on it.
func low(p: Vector2) -> float:
	var inland := -p.y + 22.0 * minf(pow(p.x / 130.0, 2.0), 1.3) + 7.0 * _noise.get_noise_2d(p.x * 1.3, 40.0)
	if inland < 0.0:
		return maxf(inland * 0.12, -5.0)
	var y := smoothstep(0.0, 34.0, inland) * MEADOW
	y = lerpf(y, UPPER, smoothstep(-46.0, -74.0, p.y))
	y += 0.35 * _noise.get_noise_2d(p.x * 2.6, p.y * 2.6) * smoothstep(8.0, 30.0, inland) * smoothstep(-84.0, -70.0, p.y)
	if p.x > 84.0:
		y = lerpf(y, YARD, smoothstep(84.0, 94.0, p.x))
	if p.y < LIP and p.x < -50.0:
		y -= 1.35 * (1.0 - smoothstep(1.8, 4.2, _away(STREAM, p))) * smoothstep(-86.5, -84.5, p.y)
	if p.y > LIP - 1.0 and p.x < -50.0:
		var off := _away(LOWER, p)
		if off < 6.0:
			y = lerpf(minf(y, _lower_level(p.y) - 0.75), y, smoothstep(1.7, 5.0, off))
	return y


func _lower_level(z: float) -> float:
	return maxf(lerpf(LAKE, 2.35, smoothstep(2.0, -44.0, z)), LAKE)


func _kind(p: Vector2) -> int:
	var y := low(p)
	if _on_trail(p):
		return TilePaint.PATH if y > 0.9 else TilePaint.SAND
	if p.y < LIP and p.x < -50.0 and _away(STREAM, p) < 3.0:
		return TilePaint.STONE
	if p.y > LIP - 1.0 and p.x < -50.0 and _away(LOWER, p) < 2.6 and y < 2.4:
		return TilePaint.STONE
	if y < 0.8 + 0.5 * _noise.get_noise_2d(p.x * 5.0, p.y * 5.0):
		return TilePaint.SAND
	return _wild(p)


## Grass, and the floor of the wood round the large trees.
func _wild(p: Vector2) -> int:
	for tree in TREES:
		if tree[3] != "birch" and p.distance_squared_to(Vector2(tree[0], tree[1])) < pow(3.4 * tree[2] + 2.0 * _noise.get_noise_2d(p.x * 9.0, p.y * 9.0), 2.0):
			return TilePaint.FLOOR
	return TilePaint.GRASS


func _trodden(p: Vector2) -> int:
	return TilePaint.PATH if _on_trail(p) else _wild(p)


## All that rises from the low ground. `line` are the corners in metres, `top` a height or a
## function of the place, `open` the parts of the edge where no turf hangs: where it meets
## another rock, or water. `far` is only seen from a distance.
func _plan() -> void:
	_blocks.clear()
	var flat := func(y: float) -> Callable: return func(_p: Vector2) -> float: return y
	var add := func(title: String, base: float, top: Variant, line: Array, more := {}) -> void:
		var block := {"title": title, "base": base, "top": top if top is Callable else flat.call(top), "line": line, "climbs": [], "open": [], "kind": _trodden, "spread": 1.0, "grain": 1.6, "bold": 0.0}
		block.merge(more, true)
		_blocks.append(block)

	# Rocks on the beach, with something on top for whoever climbs them.
	add.call("rock_left", 0.4, 7.4, [Vector2(-120, -40), Vector2(-120, -26), Vector2(-104, -20), Vector2(-90, -22), Vector2(-90, -36), Vector2(-106, -42)], {"climbs": [{"at": Vector2(-98, -21), "wide": 3.4}]})
	add.call("rock_mid", 0.6, 7.0, [Vector2(-46, -34), Vector2(-46, -22), Vector2(-30, -20), Vector2(-24, -28), Vector2(-32, -38)], {"climbs": [{"at": Vector2(-38, -21), "wide": 3.2}]})
	add.call("rock_right", 0.4, 8.2, [Vector2(28, -34), Vector2(28, -20), Vector2(46, -17), Vector2(56, -26), Vector2(44, -38)], {"climbs": [{"at": Vector2(37, -18.5), "wide": 3.4}]})

	# The upper meadow, with the stream through it.
	var bed := func(p: Vector2) -> float: return UPPER - 1.35 * (1.0 - smoothstep(1.8, 4.2, _away(STREAM, p)))
	add.call("upper_left", 1.6, bed, [Vector2(-138, -86), Vector2(-138, -58), Vector2(-118, -50), Vector2(-90, -48), Vector2(-72, -51), Vector2(-60, -51), Vector2(-46, -48), Vector2(-34, -56), Vector2(-34, -86)], {
		"open": [Rect2(-140, -90, 108, 7), Rect2(-70.5, -54, 9, 8), Rect2(-142, -90, 6, 40), Rect2(-38, -88, 6, 10)],
		"kind": func(p: Vector2) -> int: return TilePaint.STONE if _away(STREAM, p) < 3.0 else _trodden(p),
		"climbs": [{"at": Vector2(-104, -49), "wide": 3.4}]})
	add.call("upper_right", 2.0, UPPER, [Vector2(46, -84), Vector2(46, -58), Vector2(52, -48), Vector2(66, -46), Vector2(66, -84)], {"open": [Rect2(44, -88, 24, 10), Rect2(62, -88, 8, 44)], "climbs": [{"at": Vector2(56, -47), "wide": 3.4}]})

	# The rock with the first lift, its ramp from behind, and the ramp on to the mill.
	add.call("stage", 3.0, STAGE, [Vector2(-24, -84), Vector2(-22, -64), Vector2(-9, -56), Vector2(9, -56), Vector2(17, -67), Vector2(15, -84), Vector2(12, -92), Vector2(-14, -92)], {
		"open": [Rect2(-10, -96, 24, 6), Rect2(-28, -84, 6, 10)], "climbs": [{"at": Vector2(0, -56), "wide": 4.0}]})
	add.call("stage_ramp", UPPER, func(p: Vector2) -> float: return lerpf(STAGE, UPPER - 0.12, clampf((p.x - 10.0) / 17.0, 0.0, 1.0)), [Vector2(-8, -100), Vector2(-8, -91), Vector2(31, -91), Vector2(31, -100)], {"open": [Rect2(-10, -93, 24, 6)]})
	add.call("mill_ramp", UPPER, func(p: Vector2) -> float: return lerpf(STAGE, SHELF, clampf((-24.0 - p.x) / 12.5, 0.0, 1.0)), [Vector2(-46, -85), Vector2(-46, -75), Vector2(-21, -75), Vector2(-21, -85)], {"open": [Rect2(-50, -90, 32, 7), Rect2(-24, -88, 6, 16)]})

	# The bluff: three steps, each with a climb and a slope.
	add.call("step_1", UPPER, func(p: Vector2) -> float: return lerpf(SHELF, UPPER - 0.12, clampf((p.x - 45.0) / 23.0, 0.0, 1.0)) if p.x > 43.0 and p.y > -127.5 else SHELF,
			[Vector2(17, -141), Vector2(17, -118), Vector2(22, -114), Vector2(38, -114), Vector2(42, -119), Vector2(70, -119), Vector2(70, -127), Vector2(46, -127), Vector2(46, -141)], {
		"open": [Rect2(14, -144, 5, 30), Rect2(14, -146, 40, 8), Rect2(46, -131, 28, 5)], "climbs": [{"at": Vector2(30, -114), "wide": 4.0}]})
	add.call("step_2", UPPER, func(p: Vector2) -> float: return lerpf(25.0, SHELF - 0.12, clampf((p.x - 16.0) / 24.0, 0.0, 1.0)) if p.y < -132.5 else 25.0,
			[Vector2(-20, -152), Vector2(-20, -120), Vector2(-4, -117), Vector2(10, -118), Vector2(19, -122), Vector2(19, -133), Vector2(41.5, -133), Vector2(41.5, -140), Vector2(19, -140), Vector2(19, -152)], {
		"open": [Rect2(-24, -156, 50, 8), Rect2(18, -143, 30, 4)], "climbs": [{"at": Vector2(19, -126), "wide": 3.8, "from": 7.0}]})
	add.call("step_3", 14.0, func(p: Vector2) -> float: return lerpf(RIM + 0.03, 24.88, clampf((p.y + 146.5) / 18.5, 0.0, 1.0)), [Vector2(-17, -152), Vector2(-17, -127), Vector2(-9, -127), Vector2(-9, -152)], {"open": [Rect2(-20, -156, 14, 7)]})

	# The rock all round. The river runs over it.
	var ground := func(p: Vector2) -> float: return RIM - 2.4 * (1.0 - smoothstep(RIVER_WIDE - 1.4, RIVER_WIDE + 1.0, _away(RIVER, p)))
	var wet := func(p: Vector2) -> int: return TilePaint.STONE if _away(RIVER, p) < RIVER_WIDE - 0.6 else _wild(p)
	add.call("rim_left", 0.0, RIM, [Vector2(-196, -150), Vector2(-196, 70), Vector2(-156, 70), Vector2(-150, 30), Vector2(-136, 0), Vector2(-130, -34), Vector2(-134, -70), Vector2(-126, -86), Vector2(-104, -88), Vector2(-104, -150)], {"spread": 3.0, "kind": _wild, "open": [Rect2(-200, -154, 98, 8)], "grain": 3.2, "bold": 3.4})
	add.call("rim_back", 6.0, ground, [Vector2(-196, -216), Vector2(-196, -149), Vector2(-104, -149), Vector2(-104, -152), Vector2(-20, -152), Vector2(-20, -148), Vector2(2, -148), Vector2(8, -141), Vector2(50, -140), Vector2(58, -134), Vector2(58, -216)], {
		"spread": 2.2, "kind": wet, "open": [Rect2(-81, -156, 10, 8), Rect2(-200, -152, 94, 8), Rect2(54, -220, 8, 78), Rect2(-18, -154, 10, 10)], "climbs": [{"at": Vector2(5, -144.5), "wide": 4.0, "from": 18.0}], "grain": 3.0, "bold": 3.0})
	add.call("rim_right", 6.0, ground, [Vector2(56, -216), Vector2(56, -134), Vector2(66, -130), Vector2(76, -121), Vector2(84, -120), Vector2(99, -137), Vector2(113, -154), Vector2(123, -168), Vector2(124, -216)], {"spread": 2.2, "kind": wet, "open": [Rect2(52, -220, 8, 84), Rect2(118, -220, 10, 50)], "grain": 3.0, "bold": 2.6})

	# The way into the mountain, and the slope up to it.
	add.call("entrance", 0.5, ENTRANCE, [Vector2(63, -85), Vector2(63, -40), Vector2(68, -22), Vector2(76, -8), Vector2(87, -4), Vector2(87, -85)], {"open": [Rect2(83, -90, 8, 90), Rect2(60, -90, 30, 7)], "climbs": [{"at": Vector2(63, -54), "wide": 3.6, "from": 6.8}], "grain": 2.2, "bold": 1.4})
	add.call("entrance_ramp", UPPER, func(p: Vector2) -> float: return lerpf(UPPER - 0.12, ENTRANCE, clampf((p.x - 44.0) / 26.0, 0.0, 1.0)), [Vector2(40, -95), Vector2(40, -83.5), Vector2(86, -83.5), Vector2(86, -95)], {"open": [Rect2(60, -86, 30, 6), Rect2(83, -98, 8, 16)]})

	# The yard of the goblins.
	add.call("yard_south", 7.0, HIGH, [Vector2(86, -104), Vector2(86, -95), Vector2(170, -95), Vector2(170, -104)], {"kind": _bare, "open": [Rect2(84, -98, 88, 6), Rect2(164, -108, 10, 14)], "grain": 3.2, "bold": 3.0})
	add.call("spur", 7.0, 30.0, [Vector2(97, -116), Vector2(95, -102), Vector2(117, -102), Vector2(117, -120), Vector2(112, -127), Vector2(105, -124)], {"kind": _bare, "open": [Rect2(92, -105, 28, 6)], "grain": 2.6, "bold": 1.8})
	add.call("yard_east", 7.0, 58.0, [Vector2(163, -200), Vector2(163, -94), Vector2(206, -94), Vector2(206, -200)], {"kind": _bare, "spread": 3.0, "open": [Rect2(160, -204, 6, 34)], "grain": 3.4, "bold": 3.4})
	add.call("yard_back", 7.0, 50.0, [Vector2(120, -216), Vector2(120, -174), Vector2(166, -174), Vector2(166, -216)], {"kind": _bare, "spread": 3.0, "open": [Rect2(116, -220, 7, 48), Rect2(162, -220, 7, 48)], "grain": 3.2, "bold": 2.6})
	add.call("door_rock", 7.0, DOOR_ROCK, [Vector2(121, -178), Vector2(121, -166), Vector2(134, -161), Vector2(150, -161), Vector2(165, -164), Vector2(165, -178)], {"kind": _bare, "open": [Rect2(134, -164, 9, 6), Rect2(118, -182, 50, 9)]})
	add.call("door_ramp", YARD, func(p: Vector2) -> float: return lerpf(DOOR_ROCK, YARD - 0.12, clampf((p.y + 161.0) / 14.0, 0.0, 1.0)), [Vector2(135, -163), Vector2(135, -144), Vector2(142, -144), Vector2(142, -163)], {"kind": _bare, "open": [Rect2(132, -166, 12, 6)]})

	# The high ground with the second lift, and what closes it in.
	add.call("high", 0.0, HIGH, [Vector2(84, -27), Vector2(84, -8), Vector2(90, 4), Vector2(104, 12), Vector2(200, 12), Vector2(200, -27)], {"open": [Rect2(82, -30, 122, 5), Rect2(196, -30, 8, 44), Rect2(104, 6, 100, 9)], "spread": 1.4, "grain": 3.2, "bold": 3.6})
	add.call("high_back", 0.0, 63.0, [Vector2(100, 7), Vector2(108, 40), Vector2(214, 40), Vector2(214, -30), Vector2(184, -30), Vector2(180, -8), Vector2(160, 5), Vector2(130, 7)], {"spread": 3.0, "kind": _bare, "grain": 3.6, "bold": 3.6})

	_tops.clear()
	for block in _blocks:
		var line := PackedVector2Array(block.line)
		# The kit wants the rock on the left.
		if Geometry2D.is_polygon_clockwise(line) == Geometry2D.is_polygon_clockwise(PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])):
			pass
		else:
			line.reverse()
		block.line = line
		block.box = _box(line)
		block.ring = Array(line) + [line[0]]
		_tops[block.title] = block


func _bare(p: Vector2) -> int:
	if _on_trail(p):
		return TilePaint.PATH
	return TilePaint.STONE if _noise.get_noise_2d(p.x * 6.0, p.y * 6.0) > -0.12 else TilePaint.GRASS


## The highest top over a place, or -INF if only low ground is there.
func _top_over(p: Vector2, but := "") -> float:
	var best := -INF
	for block in _blocks:
		if block.title != but and _covers(block, p):
			best = maxf(best, block.top.call(p))
	return best


# --- Building ---------------------------------------------------------------------------------------

func _make(into: Node3D) -> void:
	kit = ActOneKit.new()
	kit.foot_at = func(p: Vector2, base: float) -> float: return maxf(low(p), base) if base < 14.0 else base
	_low_ground()
	for block in _blocks:
		var began := Time.get_ticks_msec()
		_rock(block)
		if OS.has_environment("BAKING"):
			print(block.title, " ", Time.get_ticks_msec() - began)
	_plants()
	kit.commit(into)
	_know_faces()
	dress = ActOneKit.new()
	_works(into)
	dress.commit(into)
	_water(into)
	_far(into)


func _low_ground() -> void:
	var holes: Array[Dictionary] = []
	for block in _blocks:
		for piece in Geometry2D.offset_polygon(block.line, -1.8):
			holes.append({"line": piece, "top": block.top, "box": _box(piece)})
	var kind := func(p: Vector2) -> int:
		if MILL.grow(-1.0).has_point(p) or GORGE.grow(-1.0).has_point(p):
			return -1
		var y := low(p)
		for one in holes:
			if one.box.has_point(p) and Geometry2D.is_point_in_polygon(p, one.line) and one.top.call(p) > y + 0.8:
				return -1
		return _kind(p)
	kit.ground(Rect2i(-39, -46, 82, 53), kind, low)
	for sowing: Array in [
			[Rect2(-34, -86, 80, 70), 420], [Rect2(-134, -48, 100, 40), 330], [Rect2(46, -48, 40, 40), 110], [Rect2(-20, -116, 104, 32), 300]]:
		kit.sow(sowing[0], sowing[1], [TilePaint.GRASS], kind, low, ["tuft", "tuft", "tuft", "flowers", "fern", "bush"])
	kit.sow(Rect2(84, -160, 80, 60), 70, [TilePaint.GRASS, TilePaint.FLOOR], kind, low, ["tuft", "fern"])


func _box(line: PackedVector2Array) -> Rect2:
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	return box


func _rock(block: Dictionary) -> void:
	var path: Array[Vector2] = []
	for p: Vector2 in block.line:
		path.append(p / TileKit.CELL)
	var climbs: Array[Dictionary] = []
	climbs.assign(block.climbs)
	var open := func(p: Vector2) -> bool: return block.open.any(func(part: Rect2) -> bool: return part.has_point(p))
	# Not under what stands on it.
	var kind := func(p: Vector2) -> int:
		var over := _top_over(p, block.title)
		return -1 if over > block.top.call(p) + 0.5 and _inside_others(p, block.title) else block.kind.call(p)
	kit.spread = block.spread
	kit.grain = block.grain
	kit.bold = block.bold
	kit.strews = block.spread < 2.0
	kit.cliff(path, block.base, block.top, kind, climbs, open)
	if block.spread < 2.0:
		var box := _box(block.line)
		var room := func(p: Vector2) -> int:
			return -1 if not _covers(block, p) or _to_edge(block, p) < 0.7 else kind.call(p)
		kit.sow(box, roundi(box.get_area() * 0.07), [TilePaint.GRASS], room, block.top, ["tuft", "tuft", "tuft", "fern", "bush", "flowers"])


func _to_edge(block: Dictionary, p: Vector2) -> float:
	return _away(block.ring, p)


func _covers(block: Dictionary, p: Vector2) -> bool:
	return (block.box as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, block.line)


## Well inside another block, not just at its edge.
func _inside_others(p: Vector2, but: String) -> bool:
	for block in _blocks:
		if block.title != but and _covers(block, p) and block.top.call(p) > _tops[but].top.call(p) + 0.5 and _to_edge(block, p) > 1.8:
			return true
	return false


func _ground_at(p: Vector2) -> float:
	return maxf(low(p), _top_over(p))


func _plants() -> void:
	for tree in TREES:
		var p := Vector2(tree[0], tree[1])
		kit.plant(tree[3], Vector3(p.x, _ground_at(p) - 0.1, p.y), tree[2])
	for what: String in kit.plants:
		kit.plants[what] = kit.plants[what].filter(func(at: Transform3D) -> bool:
			return not KEPT_CLEAR.any(func(spot: Vector3) -> bool: return Vector2(at.origin.x, at.origin.z).distance_to(Vector2(spot.x, spot.y)) < spot.z))
	# The woods on the rim: close together, and only to be seen.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for x in range(-194, 124, 7):
		for z in range(-214, 68, 7):
			var p := Vector2(x, z) + Vector2(rng.randf(), rng.randf()) * 5.5
			for title: String in ["rim_left", "rim_back", "rim_right"]:
				var block: Dictionary = _tops[title]
				if _covers(block, p) and _to_edge(block, p) > 3.0 and _away(RIVER, p) > 9.0 and not Rect2(-90, -178, 112, 30).has_point(p):
					kit.plant("wood", Vector3(p.x, block.top.call(p) - 0.3, p.y), rng.randf_range(0.9, 1.6))
					break


# --- What was built on it ----------------------------------------------------------------------------

func _works(into: Node3D) -> void:
	var w := dress.works
	dress.rock_arch(Vector3(79, ENTRANCE - 0.4, -79), Vector3(79.5, ENTRANCE - 0.4, -34), 20.0)
	w.at(DOOR)
	w.great_gate()
	# The beach, and the way up from it.
	w.at(on(Vector2(4, 1), -0.05), 0.5)
	w.boat()
	w.at(on(BENCH), -0.4)
	w.workbench()
	w.at(on(STAGE_BENCH), 2.2)
	w.workbench()
	w.at(on(Vector2(31.5, -86)), 0.5)
	w.waystone()
	w.at(on(Vector2(80, -112.5)), 0.7)
	w.waystone(1.7)
	for one: Array in [[-21, -10, 1.0], [-50, -58, 1.1], [44, -72, 1.0], [-12, -104, 1.2], [9, -106, 0.9], [55, -108, 1.1], [27, -145, 1.0], [130, -6, 0.9]]:
		w.at(on(Vector2(one[0], one[1]), -0.03), one[0])
		w.stump(one[2])
	for one: Array in [[-23, -18, 0.6, 5.0], [58, -70, 1.3, 6.0], [-60, -72, 0.4, 5.5], [13, -127, 2.0, 5.0], [116, -4, 0.7, 4.5]]:
		w.at(on(Vector2(one[0], one[1])), one[2])
		w.fallen_log(one[3])
	# The goblins.
	var holes: Array[Transform3D] = []
	for spot in HOLES:
		var floor_at := INF
		var away := 2.5
		while floor_at > DOOR_ROCK + 0.5 and away < 9.0:
			floor_at = surface(spot.x + sin(spot.z) * away, spot.y + cos(spot.z) * away)
			away += 0.5
		var back := _against(spot.x, spot.y, spot.z, floor_at + 1.0)
		var at := Transform3D(Basis(Vector3.UP, spot.z), Vector3(back.x, floor_at, back.z))
		holes.append(at)
		w.at(at.origin, spot.z)
		w.burrow_mouth()
	into.set_meta(&"holes", holes)
	var floors: Array[Vector3] = []
	for spot in PERCHES:
		var back := _against(spot.x, spot.y, spot.z, spot.w) + Basis(Vector3.UP, spot.z).z * 1.15
		floors.append(back)
		w.at(back, spot.z)
		w.perch()
	for pair: Array in [[0, 1], [2, 3], [3, 4]]:
		var a := floors[pair[0]]
		var c := floors[pair[1]]
		var way := (c - a).normalized() * 2.3
		w.at(a + way)
		w.gangway(c - a - way * 2.0)
	for fence: Array in [[92, -127, 0.65, 3.4], [97.5, -117.5, -2.4, 3.2], [121, -140, 0.3, 5.0], [140, -131, -0.5, 6.0], [147, -152, 0.9, 5.0], [128, -121, 1.2, 4.0]]:
		w.at(on(Vector2(fence[0], fence[1])), fence[2])
		w.palisade(fence[3])
	for mark: Array in [[88, -115.5, 0.6], [132, -149, 0.2], [146, -144, -0.4]]:
		w.at(on(Vector2(mark[0], mark[1])), mark[2])
		w.totem()
	w.at(Vector3(HEAP.x - 2.6, HEAP.y, HEAP.z - 2.2), 0.4)
	w.scrap_heap()
	w.done()


# --- Water ------------------------------------------------------------------------------------------

func _water(into: Node3D) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		for j in 8:
			var a := Vector2(-3000 + i * 250, -40 + j * 400)
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p := a + c * Vector2(250, 400)
				made.set_color(Color(1, 0, 0))
				made.set_normal(Vector3.UP)
				made.set_uv(p)
				made.add_vertex(Vector3(p.x, LAKE, p.y))
	_sheet(into, "Lake", made)
	var river := PackedVector3Array()
	for p in _line(RIVER, 2.0):
		river.append(Vector3(p.x, RIVER_LEVEL, p.y))
	_ribbon(into, "River", river, RIVER_WIDE * 2.0, 0.4)
	var pool := PackedVector3Array()
	for p in _line(STREAM, 1.0):
		pool.append(Vector3(p.x, POOL_LEVEL, p.y))
	_ribbon(into, "Stream", pool, 7.0, 0.3)
	var lower := PackedVector3Array()
	for p in _line(LOWER, 1.0):
		lower.append(Vector3(p.x, _lower_level(p.y), p.y))
	_ribbon(into, "LowerStream", lower, 7.5, 0.4)
	# Over the edge of the upper meadow.
	kit.waterfall(into, Vector3(-66, POOL_LEVEL, LIP - 0.6), 4.2, _lower_level(LIP) - 0.1, 2.0)
	into.get_child(-1).name = "StreamFall"
	# From the river down to the mill, 19 metres.
	kit.waterfall(into, Vector3(-76, RIVER_LEVEL, -151.6), 6.0, 13.6, 3.0)
	into.get_child(-1).name = "Fall"


func _line(points: Array, every: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var c: Vector2 = points[i + 1]
		var pieces := maxi(roundi(a.distance_to(c) / every), 1)
		for k in pieces:
			line.append(a.cubic_interpolate(c, points[i - 1] if i > 0 else a * 2.0 - c, points[i + 2] if i + 2 < points.size() else c * 2.0 - a, float(k) / pieces))
	line.append(points[-1])
	return line


## Running water along a line.
func _ribbon(into: Node3D, title: String, points: PackedVector3Array, wide: float, runs: float) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	var went := 0.0
	for i in points.size():
		var along := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side := Vector3(-along.z, 0, along.x).normalized()
		if i > 0:
			went += points[i].distance_to(points[i - 1])
		rows.append([points[i] - side * wide / 2.0, points[i] + side * wide / 2.0, went])
	for i in rows.size() - 1:
		for c: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
			var row: Array = rows[i + c[0]]
			var steep := clampf((points[i].y - points[i + 1].y) * 4.0, 0.0, 0.4)
			made.set_color(Color(0.3, minf(runs + steep, 0.85), 0.08 + steep))
			made.set_normal(Vector3.UP)
			made.set_uv(Vector2(c[1] * wide, row[2]))
			made.add_vertex(row[c[1]])
	_sheet(into, title, made)


func _sheet(into: Node3D, title: String, made: SurfaceTool) -> void:
	var sheet := MeshInstance3D.new()
	sheet.name = title
	sheet.mesh = made.commit()
	sheet.material_override = TilePaint.water()
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(sheet)


# --- Far away -----------------------------------------------------------------------------------------

## The mountain on the right, and wooded hills behind the rim. Large and simple.
func _far(into: Node3D) -> void:
	var far := TileBuilder.new(9)
	far.solid_faces = false
	far.wobble = 0.09
	far.top_from = 2.0
	# Wooded hills, as a net of large facets.
	var hill := func(x: float, z: float) -> float:
		var off := maxf(maxf(-196.0 - x, -216.0 - z), 0.0)
		return 30.0 + smoothstep(0.0, 420.0, off) * 90.0 * (0.75 + 0.6 * _noise.get_noise_2d(x * 0.35, z * 0.35)) + 9.0 * _noise.get_noise_2d(x * 1.4, z * 1.4)
	var step := 34.0
	for i in range(-26, 24):
		for j in range(-24, 5):
			var x := i * step
			var z := j * step + 30.0
			if x > -206.0 and z > -226.0:
				continue
			if z > 40.0 - maxf(-230.0 - x, 0.0) * 0.4 or x > 420.0:
				continue
			var spots: Array[Vector3] = []
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p := Vector2(x, z) + c * step
				p += Vector2(_noise.get_noise_2d(p.x * 9.0, p.y * 9.0), _noise.get_noise_2d(p.y * 9.0, p.x * 9.0 + 70.0)) * 16.0
				spots.append(Vector3(p.x, hill.call(p.x, p.y) if z + c.y * step < 20.0 else -3.0, p.y))
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				far.use(TilePaint.NEEDLES, Color(0.95, 1.0, 0.95))
				far.tri(spots[t[0]], spots[t[1]], spots[t[2]], Vector3.UP)
	# Under the woods on the rim, where the net begins.
	for peak: Array in [
			[Vector2(300, -90), 95.0, 250.0], [Vector2(250, -170), 75.0, 165.0], [Vector2(262, 30), 70.0, 150.0], [Vector2(222, -128), 42.0, 104.0], [Vector2(236, -34), 40.0, 112.0], [Vector2(232, 78), 60.0, 96.0],
			[Vector2(190, -230), 60.0, 120.0], [Vector2(380, -210), 120.0, 260.0], [Vector2(400, 60), 130.0, 215.0], [Vector2(120, -330), 90.0, 150.0], [Vector2(330, 190), 110.0, 150.0]]:
		_peak(far, peak[0], peak[1], peak[2])
	far.commit(into)
	var body := into.get_child(-1)
	body.name = "Far"
	var mesh := body.get_child(0)
	body.remove_child(mesh)
	into.remove_child(body)
	body.free()
	mesh.name = "Far"
	into.add_child(mesh)


## Tall splits of rock leaning on each other. Snow lies where it is high and not too steep.
func _peak(far: TileBuilder, at: Vector2, wide: float, tall: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(at.x * 7.0 + at.y)
	var sides := 9
	var rings: Array[PackedVector3Array] = []
	var lean := Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)) * wide
	var levels := 5
	for k in levels + 1:
		var t := float(k) / levels
		var ring := PackedVector3Array()
		for i in sides:
			var out := Vector2.from_angle(TAU * i / sides)
			var reach := wide * pow(1.0 - t, 0.8) * (1.18 if i % 2 else 0.8) * rng.randf_range(0.88, 1.12) + 0.5
			ring.append(Vector3(at.x + out.x * reach + lean.x * t, -6.0 + (tall + 6.0) * t + (rng.randf_range(-0.06, 0.06) * tall if k > 0 and k < levels else 0.0), at.y + out.y * reach + lean.y * t))
		rings.append(ring)
	for k in levels:
		for i in sides:
			var next := (i + 1) % sides
			var middle := (rings[k][i] + rings[k + 1][next]) / 2.0
			var out := middle - Vector3(at.x + lean.x * (k + 0.5) / levels, middle.y - wide * 0.4, at.y + lean.y * (k + 0.5) / levels)
			for t: Array in [[rings[k][i], rings[k][next], rings[k + 1][next]], [rings[k][i], rings[k + 1][next], rings[k + 1][i]]]:
				var high: float = (t[0].y + t[1].y + t[2].y) / 3.0
				if high > 108.0 + 16.0 * sin(i * 2.0 + k):
					far.use(TilePaint.BONE, Color(1.22, 1.45, 1.99))
				else:
					far.use(TilePaint.DARK_ROCK, Color(1.15, 1.2, 1.32))
				far.tri(t[0], t[1], t[2], out)
