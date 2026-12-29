@tool
class_name HighActLand
extends HighBasinLand
## The land of the new act 1: the high basin, with a yard for the goblins hollowed out of
## the rock behind the cleft. The sawmill and the great wall are not made here. They are
## parts of their own, SawmillLand and WallLand, laid beside this one with the same origin.

const YARD_FLOOR := 8.0
## Where the clan's great door stands.
const DOOR := Vector3(143, 0, -169.5)
const DOOR_ROCK := 11.5
const DOOR_RAMP: Array[Vector3] = [Vector3(137, 7.6, -147), Vector3(138, 9.6, -154), Vector3(139, 11.55, -161), Vector3(139.5, 11.56, -165)]
## In the way in, where the goblins turn back.
const MOUTH := Vector3(84, 0, -110)
## The heap of iron, and what lies on it.
const HEAP := Vector3(133.5, DOOR_ROCK, -166.5)
## Holes they crawl out of: X, Z and which way they face.
const HOLES: Array[Vector3] = [Vector3(152, -165.5, 0.5), Vector3(126.5, -168, -0.6), Vector3(158.5, -147, 1.5), Vector3(159.5, -128, 1.5), Vector3(146, -108.5, 0.0), Vector3(129, -108.5, 0.0), Vector3(116.5, -121, -1.2), Vector3(114.5, -152, -2.4), Vector3(104, -139.5, -2.4)]
## Middle of a hut, how it is turned, and its size.
const HUTS: Array[Array] = [
	[Vector3(160, 15, -137), PI / 2.0, Vector3(9, 5, 5)], [Vector3(160, 21, -123), PI / 2.0, Vector3(7, 5, 5)], [Vector3(121, 13, -107), 0.0, Vector3(7, 5, 5)],
	[Vector3(137, 17, -107), 0.0, Vector3(10, 5, 6)], [Vector3(152, 12, -107.5), 0.0, Vector3(6, 4, 5)], [Vector3(157, 17, -167), 0.6, Vector3(7, 5, 6)],
	[Vector3(125, 18, -172), -0.5, Vector3(6, 5, 5)], [Vector3(112, 16, -118), 1.9, Vector3(6, 4, 4)],
]


func _rocks() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for block in ROCKS:
		var outline: Array = block.outline
		if outline[0] == Vector2(98, -104):
			continue # It filled the place where the yard is now.
		if outline[0] == Vector2(162, -165):
			block = block.duplicate()
			block.outline = [Vector2(178, -170), Vector2(177, -120), Vector2(186, -100)] + outline.slice(3)
			block.lean = 0.10
		elif outline[0] == Vector2(74, -122):
			block = block.duplicate()
			block.erase("pale")
		all.append(block)
	all.append_array([
		# A spur that hides the yard from the meadow.
		{"top": 30.0, "lean": 0.04, "cover": "stone", "outline": [Vector2(98, -97), Vector2(96, -105), Vector2(99, -115), Vector2(106, -124), Vector2(113, -127), Vector2(116, -120), Vector2(114, -108), Vector2(116, -97)]},
		{"top": 52.0, "lean": 0.03, "cover": "stone", "outline": [Vector2(123.8, -175.7), Vector2(131, -189), Vector2(178, -186), Vector2(180, -166), Vector2(164, -163), Vector2(156, -171), Vector2(134, -174.5)]},
		{"top": 60.0, "lean": 0.03, "cover": "stone", "outline": [Vector2(163, -92), Vector2(162, -122), Vector2(166, -168), Vector2(182, -168), Vector2(184, -92)]},
		{"top": DOOR_ROCK, "rough": 0.3, "cover": "stone", "outline": [Vector2(123, -178), Vector2(166, -178), Vector2(166, -163), Vector2(150, -161), Vector2(134, -161), Vector2(123, -167)]},
	] as Array[Dictionary])
	return all


func rebuild() -> void:
	super()
	for title: String in ["Ground", "Rock", "Buildings"]:
		_part(title).add_to_group(&"walkable")


# --- Parts of their own ---------------------------------------------------------------

func _sawmill(_build_with: FacetBuilder) -> void:
	pass


func _face(_rock_with: FacetBuilder) -> void:
	pass


## The lift is a part of its own as well. This is only when the ground is known, which the
## goblins' holes need.
func _lift(build: FacetBuilder) -> void:
	for hole in HOLES:
		var at := Transform3D(Basis(Vector3.UP, hole.z), on(Vector2(hole.x, hole.y)))
		if at.origin.y > 20.0:
			at.origin.y = YARD_FLOOR
		_paint(build, DARK)
		build.box(at * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -0.4)), Vector3(2.0, 1.5, 1.4))
		_paint(build, GOBLIN.darkened(0.2))
		for side: float in [-1.2, 1.2]:
			build.box(at * Transform3D(Basis(Vector3.BACK, side * 0.1), Vector3(side, 0.8, 0.2)), Vector3(0.4, 2.2, 0.5))
		build.box(at * Transform3D(Basis(Vector3.BACK, 0.08), Vector3(0, 1.8, 0.2)), Vector3(3.2, 0.45, 0.7))


func _build_marks() -> void:
	pass


func _other_buildings(_build_with: FacetBuilder) -> void:
	pass


## The lake goes on to the horizon, where the model stopped at its edge.
func _build_water() -> void:
	super()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(6000, 6000)
	var lake := _mesh_part("Lake")
	lake.mesh = sheet
	lake.position.y = -0.02
	var bed := _mesh_part("LakeBed")
	bed.mesh = sheet
	bed.position.y = -9.0
	var mud := StandardMaterial3D.new()
	mud.albedo_color = LAKE_BED.darkened(0.45)
	bed.material_override = mud


## Not where a ramp of the sawmill or a building stands.
func _tree(wood: FacetBuilder, foot: Vector3, size: float) -> void:
	if not SawmillLand.on_a_ramp(Vector2(foot.x, foot.z)) and not in_yard(foot):
		super(wood, foot, size)


## The goblins' yard, and the door that is not theirs.
func _cleft(build: FacetBuilder) -> void:
	_ramp(build, DOOR_RAMP, 6.0, 0.0)
	var gate := Transform3D(Basis.IDENTITY, DOOR)
	_paint(build, MASONRY.darkened(0.12))
	for side: float in [-8.0, 8.0]:
		build.box(gate * Transform3D(Basis.IDENTITY, Vector3(side, 21, -0.5)), Vector3(4, 34, 5))
	build.box(gate * Transform3D(Basis.IDENTITY, Vector3(0, 36, -0.5)), Vector3(22, 5, 6))
	_paint(build, DARK)
	build.box(gate * Transform3D(Basis.IDENTITY, Vector3(0, 20, 0.3)), Vector3(13, 28, 2))
	_paint(build, DARK.lightened(0.25))
	build.box(gate * Transform3D(Basis.IDENTITY, Vector3(0, 20, 1.4)), Vector3(0.6, 27, 0.4))
	# Marks of all they have tried on it.
	_paint(build, GOBLIN)
	for mark: Vector3 in [Vector3(-3.2, 14.5, 0.3), Vector3(2.4, 13.6, -0.5), Vector3(4.2, 15.8, 0.9), Vector3(-1.6, 16.6, -0.2)]:
		build.box(gate * Transform3D(Basis(Vector3.BACK, mark.z), Vector3(mark.x, mark.y, 1.35)), Vector3(2.0, 0.25, 0.1))
	_beam(build, Vector3(133, DOOR_ROCK + 0.7, -162.5), Vector3(141.5, DOOR_ROCK + 2.0, -167), 1.2, 1.2) # The ram.
	# Two rough fences across the way in, open on one side and then on the other.
	for fence: Array in [[Vector2(100, -121), Vector2(95, -126.5)], [Vector2(113, -139), Vector2(119, -131)], [Vector2(124, -152), Vector2(131, -144)], [Vector2(146, -140), Vector2(155, -138)]]:
		var from: Vector2 = fence[0]
		var to: Vector2 = fence[1]
		var count := roundi(from.distance_to(to) / 1.4)
		for i in count + 1:
			var p := from.lerp(to, float(i) / count)
			_paint(build, GOBLIN * _rng.randf_range(0.8, 1.15))
			build.box(Transform3D(Basis(Vector3.UP, atan2(from.y - to.y, to.x - from.x)) * Basis(Vector3.BACK, _rng.randf_range(-0.14, 0.14)), Vector3(p.x, YARD_FLOOR + 2.0 + _rng.randf_range(0.0, 1.4), p.y)), Vector3(1.1, 6.5, 0.7))
	for hut: Array in HUTS:
		_paint(build, GOBLIN * _rng.randf_range(0.85, 1.1))
		var place := Transform3D(Basis(Vector3.UP, hut[1]) * Basis(Vector3.BACK, _rng.randf_range(-0.1, 0.1)), hut[0])
		var size: Vector3 = hut[2]
		build.box(place, size)
		_paint(build, TIMBER)
		build.box(place.translated_local(Vector3(0, -size.y / 2.0, 0)), Vector3(size.x + 1.8, 0.5, size.z + 2.6))
		_paint(build, BONE)
		build.box(place.translated_local(Vector3(0, size.y / 2.0 + 0.9, 0)), Vector3(0.4, 2.4, 0.4))
	# Gangways high above the yard.
	_paint(build, TIMBER)
	_beam(build, Vector3(121, 14.5, -110), Vector3(137, 14.5, -110), 1.6, 0.4)
	_beam(build, Vector3(141, 14.6, -110), Vector3(158, 18.4, -121), 1.6, 0.4)
	_beam(build, Vector3(158, 18.4, -123), Vector3(158, 12.6, -136), 1.6, 0.4)
	_lump(build, HEAP + Vector3(-1.5, 0.4, -1.6), Vector3(3.0, 1.6, 2.2), DARK.lightened(0.35))
	_lump(build, HEAP + Vector3(1.8, 0.2, -2.0), Vector3(1.8, 1.1, 1.6), GOBLIN.darkened(0.2))


## Where a goblin comes out of the ground.
func hole(which: int) -> Transform3D:
	var spot := HOLES[which]
	var out := Basis(Vector3.UP, spot.z)
	var at := Vector2(spot.x, spot.y) + Vector2(out.z.x, out.z.z) * 1.6
	return Transform3D(out, on(at, 0.1))


static func in_yard(p: Vector3) -> bool:
	return p.y < 40.0 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), PackedVector2Array([Vector2(84, -104), Vector2(80, -118), Vector2(99, -136), Vector2(114, -153), Vector2(122, -180), Vector2(168, -180), Vector2(168, -104), Vector2(118, -104), Vector2(106, -126), Vector2(98, -116), Vector2(95, -104)]))
