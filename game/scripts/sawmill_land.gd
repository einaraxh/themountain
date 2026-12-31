@tool
class_name SawmillLand
extends HighBasinLand
## The sawmill from the high basin, to fight in. Same places and heights as there, so it
## can go back in. The mill has its own copy here, because this one will be changed often.
## Three ways in: the gate in front, the log chute up the stream, and round over the bluff.

## The big nest lies in the middle, on the saw floor. The others lie in a ring round it, in
## this order: in the yard, on the front wall, by the shed, on the shed, on the tower, on
## the loft and on the landing. Each can rebuild the ones next to it.
const HEART := Vector3(-58, 17.5, -127)
const EGGS: Array[Vector3] = [Vector3(-50, 15, -104), Vector3(-74.5, 21, -87), Vector3(-89, 15, -110), Vector3(-90, 21, -130), Vector3(-61.2, 28, -146.6), Vector3(-33, 22.5, -146), Vector3(-28.7, 18.5, -128)]
## Where the threads have to go round something: to the middle, and to the next nest.
const THREAD_BENDS := {3: Vector3(-75.5, 24.0, -128)}
const RING_BENDS := {2: Vector3(-89, 23.0, -121), 5: Vector3(-31, 24.5, -137)}

## Down from the lift's plateau, so that one can change one's mind.
const BACK_RAMP: Array[Vector3] = [Vector3(-17, 11.05, -71), Vector3(-24, 10.0, -67), Vector3(-31, 8.6, -63), Vector3(-39, 7.4, -59)]
## Round over the bluff, in three climbs, and down to the ledge over the tower.
const BLUFF_RAMPS: Array[Array] = [
	[Vector3(60, 7.6, -111), Vector3(52, 11.4, -117), Vector3(45, 15.05, -122), Vector3(41, 15.06, -124.5)],
	[Vector3(37, 14.95, -134), Vector3(28, 19.9, -134.5), Vector3(19.3, 25.05, -134.5), Vector3(14, 25.06, -134)],
	[Vector3(13, 24.95, -126), Vector3(5, 27.6, -126), Vector3(-2, 30.6, -131), Vector3(-4, 34.06, -140.5), Vector3(-6, 34.07, -148)],
	[Vector3(-51, 34.05, -168), Vector3(-53, 34.06, -161.5), Vector3(-56, 31.4, -156.5), Vector3(-57, 31.06, -153.5)],
]
## Red cloth on a pole stands where each way begins.
const FLAGS: Array[Vector2] = [Vector2(-35.5, -80), Vector2(-71, -67), Vector2(57, -107), Vector2(-46, -165)]
const RED := Color(0.72, 0.16, 0.12)

## Only the sawmill, its ways in and its ramps, for a map that has its own ground. Set both
## before it goes into the tree, and put it at the same origin as `ground`, which has to be
## built by then. That map should leave out `_sawmill()` of its own, and trees where
## `on_a_ramp()` says so.
var alone := false
var ground: HighBasinLand


func rebuild() -> void:
	_queued = false
	_noise.seed = shape_seed
	_noise.frequency = 0.02
	_rng.seed = shape_seed
	if alone:
		_rebuild_alone()
		return
	_plan_stream()
	var meadow := FacetBuilder.new(shape_seed)
	_build_meadow(meadow)
	_ground_faces.create_from_faces(meadow._verts)
	var rock := FacetBuilder.new(shape_seed)
	for block in ROCKS:
		_rock(rock, block)
	_beds(rock)
	_ramp(rock, STAGE_RAMP, 6.0, 0.0)
	_ramp(rock, MILL_RAMP, 6.0, 0.0)
	_own_ramps(rock)
	var build := FacetBuilder.new(shape_seed)
	_find_faces([meadow, rock])
	_sawmill(build)
	_ways_in(build)
	_find_faces([meadow, rock, build])
	meadow.commit(_part("Ground"))
	rock.commit(_part("Rock"))
	build.commit(_part("Buildings"))
	_build_water()
	_build_trees()


func _rebuild_alone() -> void:
	var rock := FacetBuilder.new(shape_seed)
	_own_ramps(rock)
	var build := FacetBuilder.new(shape_seed)
	_find_faces([rock])
	_sawmill(build)
	_ways_in(build)
	_find_faces([rock, build])
	rock.commit(_part("Rock"))
	build.commit(_part("Buildings"))


func _own_ramps(rock: FacetBuilder) -> void:
	_ramp(rock, BACK_RAMP, 5.0, 0.0)
	for ramp: Array in BLUFF_RAMPS:
		_ramp(rock, Array(ramp, TYPE_VECTOR3, &"", null), 4.5, 0.0)


func surface(x: float, z: float) -> float:
	var own := super(x, z)
	return maxf(own, ground.surface(x, z)) if alone and ground else own


static func on_a_ramp(p: Vector2, room := 5.0) -> bool:
	for ramp: Array in BLUFF_RAMPS + [BACK_RAMP]:
		for i in ramp.size() - 1:
			var a := Vector2(ramp[i].x, ramp[i].z)
			var b := Vector2(ramp[i + 1].x, ramp[i + 1].z)
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < room:
				return true
	return false


## None in the middle of a way up.
func _tree(wood: FacetBuilder, foot: Vector3, size: float) -> void:
	if not on_a_ramp(Vector2(foot.x, foot.z)):
		super(wood, foot, size)


## The log chute, the ways out of the channel, and the flags.
func _ways_in(build: FacetBuilder) -> void:
	_origin = Vector3.ZERO
	_paint(build, TIMBER)
	_beam(build, Vector3(-76, 5.73, -67), Vector3(-76, 13.75, -85.5), 3.6, 0.5)
	_beam(build, Vector3(-76, 13.75, -85.5), Vector3(-76, 13.2, -91), 3.6, 0.5)
	for side: float in [-1.9, 1.9]:
		_beam(build, Vector3(-76 + side, 6.13, -67), Vector3(-76 + side, 14.15, -85.5), 0.3, 0.9)
	_beam(build, Vector3(-78, 13.1, -112), Vector3(-72.3, 15.04, -112), 3.4, 0.4)
	_beam(build, Vector3(-72.4, 15.04, -112), Vector3(-70, 15.03, -112), 3.4, 0.4)
	_beam(build, Vector3(-74, 13.1, -119.8), Vector3(-79.7, 15.04, -119.8), 3.0, 0.4)
	_beam(build, Vector3(-79.6, 15.04, -119.8), Vector3(-82, 15.03, -119.8), 3.0, 0.4)
	for flag in FLAGS:
		var foot := on(flag)
		_paint(build, TIMBER)
		_block(build, foot + Vector3(-0.15, -1, -0.15), foot + Vector3(0.15, 6.5, 0.15))
		_paint(build, RED)
		_block(build, foot + Vector3(0.15, 4.2, -0.05), foot + Vector3(1.7, 6.3, 0.05))


## Origin of the numbers as in the high basin: MILL is added, and the yard is at 12 m.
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
	# A landing half up the way to the loft.
	_paint(build, TIMBER)
	_block(build, Vector3(82.6, 15.1, -131.5), Vector3(88, 15.5, -124.5))
	_block(build, Vector3(86, YARD - 0.5, -126), Vector3(87, 15.2, -125))
	_origin = Vector3.ZERO
