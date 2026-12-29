class_name MillYard
extends Node3D
## The ground of the sawmill: an open shelf of rock with the stream running through it, and
## things to climb about on at 1, 2, 3, 4 and 6 metres. No walls. All of it is a round: the
## slope or the log stack up to the bluff with the crane, a plank over to the gallery of the
## saw, another down to the terrace, and its slope back to the ground.
##
## Measures are from the middle of the yard, ORIGIN in the high basin. The shelf reaches from
## X -56 to 28 and from Z -40 to 28, and falls off steeply in front and on the right. Behind
## and on the left the rock of the map goes on.

const ORIGIN := Vector3(-48, 15, -112)
## How far down it goes in front, to the meadow.
const DROP := 7.5
## The stream: its middle as X, the level of its water, and the depth of its bed.
const STREAM := -28.0
const LEVEL := -1.2
const BED := -1.7
## Where he comes up onto it.
const WAY_IN := Vector3(8, 0, 26)

const BLUFF := 4.0
const CRAG := 6.0
const TERRACE := 2.0
const DECK := 1.0
const GALLERY := 3.0
## Middle of the saw on its deck.
const SAW := Vector3(6, DECK, -7.6)
const CRANE := Vector3(-10.4, BLUFF, -18.4)
## The way its arm points, and how far out it holds its load.
const ARM := Vector3(0.61, 0, 0.792)
const REACH := 9.24

var kit := TileKit.new()
## The water over the edge, only when the river runs.
var fall := Node3D.new()


func _ready() -> void:
	_shelf()
	_bluff()
	_terrace()
	_log_stack()
	_saw_frame()
	_crane()
	_planks()
	kit.works.done()
	_woods()
	_water()
	kit.commit(self)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		kit.shade(get_world_3d().direct_space_state)


# --- Ground ------------------------------------------------------------------------------

static func _bed(p: Vector2) -> float:
	return BED * (1.0 - smoothstep(1.4, 4.6, absf(p.x - STREAM + 0.5 * sin(p.y * 0.3))))


static func _kind(p: Vector2) -> int:
	var off := absf(p.x - STREAM)
	if off < 3.4:
		return TilePaint.STONE
	if off < 5.6 or p.x < STREAM:
		return TilePaint.FLOOR if p.x < STREAM - 9.0 else TilePaint.GRASS
	# Trodden from the way in, round the yard and to the saw.
	for line: Array in [[Vector2(8, 28), Vector2(6, 16), Vector2(5, 4), Vector2(6, -5)], [Vector2(5, 6), Vector2(-7, 3), Vector2(-17, -3)], [Vector2(5, 4), Vector2(14, -1), Vector2(22, 1)]]:
		for i in line.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p) < 1.7 + 0.5 * sin(p.x * 0.7 + p.y):
				return TilePaint.PATH
	if Vector2((p.x - 3.0) / 11.0, (p.y + 9.0) / 9.0).length() < 1.0:
		return TilePaint.SAND # Sawdust.
	return TilePaint.GRASS


func _shelf() -> void:
	kit.ground(Rect2i(-14, -10, 20, 16), _kind, _bed)
	# The edge in front and on the right.
	var wet := func(p: Vector2) -> bool: return absf(p.x - STREAM) < 5.0 and p.y > 20.0
	# It goes in a little under the rest, so that no gap shows between them.
	var top := func(p: Vector2) -> float: return _bed(p) - 0.25 * clampf(minf(24.0 - p.x, 24.0 - p.y), 0.0, 1.0)
	kit.cliff([Vector2(-14, 5.6), Vector2(-14, 7), Vector2(7, 7), Vector2(7, -10), Vector2(5.6, -10), Vector2(5.6, 5.6)], -DROP, top, _kind, [], wet)
	for area: Rect2 in [Rect2(-22, -38, 44, 60), Rect2(-55, -38, 22, 60)]:
		kit.strew(area, 60, TilePaint.GRASS, _kind, _bed, ["tuft", "tuft", "tuft", "flowers", "fern"])
	kit.strew(Rect2(-55, -38, 20, 62), 26, TilePaint.FLOOR, _kind, _bed, ["fern", "fern", "bush"])


func _bluff() -> void:
	var top := func(p: Vector2) -> float: return clampf((-p.y - 4.4) / 2.4, -0.12, BLUFF)
	var kinds := func(p: Vector2) -> int: return TilePaint.PATH if absf(p.x + 18.0) < 1.1 and p.y > -20.0 else TilePaint.GRASS
	kit.cliff([Vector2(-5, -8), Vector2(-5, -1), Vector2(-4, -1), Vector2(-4, -4), Vector2(-2, -4), Vector2(-2, -8)], 0.0, top, kinds)
	var high := func(_p: Vector2) -> float: return CRAG
	var grass := func(_p: Vector2) -> int: return TilePaint.GRASS
	kit.cliff([Vector2(-4.85, -7.85), Vector2(-4.85, -6.2), Vector2(-3, -6.2), Vector2(-3, -7.85)], BLUFF, high, grass)
	kit.strew(Rect2(-19, -31, 10, 14), 14, TilePaint.GRASS, func(p: Vector2) -> int: return -1 if p.x < -11.5 and p.y < -24.0 else kinds.call(p), top, ["tuft", "tuft", "flowers"])


func _terrace() -> void:
	var top := func(p: Vector2) -> float: return clampf(-p.y / 3.6, -0.12, TERRACE) if p.x > 19.5 else TERRACE
	var kinds := func(p: Vector2) -> int: return TilePaint.PATH if absf(p.x - 22.0) < 1.1 and p.y > -9.0 else TilePaint.GRASS
	kit.cliff([Vector2(4, -6), Vector2(4, -2), Vector2(5, -2), Vector2(5, 0), Vector2(6, 0), Vector2(6, -6)], 0.0, top, kinds)
	kit.strew(Rect2(17, -23, 6, 14), 10, TilePaint.GRASS, kinds, top, ["tuft", "tuft", "bush"])


# --- What the workers left -----------------------------------------------------------------

func _log_stack() -> void:
	kit.works.at(Vector3(-8, 0, -24), PI / 2.0)
	kit.works.log_steps(6.0)


func _saw_frame() -> void:
	kit.works.at(Vector3(6, 0, -9))
	kit.works.saw_floor()


func _crane() -> void:
	kit.works.at(CRANE, atan2(-ARM.z, ARM.x))
	kit.works.crane(0.9, REACH - 0.24, false)


## Where the rope of its load begins.
static func crane_tip() -> Vector3:
	return CRANE + ARM * REACH + Vector3.UP * (5.6 + (REACH - 0.24) * 0.3 - 0.9)


func _planks() -> void:
	for ends: Array in [[Vector3(-5.8, 3.03, -21.8), Vector3(2.8, GALLERY + 0.03, -11.4)], [Vector3(9.4, GALLERY + 0.03, -11.1), Vector3(17.2, TERRACE + 0.03, -13.4)]]:
		kit.works.at(ends[0])
		kit.works.timber_bridge(ends[1] - ends[0], 1.4)


func _woods() -> void:
	for tree: Vector3 in [Vector3(-52, -34, 1.0), Vector3(-45, -29, 0.8), Vector3(-53, -20, 1.1), Vector3(-47, -9, 0.9), Vector3(-53, 2, 1.0), Vector3(-46, 13, 0.85), Vector3(-53, 20, 1.1),
			Vector3(-3, -36, 0.9), Vector3(9, -36.5, 1.05), Vector3(24, -36, 0.95), Vector3(25, -27, 0.7)]:
		kit.spruce(Vector3(tree.x, 0, tree.y), tree.z)
	kit.birch(Vector3(-37, 0, 19), 1.0)
	kit.birch(Vector3(-20.6, 0, 20), 0.9)
	kit.oak(Vector3(-52, 0, -10), 0.8)
	kit.oak(Vector3(23, 0, 21), 0.8)
	for stone: Vector3 in [Vector3(-23.4, -30, 0.9), Vector3(-33, 5, 0.8), Vector3(12, 18, 0.8), Vector3(-20, 12, 0.7)]:
		kit.boulder(Vector3(stone.x, 0, stone.y), stone.z)


func _water() -> void:
	kit.water(self, Rect2i(-9, -10, 4, 17), LEVEL, _bed, func(_p: Vector2) -> Vector2: return Vector2(0.4, 0.12))
	kit.waterfall(fall, Vector3(STREAM, LEVEL + 0.05, 28.2), 4.0, -DROP)
	fall.visible = false
	add_child(fall)
