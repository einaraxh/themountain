@tool
class_name ConceptLand
extends ModelLand
## All of act 1 in one small place: each kind of ground, how they meet, and each
## structure once. It is where the shapes are settled before the real map gets them, so
## distances are squeezed together but everything on the ground is in its true size (the
## dwarf is 1.3 m tall). The structures are in ConceptWorks (scripts/concept_works.gd).
## North (-Z) is inland, the lake is in the south and the mountain in the east. Metres.
##
## The ground follows a few rules:
## - rock is tall splits with a few large faces, never a crumpled wall;
## - grass lies on top as a thick turf that hangs over the edge in tongues;
## - pale rock is where a split has fallen off: fresh, smooth, and good for pitons;
## - on the mountain, snow lies only where a face looks up.

@export var shape_seed := 5: set = _set_shape_seed

const BOARD := Rect2(-56, -42, 118, 72)
const FLOOR := -6.0

const STAGE := 7.5
const SHELF := 9.0
const BLUFF := 19.0
const ENTRANCE := 9.0
const HEATH := 27.0

const GRASS := Color(0.36, 0.52, 0.23)
const GRASS_DEEP := Color(0.29, 0.45, 0.21)
const GRASS_LIP := Color(0.26, 0.40, 0.18)
const HEATHER := Color(0.55, 0.54, 0.29)
const HEATHER_DEEP := Color(0.50, 0.44, 0.31)
const HEATHER_LIP := Color(0.40, 0.37, 0.21)
const NEEDLES := Color(0.27, 0.35, 0.20)
const SAND := Color(0.78, 0.71, 0.55)
const WET_SAND := Color(0.60, 0.54, 0.42)
const GRAVEL := Color(0.56, 0.55, 0.51)
const LAKE_BED := Color(0.30, 0.42, 0.40)
const EARTH := Color(0.55, 0.43, 0.29)
const EARTH_WORN := Color(0.62, 0.50, 0.35)
const SAWDUST := Color(0.72, 0.60, 0.40)
const ROCK := Color(0.42, 0.43, 0.45)
const ROCK_TOP := Color(0.55, 0.55, 0.53)
const WALL := Color(0.29, 0.30, 0.35)
const PALE := Color(0.78, 0.75, 0.68)
const MOUNTAIN := Color(0.44, 0.49, 0.60)
const SNOW := Color(0.93, 0.95, 0.98)
const CUT := Color(0.34, 0.27, 0.22)
const LEAF := Color(0.42, 0.55, 0.22)
const SPRUCE := Color(0.17, 0.34, 0.24)

## Plateaus: height, outline, and what kind.
## "rock" is the colour of the walls, "wide" how broad the splits are, "turf" what lies on
## top: grass, needles, heath or none.
const PLATEAUS := {
	"terrace": {"top": 5.4, "turf": "grass", "wide": 2.2, "outline": [Vector2(-47, -10), Vector2(-46, -1), Vector2(-40, 2.5), Vector2(-35.5, -0.5), Vector2(-35.5, -12), Vector2(-47, -14)]},
	"stage": {"top": STAGE, "turf": "grass", "wide": 2.4, "outline": [Vector2(-8.5, -10), Vector2(-6, -4), Vector2(0, -2.2), Vector2(6, -3.5), Vector2(8.6, -8), Vector2(7.5, -15), Vector2(-1, -17.5), Vector2(-7.5, -15)]},
	"shelf_left": {"top": SHELF, "turf": "grass", "wide": 2.8, "outline": [Vector2(-49, -34), Vector2(-49, -14), Vector2(-42, -11.5), Vector2(-34.6, -12.5), Vector2(-34.6, -35)]},
	"shelf": {"top": SHELF, "turf": "grass", "wide": 2.8, "outline": [Vector2(-29.4, -35), Vector2(-29.4, -12.5), Vector2(-23, -10.5), Vector2(-16.5, -12), Vector2(-13, -16), Vector2(-12.5, -24), Vector2(-9, -28), Vector2(-9, -35)]},
	"crane_rock": {"top": 13.5, "turf": "grass", "wide": 1.9, "outline": [Vector2(-19.5, -33), Vector2(-19.5, -28.5), Vector2(-17, -26), Vector2(-13.5, -26.5), Vector2(-12, -29), Vector2(-12.5, -33.5)]},
	"left_wall": {"top": BLUFF, "turf": "needles", "rock": WALL, "wide": 4.2, "jut": 1.6, "outline": [Vector2(-56, -42), Vector2(-34.8, -42), Vector2(-34.8, -34), Vector2(-42, -33.5), Vector2(-47, -28), Vector2(-47.5, -14), Vector2(-49, -3), Vector2(-48, 8), Vector2(-50, 17), Vector2(-56, 19)]},
	"bluff": {"top": BLUFF, "turf": "needles", "wide": 3.6, "outline": [Vector2(-29.2, -42), Vector2(-29.2, -34), Vector2(-20, -34), Vector2(-10, -32), Vector2(0, -30), Vector2(8, -26), Vector2(11, -30), Vector2(11.4, -42)]},
	"landing": {"top": 20.0, "turf": "none", "wide": 2.6, "outline": [Vector2(22.4, -42), Vector2(22, -31), Vector2(21.8, -23), Vector2(26, -20.5), Vector2(31, -23), Vector2(31, -42)]},
	"entrance": {"top": ENTRANCE, "turf": "grass", "wide": 2.8, "outline": [Vector2(20.5, -14), Vector2(19.5, -6), Vector2(20.5, 2), Vector2(25, 8), Vector2(38, 10), Vector2(38, -19), Vector2(27, -19.5)]},
	"heath": {"top": HEATH, "turf": "heath", "wide": 3.4, "outline": [Vector2(39, -23), Vector2(37.5, -14), Vector2(39, -5), Vector2(38, 4), Vector2(41, 12), Vector2(48, 15.5), Vector2(62, 14), Vector2(62, -23)]},
}

## Slopes that can be walked with a load on the back: points with X, height and Z, and
## how broad they are.
const SLOPES: Array[Dictionary] = [
	{"wide": 2.2, "line": [Vector3(12.8, 3.2, -8), Vector3(12.6, 4.9, -14), Vector3(9.4, 7.1, -17.2), Vector3(7.2, 7.62, -15.8), Vector3(3.5, 7.6, -12.5)]},
	{"wide": 2.2, "line": [Vector3(9, 2.6, 0), Vector3(14, 4.8, -0.5), Vector3(17.4, 7.9, -2.2), Vector3(19.4, 9.12, -3.0), Vector3(24, 9.1, -4)]},
	{"wide": 4.6, "line": [Vector3(15, 3.4, -13), Vector3(16, 4.2, -20), Vector3(16.8, 5.6, -28), Vector3(16.8, 6.0, -41)]},
]

## Trodden ground: line and half its width.
const PATHS: Array[Array] = [
	[1.15, Vector2(0.5, 11), Vector2(2, 6), Vector2(6, 2), Vector2(9, -0.5), Vector2(11, -4), Vector2(12.8, -8.5), Vector2(12.4, -14.4), Vector2(9.2, -17.3), Vector2(5.5, -15.5), Vector2(3, -12)],
	[1.0, Vector2(9, -0.5), Vector2(14, -0.6), Vector2(17.4, -2.2), Vector2(24, -4), Vector2(30, -3.5)],
	[1.0, Vector2(12.8, -8.5), Vector2(14.6, -13.5), Vector2(15.8, -20), Vector2(16.8, -30), Vector2(16.8, -36)],
	[0.7, Vector2(6, 2), Vector2(-4, 1.5), Vector2(-14, 4.0), Vector2(-23, 5)],
	[1.0, Vector2(-7, -12), Vector2(-3, -11)],
]

## Over the edge of the bluff, through the mill and down to the lake: X, level and Z.
const STREAM: Array[Vector3] = [Vector3(-32, 3.4, -12), Vector3(-31.5, 3.3, -7), Vector3(-29, 3.1, -3), Vector3(-26.2, 2.9, 0.4), Vector3(-25.6, 1.3, 1.6), Vector3(-23.5, 1.1, 5), Vector3(-24, 0.35, 8), Vector3(-23.4, 0.0, 10.4)]
const STREAM_WIDE := 3.4
const MILL_RACE := 7.7

const LIFT := Vector3(-0.5, STAGE, -9)
const LIFT_TOP := Vector3(46, HEATH, -5)
const SAW := Vector3(-22.5, SHELF, -21.5)
const STACK := Vector3(-25, SHELF, -29.5)
const CRANE := Vector3(-16, 13.5, -29.8)
const BRIDGE := Vector3(10, BLUFF, -29)
const PILLAR := Vector3(31.0, 18.5, -9.5)
## Wide landings on the way up the wall: middle, half the width along Z, and depth.
const LANDINGS: Array[Array] = [[Vector3(35.6, 14.0, -13.5), 3.4, 4.0], [Vector3(35.4, 21.5, 2.0), 4.6, 4.4]]

## Normal eggs, and the ones to keep away from.
const EGGS: Array[Vector2] = [Vector2(-27.5, -15), Vector2(-26.2, -14.2), Vector2(-16.5, -16), Vector2(-15.2, -20), Vector2(-20, -26.8), Vector2(-28, -24.6), Vector2(-38, -17), Vector2(-39.2, -15.8), Vector2(-45.5, -19), Vector2(-37, -29), Vector2(-14, -28), Vector2(-43, -28.0)]
const TOXIC_EGGS: Array[Vector2] = [Vector2(-18.4, -14.4), Vector2(-28.2, -19.2), Vector2(-44.2, -16.4), Vector2(-36.8, -23)]
const BURROW := Vector2(-41.5, -22.5)

var _queued := false
var _faces := TriangleMesh.new()
var _paths: Array[PackedVector2Array] = []
var _stream := PackedVector3Array()


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_queued = false
	_noise.seed = shape_seed
	_noise.frequency = 0.05
	_rng.seed = shape_seed
	_paths.clear()
	for path in PATHS:
		_paths.append(_smooth(PackedVector2Array(path.slice(1)), 1.4))
	_plan_stream()

	var ground := ConceptBuilder.new(shape_seed)
	ground.wobble = 0.028
	ground.top_from = 0.3
	_meadow_sheet(ground)
	var rock := ConceptBuilder.new(shape_seed)
	for title: String in PLATEAUS:
		_plateau(ground, rock, PLATEAUS[title])
	_scars(rock)
	_wall(ground, rock)
	_arch(rock)
	_mountain(rock)
	_river_bed(rock)
	_base(rock)
	_find_faces([ground, rock])

	var build := ConceptBuilder.new(shape_seed)
	var glow := ConceptBuilder.new(shape_seed)
	glow.wobble = 0.02
	_structures(ConceptWorks.new(build, glow))
	var green := ConceptBuilder.new(shape_seed)
	_loose_stones(rock)
	_plants(green)
	ground.commit(_part("Ground"))
	rock.commit(_part("Rock"))
	build.commit(_part("Works"))
	green.commit(_part("Plants"))
	_commit_glow(glow)
	_find_faces([ground, rock, build])
	_water()


func _find_faces(from: Array) -> void:
	var all := PackedVector3Array()
	for builder: FacetBuilder in from:
		all.append_array(builder._verts)
	_faces.create_from_faces(all)


func _commit_glow(glow: ConceptBuilder) -> void:
	var part := _mesh_part("Glow")
	part.mesh = glow.to_mesh()
	var paint := glow.material()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = paint


# --- What the viewer asks for -------------------------------------------------------

func surface(x: float, z: float) -> float:
	return _from_above(_faces, x, z)


func river_depth(p: Vector3) -> float:
	return BLUFF - 0.5 - p.y if absf(p.x + 32.0) < 2.2 and p.z < -34.0 and p.y > 16.0 else 0.0


func places() -> Dictionary:
	return {
		"Beach": Vector3(-4, 3.5, 13),
		"Lake": Vector3(16, 1.5, 24),
		"Meadow and path": Vector3(-12, 5, 2),
		"Stream": Vector3(-22, 4.5, 8),
		"Dark wall": Vector3(-49, 12, 5),
		"Forest": Vector3(-14, 35, -38),
		"Waterfall": Vector3(-32, 23, -33),
		"Lift": Vector3(-0.5, 18.5, -9),
		"Saw": Vector3(-22, 17.5, -21.5),
		"Log stack": Vector3(-27, 17, -30),
		"Crane": Vector3(-16, 24, -30),
		"Eggs and burrow": Vector3(-42, 13, -21),
		"Timber bridge": Vector3(-10, 11, -13),
		"Stone bridge": Vector3(15, 24.5, -28),
		"Goblins": Vector3(13, 13, -20),
		"Great gate": Vector3(17, 14, -36),
		"Arch": Vector3(22, 22, -4),
		"Pale rock": Vector3(36.5, 18.5, 2),
		"Pillar": Vector3(31, 21, -10),
		"Hoist": Vector3(33, 27, 5),
		"High heath": Vector3(53, 31, 6),
		"Mountain": Vector3(46, 60, -34),
	}


func about() -> String:
	return "Act 1 in miniature: each kind of ground and each structure once.\nDistances are squeezed, but what stands there is full size.\nThis is about the shapes. The art style comes later."


# --- Ground --------------------------------------------------------------------------

func _plan_stream() -> void:
	_stream.clear()
	for i in STREAM.size() - 1:
		var pieces := maxi(roundi(Vector2(STREAM[i].x, STREAM[i].z).distance_to(Vector2(STREAM[i + 1].x, STREAM[i + 1].z)) / 1.5), 1)
		var steep := absf(STREAM[i].y - STREAM[i + 1].y) > 1.0
		for k in pieces:
			var p := STREAM[i].cubic_interpolate(STREAM[i + 1], STREAM[maxi(i - 1, 0)], STREAM[mini(i + 2, STREAM.size() - 1)], float(k) / pieces)
			if not steep:
				p.y = lerpf(STREAM[i].y, STREAM[i + 1].y, float(k) / pieces)
			_stream.append(p)
	_stream.append(STREAM[-1])


func _shore(x: float) -> float:
	return 11.5 + 2.2 * sin(x * 0.11 + 0.6) + 1.2 * sin(x * 0.29)


func _bare_height(x: float, z: float) -> float:
	var inland := _shore(x) - z
	if inland < 0.0:
		return maxf(inland * 0.30, -3.6)
	var y := inland * 0.10 + 1.6 * smoothstep(4.0, 13.0, inland) + 0.55 * _noise.get_noise_2d(x, z) * smoothstep(5.0, 12.0, inland)
	return minf(y, 3.4 + 0.5 * _noise.get_noise_2d(x * 1.4, z * 1.4))


func _ground_height(p: Vector2) -> float:
	var y := _bare_height(p.x, p.y)
	for slope in SLOPES:
		var line: Array = slope.line
		var best := INF
		var level := 0.0
		for i in line.size() - 1:
			var a := Vector2(line[i].x, line[i].z)
			var c := Vector2(line[i + 1].x, line[i + 1].z)
			var near := Geometry2D.get_closest_point_to_segment(p, a, c)
			if near.distance_to(p) < best:
				best = near.distance_to(p)
				level = lerpf(line[i].y, line[i + 1].y, a.distance_to(near) / a.distance_to(c))
		y = maxf(y, lerpf(level, y, smoothstep(slope.wide, slope.wide + maxf(3.0, (level - y) * 1.25), best)))
	var stream := _nearest_stream(p)
	if stream.x < 7.0:
		var bank := lerpf(stream.y - 0.55, stream.y + 0.28, smoothstep(1.1, 2.0, stream.x))
		y = lerpf(bank, y, smoothstep(1.9, 6.0, stream.x)) if stream.x > 1.9 else minf(bank, stream.y + 0.28)
	return y


## Distance to the stream, and its level there.
func _nearest_stream(p: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	for i in _stream.size() - 1:
		var a := Vector2(_stream[i].x, _stream[i].z)
		var c := Vector2(_stream[i + 1].x, _stream[i + 1].z)
		var near := Geometry2D.get_closest_point_to_segment(p, a, c)
		var away := near.distance_to(p)
		if away < best.x:
			best = Vector2(away, lerpf(_stream[i].y, _stream[i + 1].y, clampf(a.distance_to(near) / maxf(a.distance_to(c), 0.01), 0.0, 1.0)))
	return best


func _path_away(p: Vector2) -> float:
	var best := INF
	for i in _paths.size():
		for k in _paths[i].size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, _paths[i][k], _paths[i][k + 1]).distance_to(p) - PATHS[i][0])
	return best


## Both edges of every path, so that the ground breaks exactly there.
func _path_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in _paths.size():
		var line := _paths[i]
		for k in line.size():
			var along := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
			for side: float in [-1.0, 1.0]:
				points.append(line[k] + along.orthogonal() * side * (PATHS[i][0] + _rng.randf_range(-0.16, 0.16)))
	return points


func _meadow_sheet(ground: ConceptBuilder) -> void:
	var points := PackedVector2Array()
	var box := BOARD
	for i in 60:
		var x := box.position.x + box.size.x * i / 59.0
		points.append(Vector2(x, box.position.y))
		points.append(Vector2(x, box.end.y))
	for i in range(1, 36):
		var z := box.position.y + box.size.y * i / 36.0
		points.append(Vector2(box.position.x, z))
		points.append(Vector2(box.end.x, z))
	var kept := _path_points()
	for i in _stream.size():
		var along := _stream[mini(i + 1, _stream.size() - 1)] - _stream[maxi(i - 1, 0)]
		var side := Vector2(-along.z, along.x).normalized()
		for away: float in [-2.05, -1.15, 1.15, 2.05]:
			kept.append(Vector2(_stream[i].x, _stream[i].z) + side * away)
	# The edge of the lake, of the wet sand and of the grass.
	for i in 66:
		var x := box.position.x + 1.0 + (box.size.x - 2.0) * i / 65.0
		for away: float in [0.0, 1.1, _grass_line(x)]:
			var p := Vector2(x, _shore(x) - away)
			if _nearest_stream(p).x > 2.6:
				kept.append(p)
	var near := {}
	for p in kept:
		near[Vector2i((p / 1.5).floor())] = true
	points.append_array(kept)
	var x := box.position.x + 1.4
	while x < box.end.x - 1.0:
		var z := box.position.y + 1.4
		while z < box.end.y - 1.0:
			var p := Vector2(x + _rng.randf_range(-0.7, 0.7), z + _rng.randf_range(-0.7, 0.7))
			if not near.has(Vector2i((p / 1.5).floor())):
				points.append(p)
			z += 2.2
		x += 2.2
	_sheet(ground, points, PackedVector2Array(), _ground_height, _meadow_color)


func _grass_line(x: float) -> float:
	return 4.4 + 1.3 * sin(x * 0.37) + 0.7 * sin(x * 0.9 + 1.0)


func _meadow_color(p: Vector3) -> Color:
	var here := Vector2(p.x, p.z)
	var inland := _shore(p.x) - p.z
	var stream := _nearest_stream(here)
	if stream.x < 1.25:
		return GRAVEL.darkened(0.25)
	if inland < -0.05:
		return LAKE_BED if inland < -2.0 else WET_SAND.lerp(LAKE_BED, 0.5)
	if stream.x < 2.0:
		return GRAVEL
	if inland < 1.1:
		return WET_SAND
	if inland < _grass_line(p.x):
		return SAND
	return _grass(here)


func _grass(p: Vector2) -> Color:
	if _path_away(p) < 0.0:
		return EARTH_WORN if _noise.get_noise_2d(p.x * 4.0, p.y * 4.0) > 0.12 else EARTH
	# Two calm greens in large patches.
	return GRASS.lerp(GRASS_DEEP, 1.0 if _noise.get_noise_2d(p.x * 1.1 + 90.0, p.y * 1.1) > 0.12 else 0.0)


## Triangles between the points, inside the rim if there is one.
func _sheet(ground: ConceptBuilder, points: PackedVector2Array, rim: PackedVector2Array, height: Callable, color: Callable) -> void:
	var corners := PackedVector3Array()
	for p in points:
		corners.append(Vector3(p.x, height.call(p), p.y))
	var picks := Geometry2D.triangulate_delaunay(points)
	for i in range(0, picks.size(), 3):
		var a := corners[picks[i]]
		var b := corners[picks[i + 1]]
		var c := corners[picks[i + 2]]
		var middle := (a + b + c) / 3.0
		if not rim.is_empty() and not Geometry2D.is_point_in_polygon(Vector2(middle.x, middle.z), rim):
			continue
		ground.paint(color.call(middle))
		ground.tri(a, b, c, Vector3.UP)


# --- Rock ----------------------------------------------------------------------------

func _on_board_edge(a: Vector2, b: Vector2) -> bool:
	var m := (a + b) / 2.0
	return m.x < BOARD.position.x + 0.1 or m.x > BOARD.end.x - 0.1 or m.y < BOARD.position.y + 0.1 or m.y > BOARD.end.y - 0.1


## A core, splits of rock leaning on it, and what grows on top.
func _plateau(ground: ConceptBuilder, rock: ConceptBuilder, block: Dictionary) -> void:
	var line := PackedVector2Array(block.outline)
	if Geometry2D.is_polygon_clockwise(line):
		line.reverse()
	var top: float = block.top
	var color: Color = block.get("rock", ROCK)
	var wide: float = block.wide
	var bare: bool = block.turf == "none"
	rock.paint(color.darkened(0.15), ROCK_TOP if bare else color)
	for i in line.size():
		var a := line[i]
		var c := line[(i + 1) % line.size()]
		var way := (c - a).normalized()
		# Counter-clockwise with Z down the page: outwards is to this side.
		var out2 := (c - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + c) / 2.0 + out2 * 0.1, line):
			out2 = -out2
		var out := Vector3(out2.x, 0, out2.y)
		rock.grounded = Vector3.ZERO
		rock.paint(CUT.lerp(color, 0.55) if _on_board_edge(a, c) else color.darkened(0.2))
		var y0 := FLOOR if _on_board_edge(a, c) else -1.0
		rock.quad(Vector3(a.x, y0, a.y), Vector3(c.x, y0, c.y), Vector3(c.x, top - 0.12, c.y), Vector3(a.x, top - 0.12, a.y), out)
		if _on_board_edge(a, c):
			continue
		var gone := -wide * 0.2
		while gone < a.distance_to(c):
			var w := wide * _rng.randf_range(0.65, 1.35)
			var p := a + way * (gone + w * 0.42)
			var foot := _ground_height(p + out2 * 0.8) - 0.6
			if block.has("foot"):
				foot = block.foot
			gone += w * 0.84
			var tall := top - foot
			if tall < 1.4 or not BOARD.grow(-1.6).has_point(p):
				continue
			rock.grounded = Vector3(foot, lerpf(foot, top, 0.7), 0.22)
			var short := _rng.randf() < 0.3 and tall > 3.0
			var jut: float = _rng.randf_range(0.1, 0.8) * block.get("jut", 1.0) + (_rng.randf_range(0.5, 1.1) if short else 0.0)
			rock.paint(color * _rng.randf_range(0.9, 1.1), ROCK_TOP if color == ROCK else color.lightened(0.15))
			var high := tall * _rng.randf_range(0.45, 0.85) if short else tall - (_rng.randf_range(0.0, 0.3) if bare or _rng.randf() < 0.08 else _rng.randf_range(0.7, 1.2))
			rock.slab(Vector3(p.x, foot, p.y) + out * jut, out, w * 1.2, high, 2.4 + jut)
	rock.grounded = Vector3.ZERO
	_turf(ground, line, top, block.turf)


## Thick turf that hangs over the rock in tongues.
func _turf(ground: ConceptBuilder, line: PackedVector2Array, top: float, kind: String) -> void:
	var rim := PackedVector2Array()
	var lip := PackedVector3Array()
	var hangs: Array[bool] = []
	for i in line.size():
		var a := line[i]
		var c := line[(i + 1) % line.size()]
		var cut := _on_board_edge(a, c)
		var out := (c - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + c) / 2.0 + out * 0.1, line):
			out = -out
		var pieces := maxi(roundi(a.distance_to(c) / 0.95), 1)
		for k in pieces:
			var p := a.lerp(c, float(k) / pieces)
			var over := 0.0 if cut or (k == 0 and _on_board_edge(line[i - 1], a)) else _rng.randf_range(0.15, 0.75)
			if _ground_height(p + out * 0.4) > top - 0.55:
				over = 0.0 # A slope comes up here, and the grass goes on.
			p += out * over
			rim.append(p)
			hangs.append(over > 0.0)
			var down := _rng.randf_range(0.22, 0.5) if _rng.randf() < 0.6 else _rng.randf_range(0.7, 1.5)
			lip.append(Vector3(p.x + out.x * 0.10, top - down, p.y + out.y * 0.10))
	var tops: Array = {"grass": [GRASS, GRASS_LIP], "needles": [NEEDLES, GRASS_LIP], "heath": [HEATHER, HEATHER_LIP], "none": [ROCK_TOP, ROCK]}[kind]
	var points := rim.duplicate()
	var inner := Geometry2D.offset_polygon(rim, -0.8)
	var box := Rect2(rim[0], Vector2.ZERO)
	for p in rim:
		box = box.expand(p)
	var step := 2.2
	var extra := PackedVector2Array()
	for p in _path_points():
		if not inner.is_empty() and Geometry2D.is_point_in_polygon(p, inner[0]):
			extra.append(p)
	points.append_array(extra)
	var x := box.position.x
	while x < box.end.x:
		var z := box.position.y
		while z < box.end.y:
			var p := Vector2(x, z) + Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.7, 0.7))
			if not inner.is_empty() and Geometry2D.is_point_in_polygon(p, inner[0]):
				points.append(p)
			z += step
		x += step
	var height := func(p: Vector2) -> float: return top + (0.0 if kind == "none" else 0.16 * _noise.get_noise_2d(p.x * 3.0, p.y * 3.0))
	_sheet(ground, points, rim, height, _top_color.bind(kind))
	if kind == "none":
		return
	for i in rim.size():
		var next := (i + 1) % rim.size()
		if not hangs[i] and not hangs[next]:
			continue
		var a := Vector3(rim[i].x, height.call(rim[i]), rim[i].y)
		var c := Vector3(rim[next].x, height.call(rim[next]), rim[next].y)
		ground.paint(tops[1])
		var out3 := lip[i] + lip[next] - a - c
		out3.y = 0.0
		ground.quad(a, c, lip[next], lip[i], out3)
		# The underside, for whoever looks up at it.
		ground.paint(CUT)
		var in3 := out3.normalized() * -0.7
		ground.quad(lip[i], lip[next], lip[next] + in3, lip[i] + in3, Vector3.DOWN)


func _top_color(p: Vector3, kind: String) -> Color:
	var here := Vector2(p.x, p.z)
	match kind:
		"none": return ROCK_TOP
		"needles": return NEEDLES if _noise.get_noise_2d(p.x * 1.5, p.z * 1.5) > -0.1 else GRASS_DEEP
		"heath": return HEATHER if _noise.get_noise_2d(p.x * 1.6, p.z * 1.6) > -0.05 else HEATHER_DEEP
	if p.y > SHELF - 0.5 and p.y < SHELF + 0.5 and p.x < -10.0:
		var from_saw := Vector2(p.x - SAW.x, (p.z - SAW.z) * 1.35).length()
		if from_saw < 7.6 + 1.6 * _noise.get_noise_2d(p.x * 3.0, p.z * 3.0):
			return SAWDUST if from_saw < 5.2 else EARTH
		if p.x > -29.0 and _noise.get_noise_2d(p.x * 2.0 + 30.0, p.z * 2.0) > 0.05:
			return EARTH
	return _grass(here)


## Where a split has fallen off and left pale, smooth rock.
func _pale(rock: ConceptBuilder, at: Vector3, out: Vector3, wide: float, tall: float) -> void:
	rock.wobble = 0.02
	rock.paint(PALE, PALE.lightened(0.1))
	var along := Vector3.UP.cross(out)
	var planes: Array[Plane] = []
	var brow := at + Vector3.UP * tall
	planes.append(Plane((out + Vector3.UP * 0.07).normalized(), brow))
	planes.append(Plane((out + along * 0.22 + Vector3.UP * 0.08).normalized(), brow + along * wide * 0.12))
	for side: float in [-1.0, 1.0]:
		planes.append(Plane((along * side + Vector3.UP * 0.05).normalized(), brow + along * side * wide * 0.5))
		planes.append(Plane((along * side + out).normalized(), brow + along * side * wide * 0.44))
	planes.append(Plane(-out, at - out * 3.0))
	planes.append(Plane((Vector3.UP + along * 0.12).normalized(), brow))
	planes.append(Plane(Vector3.DOWN, at - Vector3.UP * 0.6))
	rock.solid(planes)
	# Two long cracks, that show how it splits.
	rock.paint(PALE.darkened(0.38))
	for k in 2:
		var x := wide * (-0.22 + 0.3 * k)
		var from := at + along * x + Vector3.UP * tall * (0.12 + 0.3 * k)
		var to := from + along * 0.35 + Vector3.UP * tall * 0.42
		var face := out * (0.02 + 0.07 * tall * (0.88 - 0.3 * k))
		rock.bar(from + face, to + out * 0.07 * tall * (0.46 - 0.3 * k), PackedVector2Array([Vector2(-0.05, -0.05), Vector2(0.05, -0.05), Vector2(0, 0.05)]))
	rock.wobble = 0.05
	# What fell lies at the foot.
	rock.paint(PALE.darkened(0.08), PALE)
	for i in 4:
		var s := _rng.randf_range(0.25, 0.6)
		rock.stone(at + out * _rng.randf_range(0.7, 1.9) + along * _rng.randf_range(-0.5, 0.5) * wide + Vector3.UP * 0.75, Vector3(s, s * 0.8, s))


func _scars(rock: ConceptBuilder) -> void:
	_pale(rock, Vector3(-3.0, _bare_height(-3, -2) - 0.6, -1.35), Vector3(-0.28, 0, 0.96).normalized(), 3.4, 4.75)
	_pale(rock, Vector3(1.5, _bare_height(2, -28) - 0.6, -28.0), Vector3(-0.42, 0, 0.9).normalized(), 4.4, 15.6)


## The way into the mountain: not a flat wall but a recess with a standing pillar in it and
## broad landings, so that you cross back and forth and look down on where you were.
func _wall(ground: ConceptBuilder, rock: ConceptBuilder) -> void:
	for landing in LANDINGS:
		var at: Vector3 = landing[0]
		var half: float = landing[1]
		var deep: float = landing[2]
		var outline := PackedVector2Array([Vector2(at.x + 4.5, at.z - half), Vector2(at.x - deep * 0.3, at.z - half), Vector2(at.x - deep * 0.52, at.z - half * 0.3), Vector2(at.x - deep * 0.42, at.z + half * 0.6), Vector2(at.x, at.z + half), Vector2(at.x + 4.5, at.z + half)])
		_plateau(ground, rock, {"top": at.y, "turf": "heath" if at.y > 18.0 else "grass", "wide": 2.6, "foot": ENTRANCE - 0.8, "outline": outline})
	# Pale rock beside and above them.
	_pale(rock, Vector3(32.4, ENTRANCE - 0.5, -13.0), Vector3.LEFT, 3.2, 5.0)
	_pale(rock, Vector3(36.3, 13.5, -15.6), Vector3.LEFT, 3.0, 13.0)
	_pale(rock, Vector3(32.2, ENTRANCE - 0.5, 1.2), Vector3.LEFT, 3.6, 12.2)
	_pale(rock, Vector3(36.8, 21.0, 0.6), Vector3.LEFT, 3.0, 5.7)
	# The pillar, broken off flat at the top.
	for i in 7:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0 + 0.2)
		var foot := Vector3(PILLAR.x, ENTRANCE - 0.6, PILLAR.z)
		rock.grounded = Vector3(ENTRANCE, 15.0, 0.22)
		rock.paint(ROCK * _rng.randf_range(0.95, 1.12), ROCK_TOP)
		rock.slab(foot + out * 1.45, out, 1.95, PILLAR.y - foot.y - (_rng.randf_range(1.5, 4.5) if i % 3 == 1 else 0.12), 1.9, 0.035)
	rock.grounded = Vector3.ZERO
	var round := PackedVector2Array()
	for i in 8:
		round.append(Vector2(PILLAR.x, PILLAR.z) + Vector2.from_angle(TAU * i / 8.0) * 1.55)
	_turf(ground, round, PILLAR.y, "grass")


## What was left standing when the rock behind it fell: one bent back of stone, thick at
## its feet and thinnest just past the top. Nobody built it, so nothing in it is straight.
func _arch(rock: ConceptBuilder) -> void:
	var warm := Color(0.56, 0.49, 0.41)
	# Turned towards the beach, so that the sky shows through it from there.
	rock.frame = Transform3D(Basis(Vector3.UP, 0.85), Vector3(24.4, 8.2, -3.2))
	rock.wobble = 0.07
	# Along it: the middle, and half its measure.
	var bones: Array[Vector4] = [Vector4(0.3, -0.8, -7.4, 3.0), Vector4(0.1, 3.4, -6.0, 2.3), Vector4(-0.2, 7.2, -3.7, 1.95), Vector4(0.0, 9.5, -0.6, 1.6), Vector4(0.2, 9.0, 2.6, 1.25), Vector4(0.1, 6.0, 4.9, 1.45), Vector4(-0.2, 2.6, 5.9, 1.8), Vector4(0.0, -0.8, 6.8, 2.5)]
	for i in bones.size() - 1:
		rock.paint(warm * _rng.randf_range(0.95, 1.05), warm.lightened(0.16))
		var a := Vector3(bones[i].x, bones[i].y, bones[i].z)
		var c := Vector3(bones[i + 1].x, bones[i + 1].y, bones[i + 1].z)
		var way := (c - a).normalized()
		var x := Vector3.RIGHT.slide(way).normalized()
		var z := way.cross(x)
		var planes: Array[Plane] = [Plane(-way, a - way * bones[i].w * 0.42), Plane(way, c + way * bones[i + 1].w * 0.42)]
		for k in 7:
			var angle := TAU * k / 7.0 + _rng.randf_range(-0.2, 0.2)
			var out := x * cos(angle) + z * sin(angle)
			var side := way.cross(out)
			var from := a + out * bones[i].w * _rng.randf_range(0.88, 1.06)
			var n := side.cross(c + out * bones[i + 1].w * _rng.randf_range(0.88, 1.06) - from).normalized()
			planes.append(Plane(n if n.dot(out) > 0.0 else -n, from))
		rock.solid(planes)
	# Pieces of it that came down.
	for lump: Array in [[Vector3(3.6, 0.9, -5.6), 1.3], [Vector3(2.9, 0.7, 6.6), 1.0]]:
		rock.stone(lump[0], Vector3.ONE * lump[1], 9)
	rock.wobble = 0.05
	rock.frame = Transform3D.IDENTITY


## Tall splits with snow where they look up. The foot of something much larger.
func _mountain(rock: ConceptBuilder) -> void:
	# Closes the cleft, behind the gate.
	_plateau(rock, rock, {"top": 22.0, "turf": "none", "wide": 3.4, "outline": [Vector2(9.5, -42), Vector2(9.5, -39.4), Vector2(24.5, -39.4), Vector2(24.5, -42)]})
	# A few large bodies behind each other: X and Z of the middle, half the measures at the
	# foot, height, and how far the top is moved.
	rock.wobble = 0.07
	for peak: Array in [
			[Vector2(56, -38), Vector2(17, 13), 54.0, Vector2(-1, -1)],
			[Vector2(46, -38), Vector2(13, 11), 45.0, Vector2(1, 0)],
			[Vector2(37, -37), Vector2(11, 9), 35.0, Vector2(1, 0)],
			[Vector2(30, -38), Vector2(7, 7), 28.0, Vector2(1, 0)],
			[Vector2(59, -28), Vector2(9, 9), 44.0, Vector2(1, -2)],
			[Vector2(50, -29), Vector2(9, 8.5), 39.0, Vector2(1, -2)],
			[Vector2(41, -29.5), Vector2(8, 7.5), 31.5, Vector2(1, -2)]]:
		_peak(rock, peak[0], peak[1], peak[2], peak[3])
	rock.wobble = 0.05
	rock.top_from = 0.7


## Steep below, broken into a ridge above. The snow lies on what looks up.
func _peak(rock: ConceptBuilder, at: Vector2, half: Vector2, tall: float, moved: Vector2) -> void:
	rock.paint(MOUNTAIN * lerpf(0.92, 1.1, tall / 56.0), SNOW)
	var foot := Vector3(at.x, 0, at.y)
	var top := foot + Vector3(moved.x, tall, moved.y)
	var planes: Array[Plane] = [Plane(Vector3.DOWN, Vector3(0, FLOOR, 0)), Plane(Vector3.FORWARD, Vector3(0, 0, BOARD.position.y)), Plane(Vector3.RIGHT, Vector3(BOARD.end.x, 0, 0))]
	var turn := _rng.randf_range(-0.2, 0.2)
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9 + turn + _rng.randf_range(-0.16, 0.16))
		var out := Vector3(way.x, 0, way.y)
		var reach := foot + Vector3(way.x * half.x, 0, way.y * half.y)
		# The steep side up to the shoulder, then the slope from there to the top.
		planes.append(Plane((out + Vector3.UP * _rng.randf_range(0.16, 0.30)).normalized(), reach))
		if i % 2 == 0:
			planes.append(Plane((out + Vector3.UP * _rng.randf_range(0.34, 0.9)).normalized(), top + out * _rng.randf_range(0.0, 2.6)))
	planes.append(Plane((Vector3.UP + Vector3(_rng.randf_range(-0.6, -0.3), 0, _rng.randf_range(0.2, 0.5))).normalized(), top))
	rock.paint(MOUNTAIN * lerpf(0.92, 1.1, tall / 56.0))
	rock.solid(planes)
	# Snow from a ragged line upwards: three caps, each cut off at its own slant.
	rock.paint(SNOW)
	for i in 3:
		var cap: Array[Plane] = []
		for plane in planes:
			cap.append(Plane(plane.normal, plane.d + (0.10 + 0.05 * i if plane.normal.y > 0.05 else 0.0)))
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0 + turn * 3.0)
		cap.append(Plane((Vector3.DOWN + way * _rng.randf_range(0.7, 1.3)).normalized(), foot.lerp(top, _rng.randf_range(0.76, 0.85))))
		rock.solid(cap)


## What the river runs on, on the bluff, through the mill and over the edges.
func _river_bed(rock: ConceptBuilder) -> void:
	rock.paint(ROCK.darkened(0.15), GRAVEL.darkened(0.2))
	rock.box(Transform3D(Basis.IDENTITY, Vector3(-32, (FLOOR + BLUFF - 1.3) / 2, -38.2)), Vector3(6.4, BLUFF - 1.3 - FLOOR, 7.6))
	rock.box(Transform3D(Basis.IDENTITY, Vector3(-32, (FLOOR + MILL_RACE - 0.7) / 2, -23.5)), Vector3(6.4, MILL_RACE - 0.7 - FLOOR, 21.6))
	# The fall comes down between splits of rock.
	for x: float in [-35.2, -28.8]:
		rock.paint(ROCK.darkened(0.12), ROCK_TOP)
		rock.grounded = Vector3(MILL_RACE, 15.0, 0.25)
		rock.slab(Vector3(x, MILL_RACE - 1.0, -32.6), Vector3(0, 0, 1), 2.4, BLUFF - MILL_RACE + 1.4, 4.0, 0.05)
	rock.grounded = Vector3.ZERO
	rock.paint(ROCK.darkened(0.2), ROCK_TOP.darkened(0.1))
	for spot: Vector3 in [Vector3(-34.0, 7.7, -31.2), Vector3(-30.2, 7.6, -31.6), Vector3(-32.6, 7.4, -30.6), Vector3(-34.2, 3.2, -11.0), Vector3(-30.0, 3.3, -10.8), Vector3(-27.9, 2.7, 0.8), Vector3(-24.4, 2.4, 0.2), Vector3(-26.4, 1.0, 2.5)]:
		var s := _rng.randf_range(0.65, 1.15)
		rock.stone(spot, Vector3(s, s * 0.8, s))


## The model is cut off at its edge: turf, earth, then rock.
func _base(rock: ConceptBuilder) -> void:
	var box := BOARD
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		var a := corners[i]
		var c := corners[(i + 1) % 4]
		var out := (c - a).orthogonal().normalized()
		var pieces := 59 if i % 2 == 0 else 36
		for k in pieces:
			var p := a.lerp(c, float(k) / pieces)
			var q := a.lerp(c, float(k + 1) / pieces)
			var hp := _ground_height(p)
			var hq := _ground_height(q)
			var before := Vector2(minf(hp - 1.2, -2.0), minf(hq - 1.2, -2.0))
			rock._tone = 1.0
			rock.paint(CUT.lightened(0.1))
			rock.quad(Vector3(p.x, hp, p.y), Vector3(q.x, hq, q.y), Vector3(q.x, before.y, q.y), Vector3(p.x, before.x, p.y), Vector3(out.x, 0, out.y))
			rock.paint(CUT.darkened(0.15))
			rock.quad(Vector3(p.x, before.x, p.y), Vector3(q.x, before.y, q.y), Vector3(q.x, FLOOR, q.y), Vector3(p.x, FLOOR, p.y), Vector3(out.x, 0, out.y))
			rock._tone = 0.0


func _loose_stones(rock: ConceptBuilder) -> void:
	rock.paint(ROCK.lightened(0.06), ROCK_TOP)
	for spot: Vector3 in [Vector3(-12, 7, 0.9), Vector3(-10.8, 7.8, 0.5), Vector3(12, 8, 1.3), Vector3(13.8, 9.2, 0.7), Vector3(11, 9.6, 0.4), Vector3(-38, 9, 1.2), Vector3(-36.2, 9.9, 0.6), Vector3(26, 13, 1.7), Vector3(28.6, 14, 1.0), Vector3(-15, -5, 0.9), Vector3(-13.6, -5.6, 0.5), Vector3(19, 5, 0.9), Vector3(12, -20, 0.8), Vector3(52, 9, 1.6), Vector3(54, 7.8, 0.8), Vector3(56, -12, 1.8), Vector3(43, 9.5, 1.0), Vector3(30, 5, 0.9), Vector3(26, -15.5, 1.1), Vector3(-6.5, -7.5, 0.5), Vector3(24, 17, 1.2)]:
		rock.stone(on(Vector2(spot.x, spot.y), spot.z * 0.35), Vector3(spot.z, spot.z * 0.85, spot.z * 1.1))
	# Pebbles where the beach meets the grass, and stones to cross the stream on.
	for i in 34:
		var x := _rng.randf_range(-46, 24)
		var s := _rng.randf_range(0.08, 0.22)
		var p := Vector2(x, _shore(x) - _rng.randf_range(0.2, 5.0))
		if _nearest_stream(p).x > 1.4:
			rock.stone(on(p, s * 0.3), Vector3(s * 1.3, s * 0.7, s), 6)
	for i in 4:
		rock.stone(Vector3(-25.0 + i * 1.02, 0.95, 4.7 + 0.25 * (i % 2)), Vector3(0.46, 0.36, 0.42), 7)


# --- Plants --------------------------------------------------------------------------

func _plants(green: ConceptBuilder) -> void:
	# A few large ones in the open, each of them a landmark.
	for tree: Vector3 in [Vector3(-42, -6, 1.25), Vector3(-37.5, -8.5, 0.95), Vector3(-19, -5.5, 1.15), Vector3(20.5, 9.5, 0.95), Vector3(28.5, 7.0, 0.7), Vector3(-45.5, -31, 1.1), Vector3(-43, -30.5, 0.8), Vector3(13.2, 5.5, 0.8)]:
		_spruce(green, on(Vector2(tree.x, tree.y), -0.3), tree.z)
	_oak(green, on(Vector2(-10.5, 0.0), -0.2), 1.0)
	_oak(green, on(Vector2(-33.5, 6.5), -0.2), 0.8)
	for spot: Vector2 in [Vector2(-8.4, 1.4), Vector2(9.8, 4.6), Vector2(-17.0, -3.4), Vector2(-30.5, 8.2), Vector2(17.6, 6.4), Vector2(28.5, 2.8), Vector2(-40, -1.2), Vector2(4.8, -5.2)]:
		_bush(green, on(spot))
	# Close together on the bluff.
	for x in range(-54, 12, 3):
		for z in range(-41, 17, 3):
			var p := Vector2(x, z) + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
			var deep := _inside("left_wall", p, 1.4) or _inside("bluff", p, 1.6)
			if deep and absf(p.x + 32.0) > 3.6 and BOARD.grow(-1.5).has_point(p) and not (p.x > 4.5 and p.y > -33.0):
				_spruce(green, Vector3(p.x, BLUFF - 0.3, p.y), _rng.randf_range(0.95, 1.55))
	# Bent by the wind, up on the heath.
	for tree: Vector3 in [Vector3(49, 10.5, 0.62), Vector3(57.5, 5, 0.8), Vector3(55.5, 7.5, 0.55), Vector3(43, -18, 0.6)]:
		_pine(green, on(Vector2(tree.x, tree.y), -0.2), tree.z)
	for i in 520:
		var p := Vector2(_rng.randf_range(-50, 61), _rng.randf_range(-33, 9))
		if _path_away(p) < 0.4 or _nearest_stream(p).x < 2.2 or _shore(p.x) - p.y < _grass_line(p.x) + 0.3:
			continue
		var y := surface(p.x, p.y)
		var flat := absf(surface(p.x + 0.4, p.y) - y) + absf(surface(p.x, p.y + 0.4) - y)
		if y < 0.5 or flat > 0.5 or y > HEATH + 1.0 or (absf(p.x - 16.0) < 6.0 and p.y < -19.0):
			continue
		if absf(y - SHELF) < 0.5 and p.x < -9.0 and Vector2(p.x - SAW.x, (p.y - SAW.z) * 1.35).length() < 8.5:
			continue
		if y > HEATH - 1.0:
			_tuft(green, Vector3(p.x, y, p.y), HEATHER.lightened(0.1) if i % 3 else Color(0.52, 0.34, 0.44), 0.8)
		elif i % 9 == 0:
			_fern(green, Vector3(p.x, y, p.y))
		else:
			_tuft(green, Vector3(p.x, y, p.y), GRASS.lightened(0.10), 1.0)
		if i % 11 == 0 and y < BLUFF - 2.0:
			_flowers(green, Vector3(p.x, y, p.y))
	# Stumps, where the mill took its first trees.
	for spot: Vector2 in [Vector2(-38, -20), Vector2(-39.5, -27.5), Vector2(-44.8, -23.5), Vector2(-17, -7.6), Vector2(-21, -6.4), Vector2(-14.8, -23.6)]:
		var foot := on(spot, -0.1)
		green.paint(ConceptWorks.BARK)
		green.round_log(foot, foot + Vector3(0.05, 0.75, 0), 0.95, 0.85, 8)
		for i in 4:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4 + 0.5)
			green.timber(foot + Vector3.UP * 0.35 + out * 0.2, foot + out * 0.85, 0.24, 0.24, 0.4)


func _inside(title: String, p: Vector2, margin: float) -> bool:
	var line := PackedVector2Array(PLATEAUS[title].outline)
	if not Geometry2D.is_point_in_polygon(p, line):
		return false
	for i in line.size():
		var a := line[i]
		var c := line[(i + 1) % line.size()]
		if not _on_board_edge(a, c) and Geometry2D.get_closest_point_to_segment(p, a, c).distance_to(p) < margin:
			return false
	return true


## Skirts of heavy branches with ragged hems, each turned a little from the last.
func _spruce(green: ConceptBuilder, foot: Vector3, size: float) -> void:
	var lean := Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3)) * size
	green.paint(ConceptWorks.BARK)
	green.round_log(foot, foot + Vector3.UP * 3.0 * size + lean * 0.3, 0.62 * size, 0.7, 6)
	var tone := _rng.randf_range(0.82, 1.18)
	var skirts := 5
	for k in skirts:
		var t := float(k) / skirts
		var low := (1.5 + 6.6 * t) * size
		var high := low + (3.1 - 1.1 * t) * size
		var radius := lerpf(2.35, 0.75, t) * size
		var turn := _rng.randf() * TAU
		var peak := foot + Vector3.UP * high + lean * (high / size / 9.0)
		var hub := foot + Vector3.UP * (low + 0.5 * size) + lean * (low / size / 9.0)
		var sides := 7
		var hem := PackedVector3Array()
		for i in sides * 2:
			var out := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / (sides * 2))
			# Points that hang, and notches between them.
			var reach := radius * (_rng.randf_range(0.95, 1.12) if i % 2 == 0 else 0.76)
			hem.append(hub + out * reach + Vector3.DOWN * (0.55 if i % 2 == 0 else 0.12) * size)
		green.paint(SPRUCE.lerp(Color(0.24, 0.42, 0.25), t) * tone)
		for i in hem.size():
			var next := (i + 1) % hem.size()
			green.tri(hem[i], hem[next], peak, hem[i] + hem[next] - hub * 2.0 + Vector3.UP)
			green.paint(SPRUCE.darkened(0.45))
			green.tri(hem[i], hem[next], hub, Vector3.DOWN)
			green.paint(SPRUCE.lerp(Color(0.24, 0.42, 0.25), t) * tone)


## Old and broad, with its crown in a few great clumps.
func _oak(green: ConceptBuilder, foot: Vector3, size: float) -> void:
	green.paint(Color(0.38, 0.30, 0.23))
	var fork := foot + Vector3(0.2, 2.6, 0.1) * size
	green.round_log(foot, fork, 1.15 * size, 0.7, 7)
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5 + 0.3)
		green.timber(foot + out * 0.25 * size + Vector3.UP * 0.7 * size, foot + out * 1.15 * size, 0.42 * size, 0.0, 0.4)
	for clump: Array in [[Vector3(-1.9, 4.6, 0.3), 1.7], [Vector3(1.8, 4.9, 0.8), 1.8], [Vector3(0.2, 4.7, -1.8), 1.6], [Vector3(0.1, 6.3, 0.0), 1.9], [Vector3(0.5, 4.4, 2.0), 1.35]]:
		var middle: Vector3 = foot + clump[0] * size
		green.paint(Color(0.38, 0.30, 0.23))
		green.round_log(fork - Vector3.UP * 0.3 * size, middle, 0.5 * size, 0.4, 5)
		green.paint(LEAF.darkened(0.2) * _rng.randf_range(0.92, 1.08), LEAF)
		green.top_from = 0.35
		var r: float = clump[1] * size
		green.stone(middle, Vector3(r, r * 0.78, r), 14)
		green.top_from = 0.7


func _pine(green: ConceptBuilder, foot: Vector3, size: float) -> void:
	green.paint(Color(0.45, 0.30, 0.22))
	var knee := foot + Vector3(0.5, 2.4, 0.1) * size
	var top := foot + Vector3(1.7, 4.6, 0.3) * size
	green.round_log(foot, knee, 0.6 * size, 0.75, 6)
	green.round_log(knee, top, 0.45 * size, 0.5, 6)
	green.top_from = 0.35
	for clump: Array in [[Vector3(2.2, 5.0, 0.3), Vector3(1.9, 0.6, 1.5)], [Vector3(1.1, 4.1, -0.7), Vector3(1.2, 0.42, 1.0)], [Vector3(2.4, 3.9, 1.1), Vector3(1.1, 0.4, 0.9)]]:
		green.paint(Color(0.24, 0.36, 0.22), Color(0.34, 0.45, 0.25))
		green.stone(foot + clump[0] * size, clump[1] * size, 11)
	green.top_from = 0.7


func _bush(green: ConceptBuilder, foot: Vector3) -> void:
	green.top_from = 0.35
	for i in 3:
		var s := _rng.randf_range(0.45, 0.8)
		green.paint(LEAF.darkened(0.28), LEAF.darkened(0.08))
		green.stone(foot + Vector3(_rng.randf_range(-0.7, 0.7), s * 0.5, _rng.randf_range(-0.6, 0.6)), Vector3(s, s * 0.85, s), 10)
	green.top_from = 0.7


## Three to five broad blades.
func _tuft(green: ConceptBuilder, foot: Vector3, color: Color, size: float) -> void:
	green.paint(color)
	for i in _rng.randi_range(3, 5):
		var out := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
		var side := out.cross(Vector3.UP) * 0.06 * size
		var root := foot + out * 0.08 * size
		var tip := root + (out * _rng.randf_range(0.1, 0.24) + Vector3.UP * _rng.randf_range(0.24, 0.46)) * size
		green.tri(root - side, root + side, tip, out + Vector3.UP * 0.5)
		green.tri(root - side, root + side, tip, -out - Vector3.UP * 0.5)


func _fern(green: ConceptBuilder, foot: Vector3) -> void:
	green.paint(Color(0.28, 0.44, 0.20))
	var turn := _rng.randf() * TAU
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / 6)
		var side := out.cross(Vector3.UP) * 0.17
		var knee := foot + out * 0.42 + Vector3.UP * 0.48
		var tip := foot + out * 0.95 + Vector3.UP * 0.22
		for way: float in [1.0, -1.0]:
			green.tri(foot, knee - side, knee + side, (Vector3.UP - out) * way)
			green.tri(knee - side, knee + side, tip, (Vector3.UP + out * 0.4) * way)


func _flowers(green: ConceptBuilder, foot: Vector3) -> void:
	for i in 4:
		var p := foot + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
		var tall := _rng.randf_range(0.2, 0.36)
		green.paint(GRASS)
		green.rope(p, p + Vector3.UP * tall, 0.012)
		green.paint(Color(0.93, 0.92, 0.86))
		green.turned([Vector2(tall, 0.0), Vector2(tall + 0.05, 0.075), Vector2(tall + 0.07, 0.0)], 5, p)


# --- Structures ----------------------------------------------------------------------

func _structures(works: ConceptWorks) -> void:
	# Beach.
	works.at(on(Vector2(-3.0, _shore(-3.0) - 0.6), 0.0), 2.75)
	works.boat()
	works.at(on(Vector2(6.0, 7.2)), 0.3)
	works.campfire()
	works.at(on(Vector2(9.0, 6.4)), -0.5)
	works.workbench()
	works.at(on(Vector2(0.9, 3.7)), 0.25)
	works.tool_post()
	works.at(on(Vector2(11.2, 0.9)), -0.35)
	works.waystone()

	# Both lifts, and the cable between them.
	var way := LIFT_TOP - LIFT
	var turn := atan2(-way.z, way.x)
	var rise := way.y / Vector2(way.x, way.z).length()
	works.at(LIFT - Vector3.UP * 0.1, turn)
	works.lift(false, rise)
	works.at(LIFT_TOP - Vector3.UP * 0.1, turn)
	works.lift(false, 0.0, false)
	works.done()
	works.b.paint(ConceptWorks.IRON)
	for side: float in [-1.0, 1.0]:
		var off := Vector3(0, 9.0 if side > 0.0 else 4.1, 0)
		works.b.rope(LIFT + off, LIFT_TOP + off, 0.06, 0.6, 14)

	# The mill.
	works.at(SAW, 0.12)
	works.saw()
	works.at(Vector3(-32, MILL_RACE + 2.3, -21.8), 0.0)
	works.water_wheel(3.0, 4.4)
	works.at(STACK, 0.05)
	works.log_stack()
	works.at(CRANE, -1.05)
	works.crane(6.0)
	for i in EGGS.size():
		works.at(on(EGGS[i], -0.05), i * 1.3)
		works.egg()
	for i in TOXIC_EGGS.size():
		works.at(on(TOXIC_EGGS[i], -0.05), i * 1.7)
		works.egg(true)
	works.at(on(BURROW))
	works.burrow()
	works.at(Vector3(-12.3, SHELF + 0.28, -18.2))
	works.timber_bridge(Vector3(-7.0, STAGE + 0.2, -11.8) - Vector3(-12.3, SHELF + 0.28, -18.2))
	works.at(Vector3(-29.0, SHELF + 0.2, -16.5))
	works.timber_bridge(Vector3(-6.0, 0, -0.4), 1.7)
	# Trunks jammed at the lip, holding the river back.
	works.done()
	works.b.paint(ConceptWorks.BARK)
	works.b.round_log(Vector3(-36.0, BLUFF + 0.35, -36.2), Vector3(-28.2, BLUFF + 0.7, -35.2), 1.3, 0.85, 8)
	works.b.round_log(Vector3(-28.5, BLUFF + 0.1, -37.4), Vector3(-35.2, BLUFF + 1.4, -34.7), 0.8, 0.8, 7)
	works.b.round_log(Vector3(-33.0, BLUFF - 1.0, -38.5), Vector3(-30.9, BLUFF + 2.4, -34.2), 0.6, 0.7, 7)

	# The cleft: goblins below, the clan's bridge above, the gate at the end.
	works.at(Vector3(16.8, 5.75, -38.3), 0.0, 0.98)
	works.great_gate()
	works.at(BRIDGE + Vector3(-1.2, 0.1, 0))
	works.stone_bridge(Vector3(14.2, 1.0, 0.4))
	works.at(on(Vector2(11.4, -19.6)), 0.06)
	works.palisade(10.4, 5.0)
	works.at(on(Vector2(12.8, -28.5), 0.0))
	works.palisade(3.2)
	works.at(Vector3(12.8, 11.4, -31.0), PI / 2)
	works.perch()
	works.at(Vector3(21.4, 12.6, -30.2), -PI / 2)
	works.perch()
	works.at(Vector3(21.6, 9.0, -25.0), -PI / 2, 0.85)
	works.perch()
	works.at(Vector3(14.2, 11.2, -31.2))
	works.gangway(Vector3(5.8, 1.2, 0.8))
	works.at(on(Vector2(19.6, -34.0)), -0.4, 0.85)
	works.scrap_heap()
	works.at(on(Vector2(12.0, -17.4)), 0.25)
	works.totem()

	# Into the mountain.
	works.at(Vector3(32.9, 21.6, 5.4), PI)
	works.hoist(12.3)
	works.at(Vector3(PILLAR.x + 0.9, PILLAR.y + 0.2, PILLAR.z + 1.0))
	works.timber_bridge(Vector3(33.7, 21.8, -2.9) - Vector3(PILLAR.x + 0.9, PILLAR.y + 0.2, PILLAR.z + 1.0), 1.9)
	works.at(Vector3(30.6, 20.0, -27.2), -PI / 2 - 0.25)
	works.doorway()
	works.at(on(Vector2(47, 6.5)), 0.6)
	works.waystone(3.0)
	works.done()


# --- Water ---------------------------------------------------------------------------

func _water() -> void:
	var lake := _mesh_part("Lake")
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(BOARD.size.x, 27)
	lake.mesh = sheet
	lake.position = Vector3(BOARD.get_center().x, -0.03, BOARD.end.y - 13.5)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.20, 0.56, 0.60, 0.78)
	blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blue.cull_mode = BaseMaterial3D.CULL_DISABLED
	blue.roughness = 0.35
	lake.material_override = blue
	var high := BLUFF - 0.5
	_ribbon("River", PackedVector3Array([Vector3(-32, high, -42), Vector3(-32, high, -34.2)]), 5.0, 1.6)
	_ribbon("Fall", PackedVector3Array([Vector3(-32, high, -34.4), Vector3(-32, high - 0.3, -33.4), Vector3(-32, high - 2.5, -32.6), Vector3(-32, MILL_RACE, -31.9)]), 4.4, 8.0)
	_ribbon("Race", PackedVector3Array([Vector3(-32, MILL_RACE, -33), Vector3(-32, MILL_RACE, -12.8)]), 5.0, 2.4)
	_ribbon("LowerFall", PackedVector3Array([Vector3(-32, MILL_RACE, -13), Vector3(-32, MILL_RACE - 0.3, -12.3), Vector3(-32, MILL_RACE - 2, -11.8), Vector3(-32, 3.35, -11.4)]), 4.2, 7.0)
	_ribbon("Stream", _stream, STREAM_WIDE, 1.5)


func _queue() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


func _set_shape_seed(v: int) -> void:
	shape_seed = v
	_queue()
