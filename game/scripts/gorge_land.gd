class_name GorgeLand
extends Node3D
## The rock of the gorge behind the arch, in the coordinates of the high basin. The way in is
## at X 84, and it goes towards +X. The way out is up on the rim, towards +Z.
##
## From below: the floor at the mouth, the first landing, a chasm with the pillar standing in
## it, the pillar's top, the back landing and the rim.

const MOUTH := 17.5
const CHASM := 12.0
const FIRST := 25.5
const SHELF := 25.5
const STOP := 32.5
const LOW_STOP := 29.0
const PILLAR := 39.5
const BACK := 39.5
const RIM := 52.0

## Where a climb is, X and Z, for whoever builds on the land or tests it: the foot is at `from`
## and the edge at `to`, and `out` points away from the rock.
const CLIMBS := {
	"first": {"at": Vector2(112, -64), "from": MOUTH, "to": FIRST, "out": Vector2(-1, 0), "wide": 5.0},
	"first_side": {"at": Vector2(124, -52), "from": MOUTH, "to": FIRST, "out": Vector2(0, 1), "wide": 4.4},
	"out_of_chasm": {"at": Vector2(136, -43), "from": CHASM, "to": MOUTH, "out": Vector2(1, 0), "wide": 4.4},
	"shelf": {"at": Vector2(160, -52), "from": CHASM, "to": SHELF, "out": Vector2(0, 1), "wide": 5.0},
	"stop": {"at": Vector2(161, -61.4), "from": SHELF, "to": STOP, "out": Vector2(0, 1), "wide": 4.6},
	"stop_top": {"at": Vector2(161, -66), "from": STOP, "to": PILLAR, "out": Vector2(0, 1), "wide": 5.0},
	"low_stop": {"at": Vector2(150, -75), "from": SHELF, "to": LOW_STOP, "out": Vector2(-1, 0), "wide": 3.4},
	"pillar": {"at": Vector2(154, -70), "from": SHELF, "to": PILLAR, "out": Vector2(-1, 0), "wide": 4.6},
	"rim": {"at": Vector2(180.5, -34), "from": BACK, "to": RIM, "out": Vector2(0, -1), "wide": 6.0},
}

var kit := TileKit.new()


func build() -> void:
	_outer_rock()
	var grass := _kinds(TilePaint.GRASS)
	# The floor at the mouth. Its end is the edge of the chasm.
	_block(84, 136, -88, -30, CHASM, MOUTH, _floor_kind, ["out_of_chasm"])
	_block(112, 136, -88, -52, MOUTH - 5.5, FIRST, grass, ["first", "first_side"])
	kit.ground(Rect2i(33, -22, 15, 15), func(p: Vector2) -> int:
		return TilePaint.STONE if sin(p.x * 0.5) + cos(p.y * 0.6) > 0.3 else TilePaint.PATH, func(_p: Vector2) -> float: return CHASM)
	# The pillar: a shelf all round, the pillar itself, and two ledges in its sides.
	_block(146, 173, -83, -52, CHASM, SHELF, grass, ["shelf"])
	_block(154, 170, -81, -66, SHELF, PILLAR, grass, ["pillar", "stop_top"])
	_block(156, 166.5, -68, -61.4, SHELF, STOP, grass, ["stop"])
	_block(150, 156, -79, -72.2, SHELF, LOW_STOP, grass, ["low_stop"])
	# The back landing, L-shaped, from the pillar's bridge to the last wall.
	kit.cliff(_cells([Vector2(177, -78), Vector2(177, -45), Vector2(160, -45), Vector2(160, -31), Vector2(189, -31), Vector2(189, -78)]), CHASM, _at(BACK), grass, [])
	# An old plank bridge from the pillar to the back landing.
	kit.b.paint(ConceptWorks.GRAY_WOOD)
	kit.b.deck(Vector3(168.6, PILLAR + 0.05, -72), Vector3(178.6, PILLAR + 0.05, -72), 2.6)
	_dress()
	kit.commit(self)


## When the physics know the shapes.
func shade() -> void:
	kit.shade(get_world_3d().direct_space_state)


## The rock round it all, open towards the mouth: north, east, and the rim in the south. Three
## pieces that run into each other, since the kit's facets get tangled in a very long wall.
func _outer_rock() -> void:
	var grass := _kinds(TilePaint.GRASS)
	var high := func(p: Vector2) -> float:
		# At the rim it slips in under the rim's own turf.
		return RIM - 0.35 + 8.0 * (1.0 - smoothstep(-62.0, -38.0, p.y)) + (1.2 * sin(p.x * 0.21) if p.y < -62.0 else 0.0)
	kit.cliff(_cells([Vector2(84, -72), Vector2(100, -84), Vector2(192, -84), Vector2(192, -98), Vector2(84, -98)]), CHASM, high, grass)
	kit.cliff(_cells([Vector2(186, -90), Vector2(186, -29), Vector2(199, -29), Vector2(199, -97.4), Vector2(189, -97.4)]), CHASM,
			func(p: Vector2) -> float: return high.call(p) - 0.2, grass)
	kit.cliff(_cells([Vector2(84, -26), Vector2(200, -26), Vector2(200, -34), Vector2(100, -34), Vector2(84, -40)]), CHASM, _at(RIM), grass, [_climb("rim", CHASM)])


func _block(x0: float, x1: float, z0: float, z1: float, base: float, top: float, kinds: Callable, climbs: Array) -> void:
	var list: Array[Dictionary] = []
	for title: String in climbs:
		list.append(_climb(title, base))
	kit.cliff(_cells([Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)]), base, _at(top), kinds, list)


func _climb(title: String, base: float) -> Dictionary:
	var one: Dictionary = CLIMBS[title]
	var made := {"at": one.at, "wide": one.wide}
	if one.from > base + 0.5:
		made.from = one.from - base - 0.3
	return made


static func _cells(corners: Array[Vector2]) -> Array[Vector2]:
	var path: Array[Vector2] = []
	for p in corners:
		path.append(p / TileKit.CELL)
	return path


static func _at(height: float) -> Callable:
	return func(_p: Vector2) -> float: return height


static func _kinds(kind: int) -> Callable:
	return func(_p: Vector2) -> int: return kind


## A trodden path from the mouth to the first wall.
static func _floor_kind(p: Vector2) -> int:
	var way := absf(p.y + 58.0 + 3.0 * sin(p.x * 0.16))
	return TilePaint.PATH if way < 1.7 and p.x < 109.0 else TilePaint.GRASS


func _dress() -> void:
	var grass := _kinds(TilePaint.GRASS)
	var all: Array[String] = ["tuft", "tuft", "fern", "flowers"]
	kit.strew(Rect2(86, -78, 24, 42), 45, TilePaint.GRASS, _floor_kind, _at(MOUTH), all)
	kit.strew(Rect2(112, -50, 22, 15), 26, TilePaint.GRASS, _floor_kind, _at(MOUTH), all)
	kit.strew(Rect2(115, -83, 18, 28), 30, TilePaint.GRASS, grass, _at(FIRST), all)
	kit.strew(Rect2(147, -59, 24, 6), 12, TilePaint.GRASS, grass, _at(SHELF), all)
	kit.strew(Rect2(156, -80, 13, 11), 12, TilePaint.GRASS, grass, _at(PILLAR), ["tuft", "tuft", "flowers"])
	kit.strew(Rect2(178, -77, 7, 40), 18, TilePaint.GRASS, grass, _at(BACK), all)
	kit.strew(Rect2(90, -32, 104, 5), 40, TilePaint.GRASS, grass, _at(RIM), all)
	for tree: Array in [[Vector3(104, MOUTH, -78), 1.1], [Vector3(99, MOUTH, -74.5), 0.7], [Vector3(121, MOUTH, -39), 0.9], [Vector3(130, MOUTH, -38), 0.6],
			[Vector3(119, FIRST, -80), 1.0], [Vector3(125, FIRST, -81), 0.7], [Vector3(182, BACK, -73), 0.8]]:
		kit.spruce(tree[0], tree[1])
	kit.birch(Vector3(108, MOUTH, -40), 1.0)
	kit.birch(Vector3(127, FIRST, -55), 0.8)
	# Bushes only where they are in nobody's way.
	for at: Vector3 in [Vector3(107, MOUTH, -76), Vector3(113, MOUTH, -37.5), Vector3(133, FIRST, -80), Vector3(181, BACK, -76.5), Vector3(100, RIM, -28), Vector3(140, RIM, -31), Vector3(195, RIM, -29)]:
		kit.loose.bush(at, 1.0)
	for one: Array in [[Vector3(93, MOUTH, -46), 1.3], [Vector3(141, CHASM, -72), 1.6], [Vector3(143, CHASM, -50), 1.1], [Vector3(150, CHASM, -46), 0.8], [Vector3(117, FIRST, -56), 0.9]]:
		kit.boulder(one[0], one[1])
