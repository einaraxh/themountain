class_name Showroom
extends Segment
## The tileset of act 1 to walk among: every piece in full size, packed together on a plain
## floor, in its final shape and paint. Not a map. L shows what they are called.
## Behind the start stands the large cliff. G steps through how it is built up.
##
## So far: ground, cliffs, loose rock, water, trees and the lift.

const PLAIN := TilePaint.PLAIN

const NAMES: Array[Array] = [
	["Grass", Vector3(-16, 1.6, 14)], ["Path", Vector3(-8, 1.6, 14)], ["Sand", Vector3(0, 1.6, 14)], ["Bare stone", Vector3(8, 1.6, 14)], ["Forest floor", Vector3(16, 1.6, 14)],
	["How they meet", Vector3(0, 2.2, 8)],
	["Rock", Vector3(-24, 6, -8)], ["Outer corner", Vector3(-20, 5.4, -4)], ["Inner corner", Vector3(-26, 5.4, -8)], ["Slope", Vector3(-30, 3.4, -3)],
	["Climbable, 4 m", Vector3(-16, 5.2, -4)], ["Climbable, 8 m", Vector3(-3.4, 9.2, -20)], ["Climbable, round a corner", Vector3(23, 9.2, -5)], ["Ledge, two climbs", Vector3(12, 5.4, -5)], ["Shelf", Vector3(10.5, 5.4, -18)],
	["Tufts, ferns, bushes", Vector3(-25.8, 2.4, 9.6)],
	["Waterfall", Vector3(4, 10, -18)], ["Stream", Vector3(4, 1.6, -4)], ["Shoreline", Vector3(32, 1.6, 8)],
	["Loose rock", Vector3(-23.2, 13.2, -16)], ["Climbable, 8 m", Vector3(-17, 13.2, -16)],
	["Spruce", Vector3(-33.5, 11.5, 8)], ["Oak", Vector3(-39.5, 10.5, 4.5)], ["Birch", Vector3(-37.5, 9.5, 14.5)], ["Lift", Vector3(34, 10.5, -14)],
	["Gate", Vector3(64, 15.5, -30)], ["Stone bridge", Vector3(63, 10.4, -19)], ["Timber bridge", Vector3(63, 10, -14)],
	["Saw", Vector3(59, 4.4, 0)], ["Log steps", Vector3(74, 4.4, -2)], ["Crane", Vector3(73.5, 8.4, 9.5)], ["Rack of logs", Vector3(50.4, 3, -4)], ["Water wheel", Vector3(39.2, 6, 10.5)], ["Stumps and logs", Vector3(52, 1.8, 7.5)],
	["Goblin huts", Vector3(76, 8.6, -10)], ["Palisade", Vector3(75, 4.6, -7)], ["Totem", Vector3(83, 5, -4.6)], ["Burrow", Vector3(71.8, 3, -11.5)],
	["Old cable lift", Vector3(37, 13.8, -31)], ["Rock arch", Vector3(-18, 21.5, -38)],
]

var kit := TileKit.new()

var _names := Node3D.new()
var _cliff: BigCliff


func _ready() -> void:
	RopeBase.forget_all()
	Zipline.forget_all()
	_floor()
	_slope_cliff()
	_upper_cliff()
	_fall_cliff()
	_ledge_cliff()
	_water()
	_trees()
	_lift()
	_built()
	_old_lift()
	kit.rock_arch(Vector3(-41, 0, -38.5), Vector3(4, 0, -38.5), 20.0)
	kit.commit(self)
	_cliff = BigCliff.new()
	add_child(_cliff)
	_name_them()
	super()
	hud.say("The showroom.   L: names of the pieces.   Behind you: the large cliff, G changes it", 8.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	kit.shade(get_world_3d().direct_space_state)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_L:
		_names.visible = not _names.visible
	elif event is InputEventKey and event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_G:
		hud.say(_cliff.step(player), 5.0)
	else:
		super(event)


func _name_them() -> void:
	add_child(_names)
	for entry in NAMES:
		var sign_ := Label3D.new()
		sign_.text = entry[0]
		sign_.position = entry[1]
		sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_.pixel_size = 0.016
		sign_.font_size = 48
		sign_.outline_size = 14
		sign_.no_depth_test = true
		_names.add_child(sign_)
	_names.hide()


# --- Ground ----------------------------------------------------------------------------------

## The stream comes out of the fall, runs forward and bends into the pond on the right.
static func _stream_x(z: float) -> float:
	return 4.0 + 0.7 * sin(z * 0.45)


static func _bed(p: Vector2) -> float:
	var y := 0.0
	if p.y > -21.5 and p.y < 5.0:
		var off := absf(p.x - _stream_x(p.y))
		var wide := lerpf(3.0, 1.6, smoothstep(-16.0, -11.0, p.y))
		y = -0.75 * (1.0 - smoothstep(wide * 0.45, wide * 1.15, off)) * (1.0 - smoothstep(1.5, 4.0, p.y))
	# A corner of the lake.
	var shore := Vector2((p.x - 32.0) / 9.0, (p.y - 9.0) / 7.0).length() + 0.08 * sin(p.x * 0.9) * cos(p.y * 0.7)
	return minf(y, -1.05 * (1.0 - smoothstep(0.35, 1.0, shore)))


static func _kind(p: Vector2) -> int:
	# The five by themselves.
	if p.y >= 11.5 and p.y <= 16.0 and absf(p.x) <= 20.0:
		return [TilePaint.GRASS, TilePaint.PATH, TilePaint.SAND, TilePaint.STONE, TilePaint.FLOOR][clampi(int((p.x + 20.0) / 8.0), 0, 4)]
	# How they meet: a path that winds through all of them.
	if p.y >= 5.0 and p.y < 11.5 and absf(p.x) <= 20.0:
		if absf(p.y - 8.0 - 1.3 * sin(p.x * 0.33)) < 1.2:
			return TilePaint.PATH
		var x := p.x + 1.5 * sin(p.y * 0.8)
		return TilePaint.GRASS if x < -9.0 else TilePaint.SAND if x < -1.0 else TilePaint.GRASS if x < 6.0 else TilePaint.STONE if x < 12.0 else TilePaint.FLOOR
	# Round the stream and the pond.
	if p.y > -21.0 and p.y < 5.0 and absf(p.x - _stream_x(p.y)) < 3.6:
		return TilePaint.STONE if _bed(p) < -0.1 else TilePaint.GRASS
	var shore := Vector2((p.x - 32.0) / 9.0, (p.y - 9.0) / 7.0).length()
	if shore < 1.45 and p.x > 21.0:
		return TilePaint.GRASS if shore > 1.12 + 0.12 * sin(p.x * 0.6) else TilePaint.SAND
	# Where the slope comes down.
	if Vector2(p.x + 30.0, p.y * 1.2).length() < 3.6 and p.y > -1.0:
		return TilePaint.PATH if absf(p.x + 30.0) < 1.1 else TilePaint.GRASS
	if Vector2(p.x + 34.0, p.y - 9.0).length() < 9.0:
		return TilePaint.FLOOR
	if Vector2((p.x - 34.0) / 11.0, (p.y + 13.0) / 8.0).length() < 1.0:
		return TilePaint.GRASS
	return _yard(p) if p.x > 45.0 else PLAIN


func _floor() -> void:
	kit.ground(Rect2i(-13, -13, 36, 18), _kind, _bed)
	kit.strew(Rect2(-19.5, 12.3, 7, 3), 8, TilePaint.GRASS, _kind, _bed, ["tuft", "tuft", "flowers"])
	kit.strew(Rect2(-20, 5, 27, 6), 22, TilePaint.GRASS, _kind, _bed, ["tuft", "tuft", "flowers", "fern"])
	kit.strew(Rect2(0, -15, 8, 20), 25, TilePaint.GRASS, _kind, _bed, ["tuft", "tuft", "fern", "flowers"])
	kit.strew(Rect2(21, -1, 23, 20), 28, TilePaint.GRASS, _kind, _bed, ["tuft", "tuft", "flowers", "bush"])
	kit.strew(Rect2(23, -21, 20, 7), 14, TilePaint.GRASS, _kind, _bed, ["tuft", "bush", "fern"])
	kit.strew(Rect2(-43, 1, 18, 17), 20, TilePaint.FLOOR, _kind, _bed, ["fern", "fern", "bush"])
	kit.loose.bush(Vector3(-25.8, 0, 9.6), 1.1)


# --- Cliffs -----------------------------------------------------------------------------------------

## An L of rock, with a slope up to it on the left and a climb in front.
func _slope_cliff() -> void:
	var top := func(p: Vector2) -> float:
		return clampf(-p.y / 2.0, -0.12, 4.0) if p.x < -27.0 else 4.0
	var kinds := func(p: Vector2) -> int: return TilePaint.PATH if absf(p.x + 30.0) < 1.1 and p.y > -13.0 else TilePaint.GRASS
	kit.cliff([Vector2(-8, -6), Vector2(-8, 0), Vector2(-7, 0), Vector2(-7, -2), Vector2(-5, -2), Vector2(-5, -1), Vector2(-3, -1), Vector2(-3, -6)], 0.0, top, kinds, [{"at": Vector2(-16, -4), "wide": 3.6}])
	kit.strew(Rect2(-31, -14.5, 18, 5), 14, TilePaint.GRASS, kinds, top, ["tuft", "tuft", "tuft", "fern", "flowers", "bush"])
	kit.boulder(Vector3(-11.4, 0, -1.6), 0.9)
	kit.boulder(Vector3(-13.6, 4, -13), 0.7)


## Eight metres more on top of that, back from the edge: loose rock beside a sound climb.
func _upper_cliff() -> void:
	var top := func(_p: Vector2) -> float: return 12.0
	var grass := func(_p: Vector2) -> int: return TilePaint.GRASS
	kit.cliff([Vector2(-6.8, -5.8), Vector2(-6.8, -4.1), Vector2(-3.4, -4.1), Vector2(-3.4, -5.8)], 4.0, top, grass,
			[{"at": Vector2(-23.2, -16.4), "wide": 4.6, "loose": true}, {"at": Vector2(-17.0, -16.4), "wide": 2.8}])
	kit.strew(Rect2(-26.5, -22.5, 12, 4.5), 10, TilePaint.GRASS, grass, top, ["tuft", "tuft", "fern", "bush"])


## Eight metres, with the fall down its middle, a tall climb and a shelf.
func _fall_cliff() -> void:
	var channel := func(p: Vector2) -> float: return 8.0 - 0.55 * (1.0 - smoothstep(1.0, 1.9, absf(p.x - 4.0))) * smoothstep(-31.5, -30.0, p.y)
	var wet := func(p: Vector2) -> bool: return absf(p.x - 4.0) < 1.9 and p.y > -22.0
	var kinds := func(p: Vector2) -> int: return TilePaint.STONE if absf(p.x - 4.0) < 1.5 and p.y > -30.5 else TilePaint.GRASS
	kit.cliff([Vector2(-2, -8), Vector2(-2, -5), Vector2(4, -5), Vector2(4, -8)], 0.0, channel, kinds, [{"at": Vector2(-3.6, -20), "wide": 3.6}], wet)
	kit.shelf(Vector3(10.5, 4.0, -19.8), Vector3.BACK, 4.4)
	kit.strew(Rect2(-7, -31, 22, 10), 22, TilePaint.GRASS, func(p: Vector2) -> int: return -1 if absf(p.x - 4.0) < 2.6 else TilePaint.GRASS, channel, ["tuft", "tuft", "fern", "bush"])
	for side: float in [-1.0, 1.0]:
		kit.boulder(Vector3(4.0 + side * 2.4, 7.9, -20.9), 0.75)
		kit.boulder(Vector3(4.0 + side * 2.6, -0.5, -17.2), 0.8)
	kit.boulder(Vector3(4.9, -0.75, -8.0), 0.55)


## Two climbs, one above the other: a ledge of four metres in front of a wall of eight. A third
## goes round the corner, and begins above the ground.
func _ledge_cliff() -> void:
	var high := func(_p: Vector2) -> float: return 8.0
	var low := func(_p: Vector2) -> float: return 4.0
	var grass := func(_p: Vector2) -> int: return TilePaint.GRASS
	kit.cliff([Vector2(2, -4), Vector2(2, -2), Vector2(4, -2), Vector2(4, -1), Vector2(6, -1), Vector2(6, -4)], 0.0, high, grass, [{"at": Vector2(12, -8), "wide": 3.0}, {"at": Vector2(23, -5), "wide": 6.0, "from": 0.7}])
	# Its other sides go into the rock behind.
	kit.cliff([Vector2(2.1, -2.6), Vector2(2.1, -1.1), Vector2(4.6, -1.1), Vector2(4.6, -2.6)], 0.0, low, grass, [{"at": Vector2(12, -4.4), "wide": 3.0}])
	kit.strew(Rect2(9.2, -15, 13, 5.4), 14, TilePaint.GRASS, grass, high, ["tuft", "tuft", "flowers", "bush"])
	kit.boulder(Vector3(16.6, 0, -2.4), 0.7)


# --- The rest -------------------------------------------------------------------------------------------

func _water() -> void:
	const LEVEL := -0.16
	kit.water(self, Rect2i(-1, -5, 4, 7), LEVEL, _bed, func(p: Vector2) -> Vector2:
		var at_fall := 1.0 - smoothstep(0.8, 2.6, Vector2(p.x - 4.0, (p.y + 18.4) * 0.8).length())
		return Vector2(0.35, 0.1 + 0.75 * at_fall))
	kit.water(self, Rect2i(5, 0, 6, 5), LEVEL, _bed, func(_p: Vector2) -> Vector2: return Vector2.ZERO)
	kit.waterfall(self, Vector3(4.0, 7.85, -19.7), 2.5, LEVEL, 11.0)


## A grove, and some up on the cliffs, where they show how tall everything is.
func _trees() -> void:
	kit.spruce(Vector3(-33.5, 0, 8), 1.0)
	kit.spruce(Vector3(-29, 0, 12), 0.5)
	kit.spruce(Vector3(-31.5, 0, 14.5), 0.8)
	kit.oak(Vector3(-39.5, 0, 4.5), 1.0)
	kit.birch(Vector3(-37.8, 0, 13.6), 1.0)
	kit.birch(Vector3(-36.2, 0, 15.6), 0.8)
	kit.birch(Vector3(-27.6, 0, 7.4), 0.9)
	kit.oak(Vector3(-14.8, 4, -8.2), 0.8)
	kit.birch(Vector3(-15.6, 12, -20.4), 0.85)
	kit.spruce(Vector3(-24.6, 12, -20.8), 0.7)
	kit.spruce(Vector3(-4.6, 8, -28.6), 1.0)
	kit.spruce(Vector3(-1.4, 8, -29.6), 0.7)
	kit.birch(Vector3(12.6, 8, -27.5), 1.0)
	kit.oak(Vector3(25.4, 0, 14.8), 1.05)
	kit.spruce(Vector3(27.5, 0, -18.5), 0.9)


func _lift() -> void:
	var works := kit.works
	works.at(Vector3(33, -0.1, -14))
	works.lift(true, 0.0)
	works.done()
	# A way on board for whoever pushes a load.
	kit.b.paint(ConceptWorks.GRAY_WOOD)
	kit.b.deck(Vector3(42.7, -0.02, -14), Vector3(39.86, 0.9, -14), 2.0)


## The right half: the gate, seen under two bridges, the sawmill, and goblins on the rock.
func _built() -> void:
	var works := kit.works
	var grass := func(_p: Vector2) -> int: return TilePaint.GRASS
	var stone := func(_p: Vector2) -> int: return TilePaint.STONE
	var eight := func(_p: Vector2) -> float: return 8.0
	kit.cliff([Vector2(12.5, -11), Vector2(12.5, -7.9), Vector2(19.5, -7.9), Vector2(19.5, -11)], 0.0, func(_p: Vector2) -> float: return 16.0, grass)
	works.at(Vector3(64, 0, -31.2))
	works.great_gate()
	kit.cliff([Vector2(12, -5.5), Vector2(12, -3), Vector2(14, -3), Vector2(14, -5.5)], 0.0, eight, grass, [{"at": Vector2(52, -12), "wide": 3.4}])
	kit.cliff([Vector2(17.5, -5.5), Vector2(17.5, -3), Vector2(20, -3), Vector2(20, -5.5)], 0.0, eight, stone)
	works.at(Vector3(55.4, 7.95, -19.2))
	works.stone_bridge(Vector3(15.2, 0, 0), 2.6, 8.4)
	works.at(Vector3(56.2, 8.15, -14.4))
	works.timber_bridge(Vector3(13.6, 0, 0.2), 2.0)

	works.at(Vector3(59, 0, 0.5), 0.06)
	works.saw_floor()
	works.at(Vector3(59, 1.0, 1.2), 0.06)
	works.saw_bench()
	works.at(Vector3(74, 0, -4.4), 0.04)
	works.log_steps()
	works.at(Vector3(73.5, 0, 11.0), PI - 0.2)
	works.crane(4.4, 9.0)
	works.at(Vector3(50.4, 0, -4.0))
	works.rack()
	for i in 5:
		works.at(Vector3(50.4, 0, -4.0) + ConceptWorks.rack_place(i))
		works.rack_log()
	works.at(Vector3(39.2, 2.2, 10.5))
	works.water_wheel(3.0, 4.4)
	works.at(Vector3(51.5, 0, 6), 0.4)
	works.stump(1.0)
	works.at(Vector3(49.4, 0, 8.6), 1.4)
	works.stump(0.75)
	works.at(Vector3(55, 0, 9.4), 0.35)
	works.fallen_log()

	works.at(Vector3(75, 4.0, -10.4))
	works.perch()
	works.at(Vector3(81.4, 5.2, -15.5), PI / 2)
	works.perch()
	works.at(Vector3(77.4, 0, -10.2))
	works.hut()
	works.at(Vector3(71.8, 0, -12.0))
	works.burrow_mouth()
	works.at(Vector3(69.4, 0, -7.0), 0.05)
	works.palisade(12.0, 4.0)
	works.at(Vector3(83, 0, -4.6), 0.3)
	works.totem()
	works.done()


## The first lift of act 1, in the parts it is moved by.
func _old_lift() -> void:
	const FOOT := Vector3(37, 0, -31)
	const DECK := FOOT + Vector3(0, ConceptWorks.CABLE - ConceptWorks.HANGS, 6.5)
	kit.works.at(FOOT)
	kit.works.ski_station(true)
	kit.works.at(FOOT + Vector3(-2.6, 0, 0.2))
	kit.works.ski_gear()
	kit.works.done()
	for part: Array in [[&"ski_wheel", FOOT + ConceptWorks.BIG_AXLE], [&"ski_trolley", DECK + Vector3.UP * ConceptWorks.HANGS], [&"ski_platform", DECK]]:
		var node := TileKit.piece(func(works: ConceptWorks) -> void: works.call(part[0]))
		node.position = part[1]
		add_child(node)
	kit.b.paint(ConceptWorks.IRON)
	kit.b.rope(FOOT + Vector3(0, ConceptWorks.CABLE, -6), FOOT + Vector3(0, ConceptWorks.CABLE, 11), 0.04)


## Trodden earth and moss for what is built.
static func _yard(p: Vector2) -> int:
	if Vector2((p.x - 62.0) / 17.0, (p.y - 4.0) / 10.0).length() < 1.0:
		return TilePaint.PATH if absf(p.y - 5.0 - sin(p.x * 0.3)) < 2.4 else TilePaint.FLOOR
	if absf(p.x - 64.0) < 5.0 and p.y > -33.0 and p.y < -8.0:
		return TilePaint.PATH if absf(p.x - 64.0 - 0.6 * sin(p.y * 0.5)) < 2.2 else TilePaint.GRASS
	if p.x > 69.0 and p.y > -12.0 and p.y < -4.0:
		return TilePaint.PATH
	return PLAIN
