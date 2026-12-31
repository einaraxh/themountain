class_name MapFinish
extends Node3D
## Stage 3 of a map: the finished look of the land that stage 2 has shaped. It puts painted textures
## on every surface, hangs turf over the edges and strews stones that have come down along the feet
## of the walls, with tufts of grass. PlatformMap makes it when Stage is 3. The water is RiverWater's.
##
## Paint belongs to a surface, not to a place seen from above: a path or a worn patch has a height, and
## what lies higher or lower, on the other side of an edge, never gets any of it.
##
## It is only looks. What is stood on and climbed is the same as in stage 2, so no height changes.
## The one thing with a body of its own is a rock, half buried, and those only lie under walls of a
## layer and up, well away from climbs, ramps, water and edges, and too low to help him up a wall.
##
## The textures and shapes are those of the tileset (TilePaint and TileBuilder).

## The light has been worked out, a moment after the map is there.
signal shaded

## Turf: metres down from the edge for each row, and metres between columns.
const DOWN: Array[float] = [0.0, 0.1, 0.3, 0.5, 0.72, 0.95, 1.2]
const COLUMN := 0.2
## It never hangs further down than this share of the wall.
const MOST_TURF := 0.45
## What is bare above a climb, and where no turf hangs beside the ends of a ramp, in metres.
const BARE := 1.1
const WORN := 1.3
## Metres from the side of a climb before the turf hangs as long as elsewhere.
const TO_CLIMB := 1.2

## A ramp's path takes this share of its width, and goes on so far at both ends if the ground does.
const PATH_SHARE := 0.62
const PATH_ON := 4.0
## Metres over which a path gets narrower at its ends, and how much its sides go in and out.
const PATH_END := 3.5
const PATH_ROUGH := 0.35
## Nothing has to know how far a path is that is further away than this.
const PATH_CARES := 5.0
## Paint stays on ground that is no more than this much higher or lower than the path itself.
const SAME_GROUND := 0.45
## Triangles where paints meet are divided so many times along each side.
const FINE := 4

## Rubble: metres between two places where there can be some, and the sizes of stones, from their
## middle and out. Those of ROCK have a body.
const EVERY := 0.55
const SMALL := Vector2(0.1, 0.34)
const ROCK := Vector2(0.75, 1.15)
const ROCK_BESIDE := Vector2(0.35, 0.65)
## Metres from one group of rocks to the next, and how many lie beside the large one.
const ROCKS_APART := Vector2(5.0, 13.0)
const MOST_BESIDE := 3
## How far up out of the ground the middle of a rock is, as a share of its size, and how far up
## its top may be at most.
const ROCK_UP := 0.2
const ROCK_TOP := 1.0
const CLEAR_OF_CLIMB := 1.6
const CLEAR_OF_RAMP := 2.0
## A large stone needs level ground this far round it.
const LEVEL := 2.5
const UNLEVEL := 0.7
## Tufts of grass at the feet of walls: how likely at each place, and their size.
const TUFTS := 0.4
const TUFT := Vector2(0.55, 1.1)
const TUFT_SHAPES := 3

## Along a river: bare gravel goes on this far up from the water at most, and in places the grass comes
## down to it. Metres between places where a tuft can stand on a bank and where a stone can lie in the
## water, how likely they are, and the sizes of those stones. Those under a fall are larger.
const GRAVEL := 1.5
const BANK_EVERY := 0.6
const BANK_TUFTS := 0.75
const STREAM_EVERY := 2.2
const STREAM_STONES := 0.4
const STREAM_STONE := Vector2(0.22, 0.5)
const FALL_STONE := Vector2(0.55, 0.85)
const SHAPES := 7

## The ground is a little lighter and darker in large, soft patches, and all textures lose some of
## their pattern far away. Otherwise one would see how they repeat.
const PATCHES := 0.09
const CALM_FAR := 0.65

## How open a place inside the rock or under the ground counts as. The feet of walls get darker by it,
## since the nearest corners of triangles are in there.
const BURIED := 0.35
## Milliseconds in each step of the physics that the light may take, so that nothing stops for it.
const AT_ONCE := 10

## Only what faces up more than this is ground.
const GROUND := 0.6

static var _paint: ShaderMaterial

var body: StaticBody3D
var is_shaded := false

var _map: PlatformMap
var _form: MapShape
var _all: Array[MapPlatform] = []
var _land := TileBuilder.new(1)
var _turf := TileBuilder.new(2)
var _stones := TileBuilder.new(3)
## For each climb its own.
var _climbs := {}
## The builders with what they are shown by.
var _shown := {}
var _green: MapGreen
var _turns := FastNoiseLite.new()
var _dice := RandomNumberGenerator.new()
## Bare places: climbs as [line, material, platform], and ends of ramps as [from, to].
var _bare: Array[Array] = []
var _worn: Array[PackedVector2Array] = []
## Each with its "line", X, height on the flat cake and Z, how far along each point is ("went"), its
## "half" width and the "box" round it.
var _paths: Array[Dictionary] = []
## For each shape of tuft where they stand.
var _tufts: Array[Array] = []
## Corners of the land that lie open, since nothing is near them.
var _open := PackedInt32Array()
var _none: Array[Vector4] = [Vector4(9, 0, 0, 0), Vector4(9, 0, 0, 0), Vector4(9, 0, 0, 0)]
var _each: Array[Vector4] = [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)]


func _init(map: PlatformMap = null) -> void:
	_map = map
	_turns.seed = 3
	_turns.frequency = 0.23
	for builder: TileBuilder in [_land, _turf, _stones]:
		builder.solid_faces = false


func _ready() -> void:
	_form = _map.shape()
	_all = _map.platforms()
	_dice.seed = _form.chance
	_find_bare()
	for one in _all:
		if one.solid and not one.gone and one.skin:
			_cover(one)
			one.skin.hide()
	if _map.slopes():
		for slope in _map.slopes().slopes if _map.is_smoothed() else []:
			_cover_fill(slope.faces, slope.walls + slope.hidden, slope.platform.kind)
		if not _map.is_smoothed() and not _map.slopes().slopes.is_empty():
			_cover_fill(_map.slopes().flat, PackedVector3Array(), _map.slopes().slopes[0].platform.kind)
		_map.slopes().show_land(false)
	for area in _map.areas():
		if area.is_filled():
			_cover_fill(area.made.faces, area.made.walls + area.made.hidden, area.kind)
			area.show_land(false)
	var ledges := _map.slopes().ledges() if _map.is_smoothed() else _map.ledges()
	if _form.turf > 0.0:
		for ledge in ledges:
			if ledge.platform.kind == MapPlatform.Kind.GRASS and ledge.category != MapHeights.CLIMB and ledge.category != MapHeights.SMOOTH:
				_hang_turf(ledge)
	for n in TUFT_SHAPES:
		_tufts.append([])
	if _form.greenery > 0.0:
		_green = MapGreen.new(_map, _keeps_clear)
	if _form.rubble > 0.0:
		_strew(ledges)
		_plant()
	if _green:
		add_child(_green, false, INTERNAL_MODE_BACK)
	_show(_land)
	_show(_turf)
	_show(_stones)
	if not Engine.is_editor_hint():
		_shade()


func _exit_tree() -> void:
	if _map.slopes():
		_map.slopes().show_land(true)
	for area in _map.areas():
		area.show_land(true)


func _show(builder: TileBuilder) -> void:
	var node := MeshInstance3D.new()
	node.mesh = builder.to_mesh()
	_dress(node)
	add_child(node, false, INTERNAL_MODE_BACK)
	_shown[builder] = node


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = TilePaint.surface().duplicate()
		_paint.set_shader_parameter(&"calm_far", CALM_FAR)
	return _paint


## Painted light only: suns that leave out this layer don't reach it.
static func _dress(node: GeometryInstance3D) -> void:
	node.material_override = paint()
	node.layers = PlatformMap.PAINTED_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(&"no_look", true)


## --- textures -----------------------------------------------------------------------------------

func _find_bare() -> void:
	for one in _all:
		for climb in one.climbs():
			_bare.append([Transform2D(0.0, one._at()) * climb.along(), TilePaint.LOOSE if climb.loose else TilePaint.CLIMBABLE, one])
		for ramp in one.ramps():
			for cut: Dictionary in [ramp.cuts[0], ramp.cuts[-1]] if ramp.cuts else []:
				_worn.append(PackedVector2Array([cut.outer + one._at(), cut.inner + one._at()]))
			if ramp.cuts:
				_find_ramp_path(ramp, one._at())
	for path in _map.find_children("*", "MapPath", false):
		if path.visible:
			_add_path(path.line(), path.width / 2.0)


## Along the middle of a ramp, and on over the ground at both ends, straight out until it drops or rises.
func _find_ramp_path(ramp: MapRamp, at: Vector2) -> void:
	var line := PackedVector2Array()
	var wide := 0.0
	for cut in ramp.cuts:
		if cut.t >= 0.0:
			line.append((cut.outer + cut.inner) / 2.0 + at)
			wide = maxf(wide, cut.outer.distance_to(cut.inner))
	if line.size() < 2:
		return
	for end in 2:
		var way := line[1].direction_to(line[0])
		var height := _height_at(line[0])
		var last := line[0]
		for k in roundi(PATH_ON / MapPath.EVERY):
			last += way * MapPath.EVERY
			if absf(_height_at(last) - height) > SAME_GROUND:
				break
			line.insert(0, last)
		line.reverse()
	_add_path(line, wide * PATH_SHARE / 2.0)


func _add_path(line: PackedVector2Array, half: float) -> void:
	var points := PackedVector3Array()
	var went := PackedFloat32Array([0.0])
	var box := Rect2(line[0], Vector2.ZERO)
	for i in line.size():
		points.append(Vector3(line[i].x, _height_at(line[i]), line[i].y))
		box = box.expand(line[i])
		if i:
			went.append(went[-1] + line[i - 1].distance_to(line[i]))
	_paths.append({"line": points, "went": went, "half": half, "box": box.grow(half + 2.0)})


## The height of the ground on the flat cake.
func _height_at(p: Vector2) -> float:
	return _map.ground(p.x, p.y) - _form.lift(p.x, p.y)


## Metres from the side of the nearest path that lies on the same ground: less than 0 is on it.
func _to_path(p: Vector2, height: float) -> float:
	var best := INF
	for path in _paths:
		if not path.box.has_point(p):
			continue
		var line: PackedVector3Array = path.line
		var i := 0
		while i < line.size() - 1:
			i += 1
			var a := Vector2(line[i - 1].x, line[i - 1].z)
			# Far away from here the next points can't be near either.
			var far: float = p.distance_to(a) - path.half - PATH_CARES
			if far > 0.0:
				var until: float = path.went[i - 1] + far
				while i < line.size() - 1 and path.went[i] < until:
					i += 1
				best = minf(best, far + PATH_CARES)
				if path.went[i] < until:
					break
				a = Vector2(line[i - 1].x, line[i - 1].z)
			var b := Vector2(line[i].x, line[i].z)
			var share := clampf((p - a).dot(b - a) / maxf(a.distance_squared_to(b), 0.0001), 0.0, 1.0)
			if absf(lerpf(line[i - 1].y, line[i].y, share) - height) > SAME_GROUND:
				continue
			var went := lerpf(path.went[i - 1], path.went[i], share)
			var half: float = path.half * sqrt(clampf(minf(went, path.went[-1] - went) / PATH_END, 0.0, 1.0))
			best = minf(best, p.distance_to(a.lerp(b, share)) - half)
	return best + _turns.get_noise_2d(p.x * 3.2, p.y * 3.2 + 70.0) * PATH_ROUGH * 1.6


static func _to(line: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for i in range(1, line.size()):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i])))
	return best


static func _ground_of(kind: int) -> int:
	return [TilePaint.GRASS, TilePaint.STONE, TilePaint.SAND, TilePaint.STONE][kind]


static func _rock_of(kind: int) -> int:
	return TilePaint.SAND if kind == MapPlatform.Kind.SAND else TilePaint.DARK_ROCK


## What the ground is made of at a place on something of this kind. `height` is on the flat cake.
func _material_at(p: Vector2, height: float, kind: int, one: MapPlatform) -> int:
	for spot in _bare:
		if spot[2] == one and _to(spot[0], p) < BARE:
			return spot[1]
	if _to_path(p, height) < 0.0:
		return TilePaint.PATH
	if _map.river and not (one and _map.river.is_over(one)) and _map.river.box.has_point(p) and _to_gravel(p) < 0.0:
		return TilePaint.STONE
	return _ground_of(kind)


## Metres to the gravel along the river: less than 0 is on it, or in the water.
func _to_gravel(p: Vector2) -> float:
	var past := _map.river.to_bank(p) + RiverBed.BANK * RiverWater.BELOW
	if absf(past) > GRAVEL * 1.2:
		return past
	var patch := _turns.get_noise_2d(p.x * 0.9 + 40.0, p.y * 0.9) * 2.6 + _turns.get_noise_2d(p.x * 4.0, p.y * 4.0 + 20.0) * 0.6
	return past - clampf(patch, -0.1, 1.0) * GRAVEL


func _cover(one: MapPlatform) -> void:
	var corners := _form.lifted(one.faces, one)
	var skip := {}
	for n: int in one.climb_faces:
		_cover_climb(one.climbs()[n], corners, one)
		for first: int in one.climb_faces[n]:
			skip[first] = true
	for i in range(0, corners.size(), 3):
		if skip.has(i):
			continue
		_put_land(corners, i, one.kind, one, one.tones.get(i, 1.0), i < one.plain, one.tones.has(i))


func _cover_fill(faces: PackedVector3Array, walls: PackedVector3Array, kind: int) -> void:
	for corners: PackedVector3Array in [_map.lifted(faces), _map.lifted(walls)]:
		for i in range(0, corners.size(), 3):
			_put_land(corners, i, kind, null, 1.0, false)


func _put_land(corners: PackedVector3Array, i: int, kind: int, one: MapPlatform, tone: float, open: bool, is_wall := false) -> void:
	var normal := (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i]).normalized()
	if normal.y < GROUND or is_wall:
		_put(_land, corners, i, _rock_of(kind), tone)
		return
	var three := [corners[i], corners[i + 1], corners[i + 2]]
	if not _meets(three, one):
		_put_ground(three, normal, kind, one, open)
		return
	# Where paints meet it is divided, so that their border isn't that of the large triangles.
	var spot := func(a: int, b: int) -> Vector3: return three[0] + (three[1] - three[0]) * a / FINE + (three[2] - three[0]) * b / FINE
	for a in FINE:
		for b in FINE - a:
			_put_ground([spot.call(a, b), spot.call(a + 1, b), spot.call(a, b + 1)], normal, kind, one, open)
			if a + b < FINE - 1:
				_put_ground([spot.call(a + 1, b), spot.call(a + 1, b + 1), spot.call(a, b + 1)], normal, kind, one, open)


## Whether two paints may meet on a triangle.
func _meets(three: Array, one: MapPlatform) -> bool:
	var middle: Vector3 = (three[0] + three[1] + three[2]) / 3.0
	var p := Vector2(middle.x, middle.z)
	var reach := p.distance_to(Vector2(three[0].x, three[0].z)) + PATH_ROUGH
	for spot in _bare:
		if spot[2] == one and absf(_to(spot[0], p) - BARE) < reach:
			return true
	if _map.river and _map.river.box.has_point(p):
		var past := _map.river.to_bank(p) + RiverBed.BANK * RiverWater.BELOW
		if past > -reach and past < reach + GRAVEL:
			return true
	return absf(_to_path(p, middle.y - _form.lift(p.x, p.y, one))) < reach + PATH_ROUGH


func _put_ground(three: Array, normal: Vector3, kind: int, one: MapPlatform, open: bool) -> void:
	var kinds := Vector3()
	var uvs := []
	for k in 3:
		var p := Vector2(three[k].x, three[k].z)
		kinds[k] = _material_at(p, three[k].y - _form.lift(p.x, p.y, one), kind, one)
		uvs.append(p / TilePaint.METRES)
	var before := _land._verts.size()
	_land.use(int(kinds.x))
	_land.put(three, normal, TileBuilder.Face.GROUND, _each, 1.0, kinds, uvs)
	for v in range(before, _land._verts.size()):
		var at := _land._verts[v]
		var patch := 1.0 + PATCHES * clampf(_turns.get_noise_2d(at.x * 0.16, at.z * 0.16) * 1.8, -1.0, 1.0)
		_land._colors[v] = Color(0.5 * patch, 0.5 * patch, 0.5 * patch, _land._colors[v].a)
	if open and _land._verts.size() > before:
		_open.append(before)


func _put(into: TileBuilder, corners: PackedVector3Array, i: int, what: int, tone := 1.0) -> void:
	var normal := (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i])
	into.use(what)
	into.put([corners[i], corners[i + 1], corners[i + 2]], normal, TileBuilder.Face.PLAIN, _none, tone, Vector3.ONE * what)


## Its body stays, and so does what the game asks it for.
func _cover_climb(climb: MapClimb, corners: PackedVector3Array, one: MapPlatform) -> void:
	var made := TileBuilder.new(4)
	made.solid_faces = false
	for i: int in one.climb_faces[one.climbs().find(climb)]:
		_put(made, corners, i, TilePaint.LOOSE if climb.loose else TilePaint.CLIMBABLE, one.tones.get(i, 1.0))
	var skin := climb.skin()
	if skin == null or made._verts.is_empty():
		return
	_climbs[climb] = made
	_shown[made] = skin
	skin.mesh = made.to_mesh()
	# It is made in the map's own places, and so is this.
	skin.transform = (climb.body().transform.affine_inverse() * climb.transform.affine_inverse() * one.transform.affine_inverse())
	_dress(skin)


## For a cracked climb that is to fall apart: its faces above a height, where they are in the world.
func faces_of(climb: MapClimb, ground: float) -> TileBuilder:
	var made := TileBuilder.new(31)
	made.solid_faces = false
	var its: TileBuilder = _climbs[climb]
	for i in range(0, its._verts.size(), 3):
		var three := [0, 1, 2].map(func(k: int) -> Vector3: return _map.global_transform * its._verts[i + k])
		if three.all(func(p: Vector3) -> bool: return p.y < ground - 0.1):
			continue
		var before := made._verts.size()
		made.use(TilePaint.LOOSE)
		made.put(three, _map.global_basis * its._normals[i], TileBuilder.Face.PLAIN, _none, its._colors[i].g * 2.0, Vector3.ONE * TilePaint.LOOSE, [its._uvs[i], its._uvs[i + 1], its._uvs[i + 2]])
		for k in made._verts.size() - before:
			made._what[(before + k) * 4 + 3] = its._what[(i + k) * 4 + 3]
	return made


## --- turf ---------------------------------------------------------------------------------------

## It lies over the edge and follows every bend of the rock below it. Nothing hangs over a climb, or
## where the river falls.
func _hang_turf(ledge: MapLedge) -> void:
	var one := ledge.platform
	var line := ledge.points
	var columns: Array[Dictionary] = []
	var went := 0.0
	var most := minf(ledge.least * MOST_TURF, DOWN[-1])
	for i in range(1, line.size()):
		var from := line[i - 1]
		var to := line[i]
		var way := Vector2(to.x - from.x, to.z - from.z)
		if way.length() < 0.01:
			continue
		var side := way.normalized().orthogonal()
		var middle := Vector2(from.x + to.x, from.z + to.z) / 2.0
		if one.height_at(middle.x + side.x * 0.05, middle.y + side.y * 0.05) > -INF:
			side = -side
		# On a ramp's side there is no rock to follow.
		var rock := _rock_at(one, middle) if absf(from.y - one.top) < 0.01 and absf(to.y - one.top) < 0.01 else null
		var many := maxi(roundi(way.length() / COLUMN), 1)
		for k in range(0 if columns.is_empty() else 1, many + 1):
			var on := from.lerp(to, float(k) / many)
			var points := PackedVector3Array()
			var p := Vector2(on.x, on.z)
			var x := rock.nearest(p).x if rock else 0.0
			var top := on.y + _form.own(one, p.x, p.y)
			for down in DOWN:
				var out := minf(down * 0.5, 0.06)
				points.append(rock.on_wall(x, down, out) if rock else Vector3(p.x + side.x * out, top - down, p.y + side.y * out))
			points = _form.lifted(points, one)
			points[0].y += 0.012
			if columns:
				went += columns[-1].points[1].distance_to(points[1])
			columns.append({"points": points, "out": Vector3(side.x, 0.0, side.y), "went": went, "hang": _hang_at(p, one, most)})
	for i in range(1, columns.size()):
		_drape(columns[i - 1], columns[i])


func _rock_at(one: MapPlatform, p: Vector2) -> RockWall:
	for rock in one.rocks:
		if rock.nearest(p).y < 0.05:
			return rock
	return null


func _hang_at(p: Vector2, one: MapPlatform, most: float) -> float:
	var hang := minf(0.3 + absf(_turns.get_noise_2d(p.x * 3.0 + 30.0, p.y * 3.0)) * 1.5, 1.0) * most * _form.turf
	for spot in _bare:
		if spot[2] == one:
			hang *= smoothstep(0.05, TO_CLIMB, _to(spot[0], p))
	for line in _worn:
		hang *= smoothstep(0.0, WORN, _to(line, p))
	if _map.river and not _map.river.is_over(one) and _map.river.box.has_point(p):
		hang *= smoothstep(_map.river.half - 0.1, _map.river.half + 1.0, _map.river.to_line(p))
	return hang


func _drape(one: Dictionary, two: Dictionary) -> void:
	if minf(one.hang, two.hang) < 0.06:
		return
	var lit := ((one.out + two.out) as Vector3 * 0.5 + Vector3.UP * 1.1).normalized()
	_turf.use(TilePaint.HANGING)
	for k in DOWN.size() - 1:
		if DOWN[k] > maxf(one.hang, two.hang) + 0.05:
			break
		var corners := []
		var uvs := []
		var more := []
		for at: Array in [[one, k], [two, k], [two, k + 1], [one, k + 1]]:
			corners.append(at[0].points[at[1]])
			uvs.append(Vector2(at[0].went, DOWN[at[1]]) / TilePaint.METRES)
			more.append(Vector4(at[0].hang - DOWN[at[1]] + 0.05, 0.3 * minf(at[0].hang / 0.4, 1.0), 0, 0))
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			_turf.put(t.map(func(i: int) -> Vector3: return corners[i]), lit, TileBuilder.Face.FRINGE, t.map(func(i: int) -> Vector4: return more[i]), 1.0,
					Vector3.ONE * TilePaint.HANGING, t.map(func(i: int) -> Vector2: return uvs[i]), lit)


## --- rubble -------------------------------------------------------------------------------------

## Groups of rocks at the feet of the walls first. Then heaps of small stones, more in some places than
## in others and none at all between them, and tufts of grass where nobody treads.
func _strew(ledges: Array[MapLedge]) -> void:
	var shapes: Array[TileBuilder] = []
	for n in SHAPES:
		var shape := TileBuilder.new(20 + n)
		shape.solid_faces = false
		shape.wobble = 0.03
		shape.use(TilePaint.DARK_ROCK)
		shape.stone(Vector3.ZERO, Vector3(1.0, 0.72, 0.86), 8 + n % 3)
		shapes.append(shape)
	var hulls := PackedVector3Array()
	var lying: Array[Vector3] = []
	for ledge in ledges:
		if _is_wall(ledge):
			_walk(ledge, func() -> float: return _dice.randf_range(ROCKS_APART.x, ROCKS_APART.y) / _form.rubble, _set_rocks.bind(shapes, hulls, lying))
	if _map.river:
		_dress_river(shapes, hulls)
	for ledge in ledges:
		if _is_wall(ledge):
			_walk(ledge, func() -> float: return EVERY, _set_heap.bind(shapes, hulls, lying))
		if _is_wall(ledge) or ledge.category == MapHeights.GRAB:
			_walk(ledge, func() -> float: return EVERY, _set_tuft)
	if hulls.is_empty() or Engine.is_editor_hint():
		return
	body = StaticBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = ConcavePolygonShape3D.new()
	(hull.shape as ConcavePolygonShape3D).set_faces(hulls)
	body.add_child(hull)
	add_child(body, false, INTERNAL_MODE_BACK)


static func _is_wall(ledge: MapLedge) -> bool:
	return ledge.category == MapHeights.LAYER or ledge.category == MapHeights.CLIFF


## Calls `put` with places along a ledge, each `every` metres from the one before, and the way along it.
func _walk(ledge: MapLedge, every: Callable, put: Callable) -> void:
	var went: float = _dice.randf() * every.call()
	for i in range(1, ledge.points.size()):
		var way := ledge.points[i] - ledge.points[i - 1]
		var long := way.length()
		while went < long:
			put.call(ledge, ledge.points[i - 1] + way * went / long, way / long)
			went += every.call()
		went -= long


func _set_rocks(ledge: MapLedge, on: Vector3, way: Vector3, shapes: Array[TileBuilder], hulls: PackedVector3Array, lying: Array[Vector3]) -> void:
	var side := Vector2(way.x, way.z).normalized().orthogonal()
	var size := _dice.randf_range(ROCK.x, ROCK.y)
	if not _drop(ledge, on, side, size, true, shapes, hulls, lying):
		return
	var middle := lying[-1]
	for n in _dice.randi_range(1, MOST_BESIDE):
		var its := _dice.randf_range(ROCK_BESIDE.x, ROCK_BESIDE.y)
		_drop(ledge, on + way * (size + its) * _dice.randf_range(0.75, 1.1) * (1.0 if n % 2 else -1.0), side, its, true, shapes, hulls, lying)
	for n in _dice.randi_range(4, 7):
		_grow(Vector2(middle.x, middle.y) + Vector2.from_angle(_dice.randf() * TAU) * size * _dice.randf_range(0.95, 1.5), _map.ground(middle.x, middle.y))


func _set_heap(ledge: MapLedge, on: Vector3, way: Vector3, shapes: Array[TileBuilder], hulls: PackedVector3Array, lying: Array[Vector3]) -> void:
	if _dice.randf() > smoothstep(-0.3, 0.35, _turns.get_noise_2d(on.x * 0.28 + 90.0, on.z * 0.28)) * _form.rubble:
		return
	for n in _dice.randi_range(1, 4):
		var size := lerpf(SMALL.x, SMALL.y, pow(_dice.randf(), 1.6))
		_drop(ledge, on + way * _dice.randf_range(-0.5, 0.5), Vector2(way.x, way.z).normalized().orthogonal(), size, false, shapes, hulls, lying)


func _set_tuft(ledge: MapLedge, on: Vector3, way: Vector3) -> void:
	if _dice.randf() > TUFTS * _form.rubble * smoothstep(-0.25, 0.3, _turns.get_noise_2d(on.x * 0.3 - 50.0, on.z * 0.3)) * 2.0:
		return
	var foot := _foot_of(ledge, on, Vector2(way.x, way.z).normalized().orthogonal())
	if foot.size() == 2:
		_grow(foot[0] + foot[1] * _dice.randf_range(0.1, 0.7), _map.ground(foot[0].x + foot[1].x * 0.8, foot[0].y + foot[1].y * 0.8))


## Where the wall below `on` meets the ground, and the way out from it. Nothing if there is no ground.
func _foot_of(ledge: MapLedge, on: Vector3, side: Vector2) -> Array[Vector2]:
	var one := ledge.platform
	var p := Vector2(on.x, on.z)
	if one.height_at(p.x + side.x * 0.3, p.y + side.y * 0.3) >= one.top - 0.01:
		side = -side
	var ground := _map.ground(p.x + side.x * 0.8, p.y + side.y * 0.8)
	# Nothing comes down from under a bridge.
	if ground == -INF or one.foot > ground - _form.lift(p.x, p.y) + 0.1:
		return []
	var rock := _rock_at(one, p)
	if rock:
		var its := rock.on_wall(rock.nearest(p).x, on.y - (ground - _form.lift(p.x, p.y)))
		p = Vector2(its.x, its.z)
	return [p, side]


## Lays a stone at the foot of the wall below `on`, if there is room for one.
func _drop(ledge: MapLedge, on: Vector3, side: Vector2, size: float, is_rock: bool, shapes: Array[TileBuilder], hulls: PackedVector3Array, lying: Array[Vector3]) -> bool:
	var found := _foot_of(ledge, on, side)
	if found.is_empty():
		return false
	var foot := found[0] + found[1] * (size * _dice.randf_range(0.55, 0.9) if is_rock else size * _dice.randf_range(0.5, 0.9) + _dice.randf_range(0.0, 0.7))
	for spot in _bare:
		if _to(spot[0], foot) < CLEAR_OF_CLIMB + size:
			return false
	for line in _worn:
		if _to(line, foot) < CLEAR_OF_RAMP + size:
			return false
	for other in _all:
		for ramp in other.ramps():
			for off: Vector2 in [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				if ramp.height_at(foot + off * (size + 0.4) - other._at()) > -INF:
					return false
	if _map.river and _map.river.box.has_point(foot) and _map.river.to_line(foot) < _map.river.reach + size + (1.5 if is_rock else 0.0):
		return false
	var ground := _map.ground(foot.x, foot.y)
	if ground == -INF or (is_rock and _to_path(foot, ground - _form.lift(foot.x, foot.y)) < size + 0.5):
		return false
	# Not over an edge, and a rock not where it could help him up something or be in his way.
	var reach := LEVEL if is_rock else size + 0.25
	for n in 8:
		var by := foot + Vector2.from_angle(TAU * n / 8.0) * reach
		var there := _map.ground(by.x, by.y)
		if there < ground - UNLEVEL * (1.0 if is_rock else 0.4) or (is_rock and there > ground + UNLEVEL and there < ground + ledge.least * 0.8):
			return false
	for other in lying:
		if Vector2(other.x, other.y).distance_to(foot) < (other.z + size) * 0.7:
			return false
	lying.append(Vector3(foot.x, foot.y, size))
	var corners := _lay_stone(foot, ground, size, is_rock, shapes)
	if is_rock:
		hulls.append_array(corners)
	return true


## Puts a stone on the ground, sunk in a little, and gives its triangles.
func _lay_stone(foot: Vector2, ground: float, size: float, is_rock: bool, shapes: Array[TileBuilder], up := 0.22) -> PackedVector3Array:
	var turned := Basis(Vector3.UP, _dice.randf() * TAU) * Basis(Vector3.RIGHT, _dice.randf_range(-0.25, 0.25))
	var shape := shapes[_dice.randi() % shapes.size()]
	var its := Transform3D(turned.scaled(Vector3.ONE * size), Vector3(foot.x, 0.0, foot.y))
	var top := 0.0
	for p: Vector3 in its * shape._verts:
		top = maxf(top, p.y)
	its.origin.y = ground + (minf(size * ROCK_UP, ROCK_TOP - top) if is_rock else size * up)
	var corners := its * shape._verts
	var normals := Transform3D(turned, Vector3.ZERO) * shape._normals
	var tone := _dice.randf_range(0.94, 1.08)
	for i in range(0, corners.size(), 3):
		# Textures keep their size, however large the stone is.
		_stones.use(TilePaint.DARK_ROCK)
		_stones.put([corners[i], corners[i + 1], corners[i + 2]], normals[i], TileBuilder.Face.PLAIN, _none, tone, Vector3.ONE * TilePaint.DARK_ROCK)
	return corners


## Tufts along both banks, stones that stick up out of the water, and larger ones beside the falls.
func _dress_river(shapes: Array[TileBuilder], hulls: PackedVector3Array) -> void:
	var bed := _map.river
	for side: float in [-1.0, 1.0]:
		var along := _dice.randf() * BANK_EVERY
		while along < bed.long:
			if _dice.randf() < BANK_TUFTS * _form.rubble * smoothstep(-0.3, 0.3, _turns.get_noise_2d(along * 0.5, side * 40.0)):
				var p := bed.beside(along, side * (bed.half_at(along, side) + _dice.randf_range(-0.4, 0.9)))
				_grow(p, _map.ground(p.x, p.y))
			along += BANK_EVERY
		along = _dice.randf() * STREAM_EVERY
		while along < bed.long:
			if _dice.randf() < STREAM_STONES * _form.rubble and bed.freedom(along) > 0.5:
				_set_stream_stone(bed.beside(along, side * (bed.half_at(along, side) - _dice.randf_range(0.5, 1.9))), _dice.randf_range(STREAM_STONE.x, STREAM_STONE.y), shapes)
			along += STREAM_EVERY
		for fall in bed.falls:
			for n in _dice.randi_range(1, 2) if _form.rubble > 0.0 else 0:
				var its := _dice.randf_range(FALL_STONE.x, FALL_STONE.y) * (0.75 if n else 1.0)
				hulls.append_array(_set_stream_stone(bed.beside(minf(fall + 1.5 + n * 1.3, bed.long), side * (bed.flat + 0.5 + n * 0.4)), its, shapes))


func _set_stream_stone(p: Vector2, size: float, shapes: Array[TileBuilder]) -> PackedVector3Array:
	var ground := _map.ground(p.x, p.y)
	if ground == -INF:
		return PackedVector3Array()
	for other in _all:
		if _map.river.is_over(other) and other.height_at(p.x, p.y) > -INF:
			return PackedVector3Array()
	return _lay_stone(p, ground, size, false, shapes, 0.35)


## How far a place is from what has to be free of plants: climbs, ramps, paths and the river.
func _keeps_clear(p: Vector2, height: float) -> float:
	var clear := _to_path(p, height)
	for spot in _bare:
		clear = minf(clear, _to(spot[0], p) - CLEAR_OF_CLIMB)
	for line in _worn:
		clear = minf(clear, _to(line, p) - CLEAR_OF_RAMP)
	if _map.river and _map.river.box.has_point(p):
		clear = minf(clear, _map.river.to_bank(p))
	return clear


## --- tufts --------------------------------------------------------------------------------------

## Puts a tuft at a place if it is grass, and as high there as beside it.
func _grow(p: Vector2, near: float) -> void:
	var ground := _map.ground(p.x, p.y)
	if absf(ground - near) > 0.35:
		return
	var one: MapPlatform = null
	for other in _all:
		if other.solid and (one == null or other.height_at(p.x, p.y) > one.height_at(p.x, p.y)):
			one = other
	for spot in _bare:
		if _to(spot[0], p) < CLEAR_OF_CLIMB:
			return
	if one == null or _material_at(p, ground - _form.lift(p.x, p.y), one.kind, one) != TilePaint.GRASS:
		return
	var size := _dice.randf_range(TUFT.x, TUFT.y)
	_tufts[_dice.randi() % TUFT_SHAPES].append(Transform3D(Basis(Vector3.UP, _dice.randf() * TAU).scaled(Vector3.ONE * size), Vector3(p.x, ground - 0.03, p.y)))


## Each shape once, shown at many places.
func _plant() -> void:
	for n in TUFT_SHAPES:
		if _tufts[n].is_empty():
			continue
		var shape := TileBuilder.new(60 + n)
		shape.solid_faces = false
		shape.tuft(Vector3.ZERO)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = shape.to_mesh()
		many.instance_count = _tufts[n].size()
		for i in many.instance_count:
			many.set_instance_transform(i, _tufts[n][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		_dress(node)
		add_child(node, false, INTERNAL_MODE_BACK)


## --- light --------------------------------------------------------------------------------------

## Painted light: nooks and the feet of walls are darker. Rays have to find the land first. It takes a
## few seconds, little by little, and is all shown at the end.
func _shade() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	var ground := MapGround.new(_map, false, _map.is_smoothed())
	var known := {}
	var open := {}
	for first in _open:
		open[first] = true
	var began := Time.get_ticks_msec()
	for builder: TileBuilder in _shown:
		if builder == _turf:
			continue
		for i in builder._verts.size():
			if Time.get_ticks_msec() - began > AT_ONCE:
				await get_tree().physics_frame
				if not is_inside_tree():
					return
				space = get_world_3d().direct_space_state
				began = Time.get_ticks_msec()
			var third := i - i % 3
			if builder == _land and open.has(third):
				continue
			var n := builder._normals[i]
			var middle := (builder._verts[third] + builder._verts[third + 1] + builder._verts[third + 2]) / 3.0
			var at := builder._verts[i] + (middle - builder._verts[i]).limit_length(0.15) + n * 0.08
			var key := [at.snappedf(0.12), n.snappedf(0.25)]
			if not known.has(key):
				known[key] = BURIED if _is_buried(ground, at, n) else TileBuilder._openness(space, ray, _map.global_transform * at, _map.global_basis * n)
			builder._what[i * 4 + 3] = known[key]
	for builder: TileBuilder in _shown:
		(_shown[builder] as MeshInstance3D).mesh = builder.to_mesh()
	is_shaded = true
	shaded.emit()


## Whether a place on the land is inside something else, or below the ground in front of it.
func _is_buried(ground: MapGround, at: Vector3, normal: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	if normal.y < GROUND:
		p += Vector2(normal.x, normal.z).normalized() * (_form.depth(INF) + 0.6)
	var height := ground.height_under(p, at.y)
	return height > -INF and height + _form.lift(p.x, p.y) > at.y + (0.5 if normal.y < GROUND else 1.5)
