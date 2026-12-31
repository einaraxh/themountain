class_name TileKit
extends RefCounted
## The tileset of act 1. Ground and cliffs lie on a grid: a cell is 4 x 4 metres and a cliff
## is 2, 4, 8 ... metres high. Every outline is bent a little by where in the world it lies,
## so that pieces always fit each other and never look stamped. Trees and structures are put
## anywhere.
##
## Maps are drawn with ground() for the low land and cliff() for all that rises from it; the
## rest are single pieces.

const CELL := 4.0
## Ground is cut this fine, in metres.
const STEP := 1.0
const UP := Vector3.UP
## Climbable areas: how deep they lie in the rock, how wide the step round them is, how much
## every wall leans, and how much of the edge above is bare.
const SUNK := 0.32
const STEP_IN := 0.16
const LEAN := 0.07
const BARE := 1.1

## Everything that carries, and everything that is only to be seen.
var b := TileBuilder.new(21)
var loose := TileBuilder.new(22)
## The crowns of trees. Nothing darkens them, so they bring their own shade.
var crowns := TileBuilder.new(23)
## Everything that someone has built: works.at(place, turn), and then the piece.
var works := ConceptWorks.new(b, ConceptBuilder.new(4))
var rng := RandomNumberGenerator.new()
## Metres between the points of plain rock: how large its facets are.
var grain := 1.6

var _bend := FastNoiseLite.new()
## Climbs built so far.
var _bare: Array[Dictionary] = []
var _weak: Array[TileLooseRock] = []


func _init() -> void:
	rng.seed = 5
	loose.solid_faces = false
	crowns.solid_faces = false
	b.wobble = 0.07
	_bend.seed = 3
	_bend.frequency = 0.23


func commit(parent: Node3D) -> void:
	b.commit(parent)
	loose.commit(parent)
	crowns.commit(parent)
	works.done()
	if works.glow._verts:
		parent.add_child(_lamps(works.glow))
	for rock in _weak:
		rock.wall.commit(parent)
		parent.add_child(rock)


## When the physics know the shapes.
func shade(space: PhysicsDirectSpaceState3D) -> void:
	b.shade(space)
	loose.shade(space)
	for rock in _weak:
		rock.wall.shade(space)
		rock.fall_apart()


## A piece as a node of its own, for what moves or comes later: `build` gets the works and calls
## one or more of them. `body` can be an AnimatableBody3D or RigidBody3D; without it, it stands
## still. A plain Node3D gets the looks only. Its origin is where the works have theirs.
static func piece(build: Callable, body: Node3D = null, seed_ := 1) -> Node3D:
	if body == null:
		body = StaticBody3D.new()
	var shapes := TileBuilder.new(seed_)
	var made := ConceptWorks.new(shapes, ConceptBuilder.new(seed_))
	made.rng.seed = seed_
	build.call(made)
	shapes.fill(body)
	if made.glow._verts:
		body.add_child(_lamps(made.glow))
	return body


static func _lamps(from: ConceptBuilder) -> MeshInstance3D:
	var lamps := MeshInstance3D.new()
	lamps.mesh = from.to_mesh()
	var shine := StandardMaterial3D.new()
	shine.vertex_color_use_as_albedo = true
	shine.vertex_color_is_srgb = true
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamps.material_override = shine
	return lamps


# --- Ground ---------------------------------------------------------------------------------

## Ground over whole cells. `kind_at` gives the material at a place (X and Z), or -1 for a
## hole; `height_at` how high it lies.
func ground(cells: Rect2i, kind_at: Callable, height_at: Callable) -> void:
	var from := Vector2(cells.position) * CELL
	var many := Vector2i(cells.size * int(CELL / STEP))
	var spots := []
	for j in many.y + 1:
		var row := []
		for i in many.x + 1:
			var p := from + Vector2(i, j) * STEP
			# Off the straight lines, but not at the borders of a cell.
			if fposmod(p.x, CELL) > 0.01 and fposmod(p.y, CELL) > 0.01:
				p += Vector2(_bend.get_noise_2d(p.x * 9.0, p.y * 9.0), _bend.get_noise_2d(p.y * 9.0 + 50.0, p.x * 9.0)) * 0.55
			row.append([Vector3(p.x, height_at.call(p), p.y), kind_at.call(p)])
		spots.append(row)
	b.use(TilePaint.GRASS)
	for j in many.y:
		for i in many.x:
			var four := [spots[j][i], spots[j][i + 1], spots[j + 1][i + 1], spots[j + 1][i]]
			for t: Array in [[0, 1, 2], [0, 2, 3]] if (i + j) % 2 else [[0, 1, 3], [1, 2, 3]]:
				var p := []
				var uv := []
				var k := []
				for c: int in t:
					p.append(four[c][0])
					uv.append(Vector2(four[c][0].x, four[c][0].z) / TilePaint.METRES)
					k.append(four[c][1])
				if k.min() < 0:
					continue
				b.put(p, UP, TileBuilder.Face.GROUND, [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)], rng.randf_range(0.96, 1.04), Vector3(k[0], k[1], k[2]), uv)


## Green things strewn over an area, only where `kind_at` says it is `on`, and never on a bare
## edge. `what` lists them: tuft, fern, bush, flowers.
func strew(area: Rect2, count: int, on: int, kind_at: Callable, height_at: Callable, what: Array[String]) -> void:
	for i in count:
		var p := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		if kind_at.call(p) != on or bare_at(p, 0.6):
			continue
		var foot := Vector3(p.x, height_at.call(p) - 0.05, p.y)
		match what[rng.randi() % what.size()]:
			"tuft":
				loose.tuft(foot, rng.randf_range(1.0, 1.6))
			"fern":
				loose.fern(foot, rng.randf_range(0.75, 1.0))
			"bush":
				loose.bush(foot, rng.randf_range(0.7, 1.05))
			"flowers":
				loose.flowers(foot, [Color(0.86, 0.83, 0.74), Color(0.52, 0.50, 0.74)][rng.randi() % 2])


# --- Cliffs -------------------------------------------------------------------------------------

## A block of rock with ground on top. `path` is its corners in cells, going round it with the
## rock on the left. Corners, inner and outer, come by themselves. `top_at` gives how high the
## ground on top lies, which may slope down to the foot, and `kind_at` what it is made of.
##
## The whole wall is one uneven mesh with large facets. `climbs` are the places that can be
## climbed: `at` (X and Z near the wall), `wide`, if it does not begin at the foot `from` (metres
## above it), and `loose` if it is cracked and comes down when he stays too long. Such an area is cut out of the mesh and pushed in. Inside it the rock is
## lighter and its bumps are gentle, so that a rope never bends round a corner, and the edge
## above is bare. `open` says where neither turf nor plants belong, such as where water runs.
func cliff(path: Array[Vector2], base: float, top_at: Callable, kind_at: Callable, climbs: Array[Dictionary] = [], open := Callable()) -> void:
	var wall := RockFace.new()
	wall.line = _outline(path)
	wall.long = wall.line[-1].s
	wall.base = base
	wall.top_at = top_at
	for climb in climbs:
		var best := {"off": INF}
		for spot in wall.line:
			var off: float = (spot.at as Vector2).distance_to(climb.at)
			if off < best.off:
				best = {"off": off, "s": spot.s, "at": spot.at, "out": spot.out, "wide": climb.wide, "from": climb.get("from", -9.0), "loose": climb.get("loose", false), "seed": rng.randf() * 90.0}
		wall.climbs.append(best)
		if best.loose:
			var middle: float = (base + wall.top(best.s)) / 2.0
			var rock := TileLooseRock.new()
			rock.position = wall.place(Vector2(best.s, middle), -SUNK)
			rock.rotation.y = atan2(best.out.x, best.out.y)
			rock.size = Vector2(best.wide + 1.6, wall.top(best.s) - base + 1.4)
			rock.shape_seed = 1 + _weak.size()
			best.rock = rock
			_weak.append(rock)
	_bare.append_array(wall.climbs)
	_rock(wall)
	_top(wall, kind_at, open)
	_foot(wall, open)


## Points round the block, a quarter of a metre apart, with rounded corners. Each: where it is,
## the same without the bends, the way out, and how far along it is.
func _outline(path: Array[Vector2]) -> Array[Dictionary]:
	var line: Array[Dictionary] = []
	var count := path.size()
	var add := func(p: Vector2, out: Vector2) -> void:
		var s := 0.0 if line.is_empty() else (line[-1].s as float) + (line[-1].straight as Vector2).distance_to(p)
		line.append({"straight": p, "at": p + out * _bend.get_noise_2d(p.x, p.y) * 0.5, "out": out, "s": s})
	for i in count:
		var a := path[i] * CELL
		var c := path[(i + 1) % count] * CELL
		var way := (c - a).normalized()
		var out := Vector2(-way.y, way.x)
		var long := a.distance_to(c) - 2.0
		var pieces := maxi(roundi(long / 0.25), 1)
		for k in pieces + 1:
			add.call(a + way * (1.0 + long * k / pieces), out)
		var next := (path[(i + 2) % count] * CELL - c).normalized()
		var other := Vector2(-next.y, next.x)
		for k: int in range(1, 6):
			var t := k / 6.0
			add.call((c - way).lerp(c, t).lerp(c.lerp(c + next, t), t), out.slerp(other, t).normalized())
	add.call(line[0].straight, line[0].out)
	return line


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Whether a place on top belongs to the bare edge over a climb.
func bare_at(p: Vector2, more := 0.0) -> bool:
	return not _bare_spot(p, more).is_empty()


func _bare_spot(p: Vector2, more := 0.0) -> Dictionary:
	for spot in _bare:
		var off: Vector2 = p - spot.at
		var depth: float = BARE + _bend.get_noise_2d(p.x * 4.0, p.y * 4.0) * 0.5 + more
		if absf(off.dot((spot.out as Vector2).orthogonal())) < spot.wide / 2.0 + more and off.dot(spot.out) > -depth and off.dot(spot.out) < 0.9:
			return spot
	return {}


## One wall, laid out flat while it is made: S is how far along it, Y how high.
class RockFace:
	var line: Array[Dictionary] = []
	var long := 0.0
	var base := 0.0
	var top_at: Callable
	var climbs: Array[Dictionary] = []
	## Points on the flat, how far each stands out, and three to a facet.
	var flat := PackedVector2Array()
	var outs := PackedFloat32Array()
	var facets := PackedInt32Array()
	## Facets by the metre along the wall.
	var near := {}
	## How far out a place is that no facet covers, if it can be told.
	var guess := Callable()
	## From what height it leans back, by S, if not from its top.
	var lean_from := Callable()

	## Where on the outline S is, and the way out there.
	func spot(s: float) -> Array[Vector2]:
		s = fposmod(s, long)
		var low := 0
		var high := line.size() - 1
		while high - low > 1:
			var middle := (low + high) / 2
			if line[middle].s <= s:
				low = middle
			else:
				high = middle
		var t := clampf(inverse_lerp(line[low].s, line[high].s, s), 0.0, 1.0)
		return [(line[low].at as Vector2).lerp(line[high].at, t), (line[low].out as Vector2).lerp(line[high].out, t).normalized()]

	func top(s: float) -> float:
		var here := spot(s)
		var high: float = top_at.call(here[0] - here[1] * 0.3)
		# Where a slope comes down it goes on into the ground, without a step.
		return high if high - base > 0.6 else minf(high, top_at.call(here[0] + here[1] * 0.45))

	## Into the world. It leans back a little.
	func place(p: Vector2, out: float) -> Vector3:
		var here := spot(p.x)
		var from: float = lean_from.call(p.x) if lean_from.is_valid() else top(p.x)
		var at := here[0] + here[1] * (out + LEAN * (from - p.y))
		return Vector3(at.x, p.y, at.y)

	## How far the finished mesh stands out at a place.
	func out_at(p: Vector2) -> float:
		for t: int in near.get(floori(p.x), []):
			var a := flat[facets[t]]
			var b := flat[facets[t + 1]]
			var c := flat[facets[t + 2]]
			var whole := (b - a).cross(c - a)
			var u := (b - p).cross(c - p) / whole
			var v := (c - p).cross(a - p) / whole
			if u > -0.001 and v > -0.001 and u + v < 1.001:
				return outs[facets[t]] * u + outs[facets[t + 1]] * v + outs[facets[t + 2]] * (1.0 - u - v)
		return guess.call(p) if guess.is_valid() else 0.0


## The sides of a climb at height `y`, along the wall: uneven, as where rock has fallen off.
func _sides(climb: Dictionary, y: float) -> Vector2:
	var half: float = climb.wide / 2.0
	return Vector2(climb.s - half + _bend.get_noise_2d(y * 1.9, climb.seed) * 0.9, climb.s + half + _bend.get_noise_2d(y * 1.9, climb.seed + 40.0) * 0.9)


## The unevenness of the plain rock: tall shapes that go in and out, and smaller ones on them.
func _bumps(p: Vector2) -> float:
	return _bend.get_noise_2d(p.x * 1.9, p.y * 0.45 + 200.0) * 0.75 + _bend.get_noise_2d(p.x * 4.5, p.y * 3.1 + 300.0) * 0.28


## The same shapes inside a climb, but gentle.
func _soft_bumps(p: Vector2) -> float:
	return _bend.get_noise_2d(p.x * 1.2, p.y * 0.9 + 200.0) * 0.36 - SUNK


func _rock(wall: RockFace) -> void:
	const PLAIN := 0
	const RIM := 1
	const CLIMB := 2
	var points: Array[Vector2] = []
	var outs: Array[float] = []
	var sorts: Array[int] = []
	var add := func(p: Vector2, out: float, sort: int) -> void:
		points.append(p)
		outs.append(out)
		sorts.append(sort)
	var bottom := wall.base - 0.6
	# The outline of each climb twice: on the plain rock, and a hand further in, sunk.
	for climb in wall.climbs:
		var top := wall.top(climb.s)
		var from := maxf(wall.base + climb.from, bottom)
		var raised: bool = from > bottom
		var steps := maxi(roundi((top - from) / 0.5), 2)
		for i in steps + 1:
			var y := lerpf(from, top, float(i) / steps)
			var sides := _sides(climb, y)
			for way: float in [1.0, -1.0]:
				var side := sides.x if way > 0.0 else sides.y
				if i == 0 and raised:
					side += way * 0.3
				var rim := Vector2(side, y)
				add.call(rim, clampf(_bumps(rim), -0.05, 0.14) + 0.05, RIM)
				var inner := Vector2(side + way * STEP_IN, y + (STEP_IN if i == 0 and raised else 0.0))
				add.call(inner, _soft_bumps(inner), CLIMB)
		if raised:
			var sides := _sides(climb, from)
			var pieces := maxi(roundi((sides.y - sides.x) / 0.5), 2)
			for i in range(1, pieces):
				var s := lerpf(sides.x + 0.3, sides.y - 0.3, float(i) / pieces)
				var rim := Vector2(s, from + _bend.get_noise_2d(s * 5.0, climb.seed) * 0.5)
				add.call(rim, clampf(_bumps(rim), -0.05, 0.14) + 0.05, RIM)
				if absf(s - climb.s) < climb.wide / 2.0 - 0.35:
					add.call(rim + Vector2(0, STEP_IN), _soft_bumps(rim), CLIMB)
	var fixed := points.size()
	var put_in := func(p: Vector2, room: float) -> void:
		for i in fixed:
			if points[i].distance_squared_to(p) < room * room:
				return
		var inside := false
		for climb in wall.climbs:
			var sides := _sides(climb, p.y)
			inside = inside or (p.x > sides.x and p.x < sides.y and p.y > wall.base + climb.from)
		add.call(p, _soft_bumps(p) if inside else _bumps(p) + rng.randf_range(-0.17, 0.17), CLIMB if inside else PLAIN)
	# Along the brink and the foot, and then all over, off the straight lines.
	var count := roundi(wall.long / 0.6)
	for i in count:
		var s := wall.long * i / count
		put_in.call(Vector2(s, wall.top(s)), 0.2)
	count = roundi(wall.long / grain)
	for i in count:
		put_in.call(Vector2(wall.long * i / count, bottom), 0.3)
		var top := wall.top(wall.long * (i + 0.5) / count)
		var rows := roundi((top - bottom) / grain)
		for j in range(1, rows):
			var p := Vector2(wall.long * (i + 0.5 * (j % 2)) / count + rng.randf_range(-0.42, 0.42) * grain / 1.6, lerpf(bottom, top, float(j) / rows) + rng.randf_range(-0.42, 0.42) * grain / 1.6)
			if p.y < wall.top(p.x) - 0.4 and p.y > bottom + 0.3:
				put_in.call(p, 0.42 * grain / 1.6)
	# It goes round, so both ends are carried on with a piece of the other.
	for i in points.size():
		for turn: float in [-1.0, 1.0]:
			var p := points[i] + Vector2(wall.long * turn, 0)
			if p.x > -3.5 and p.x < wall.long + 3.5:
				add.call(p, outs[i], sorts[i])
	wall.flat = PackedVector2Array(points)
	wall.outs = PackedFloat32Array(outs)
	var found := Geometry2D.triangulate_delaunay(wall.flat)
	var none := Vector4(9, 0, 0, 0)
	for t in range(0, found.size(), 3):
		var three := [found[t], found[t + 1], found[t + 2]]
		var middle := (points[three[0]] + points[three[1]] + points[three[2]]) / 3.0
		if middle.x < -1.5 or middle.x > wall.long + 1.5 or middle.y > wall.top(middle.x) + 0.02:
			continue
		if absf((points[three[1]] - points[three[0]]).cross(points[three[2]] - points[three[0]])) < 0.004:
			continue
		var first := wall.facets.size()
		wall.facets.append_array(PackedInt32Array(three))
		var xs := [points[three[0]].x, points[three[1]].x, points[three[2]].x]
		for metre in range(floori(xs.min()), floori(xs.max()) + 1):
			if not wall.near.has(metre):
				wall.near[metre] = []
			wall.near[metre].append(first)
		if middle.x < 0.0 or middle.x >= wall.long:
			continue
		var kinds := three.map(func(i: int) -> int: return sorts[i])
		var p := three.map(func(i: int) -> Vector3: return wall.place(points[i], outs[i]))
		var climbing: bool = kinds.min() == CLIMB
		var step: bool = kinds.has(CLIMB) and not climbing
		# What stands out has caught more light than what lies deep.
		var shine: float = 1.0 + (outs[three[0]] + outs[three[1]] + outs[three[2]]) / 3.0 * 0.35
		var into := b
		if climbing:
			for climb in wall.climbs:
				if climb.loose and absf(middle.x - climb.s) < climb.wide / 2.0 + 1.0:
					into = climb.rock.wall
		into.use(TilePaint.DARK_ROCK if not climbing else TilePaint.CLIMBABLE if into == b else TilePaint.LOOSE, Color(0.66, 0.66, 0.7) if step else Color.WHITE)
		var tone := rng.randf_range(0.97, 1.05) if climbing else rng.randf_range(0.9, 1.07) * shine
		into.climbable = climbing
		into.put(p, _v(wall.spot(middle.x)[1], 0), TileBuilder.Face.PLAIN, [none, none, none], tone, Vector3.ONE * into.kind)
		into.climbable = false


## The ground on top, in one piece right out to the rock, and the turf that lies over the edge
## and follows every bend of it. The turf is only to be seen: he climbs on the rock behind it.
func _top(wall: RockFace, kind_at: Callable, open: Callable) -> void:
	var brink: Array[Vector2] = []
	for p in wall.flat:
		if p.x >= 0.0 and p.x < wall.long and absf(p.y - wall.top(p.x)) < 0.001:
			brink.append(p)
	brink.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	var rim := PackedVector3Array()
	for p in brink:
		rim.append(wall.place(p, wall.out_at(p)))
	_lay_ground(rim, wall.top_at, kind_at)

	const DEPTHS: Array[float] = [0.0, 0.1, 0.3, 0.5, 0.72, 0.95, 1.2]
	var columns: Array[Dictionary] = []
	var count := roundi(wall.long / 0.2)
	# At every corner of the brink too, so that it lies close.
	var places: Array[float] = []
	for i in count:
		places.append(wall.long * i / count)
	for p in brink:
		places.append(p.x)
	places.sort()
	var went := 0.0
	for s in places:
		if columns and s - columns[-1].s < 0.04:
			continue
		var top := wall.top(s)
		var tall := top - wall.base
		var here := wall.spot(s)
		var share := clampf(tall / 1.6, 0.0, 1.0)
		var hang := (0.5 + absf(_bend.get_noise_2d(here[0].x * 3.0 + 30.0, here[0].y * 3.0)) * 1.3) * share
		for climb in wall.climbs:
			var sides := _sides(climb, top)
			# Shorter and shorter towards the bare edge.
			hang *= smoothstep(0.02, 0.5, maxf(sides.x - s, s - sides.y))
		if tall < 0.3 or (open.is_valid() and open.call(here[0])):
			hang = 0.0
		var points := PackedVector3Array()
		for depth in DEPTHS:
			var p := Vector2(s, top - depth * share)
			points.append(wall.place(p, wall.out_at(p) + minf(depth * 0.5, 0.05)) + UP * (0.012 if depth == 0.0 else 0.0))
		if columns:
			went += (columns[-1].points[1] as Vector3).distance_to(points[1])
		columns.append({"s": s, "out": _v(here[1], 0), "points": points, "hang": hang, "went": went, "share": share})
	for i in columns.size():
		_drape(columns[i], columns[(i + 1) % columns.size()], DEPTHS)


## Turf over the edge between two columns.
func _drape(one: Dictionary, two: Dictionary, depths: Array[float]) -> void:
	if minf(one.hang, two.hang) < 0.06:
		return
	var lit := ((one.out + two.out) as Vector3 * 0.5 + UP * 1.1).normalized()
	var far: float = two.went if two.went > one.went else one.went + 0.2
	loose.use(TilePaint.HANGING)
	for k in depths.size() - 1:
		if depths[k] > maxf(one.hang, two.hang):
			break
		var p := [one.points[k], two.points[k], two.points[k + 1], one.points[k + 1]]
		var uv := [Vector2(one.went, depths[k]), Vector2(far, depths[k]), Vector2(far, depths[k + 1]), Vector2(one.went, depths[k + 1])]
		var more := []
		for c: Array in [[one, k], [two, k], [two, k + 1], [one, k + 1]]:
			more.append(Vector4(c[0].hang - depths[c[1]] * c[0].share + 0.05, 0.3 * minf(c[0].hang / 0.4, 1.0), 0, 0))
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			loose.put([p[t[0]], p[t[1]], p[t[2]]], lit, TileBuilder.Face.FRINGE, [more[t[0]], more[t[1]], more[t[2]]], 1.0, Vector3.ONE * loose.kind,
					[uv[t[0]] / TilePaint.METRES, uv[t[1]] / TilePaint.METRES, uv[t[2]] / TilePaint.METRES], lit)


## One sheet from edge to edge, so that nothing lies double.
func _lay_ground(brink: PackedVector3Array, top_at: Callable, kind_at: Callable) -> void:
	var spots := PackedVector2Array()
	var heights := PackedFloat32Array()
	for p in brink:
		spots.append(Vector2(p.x, p.z))
		heights.append(p.y)
	var rim := spots.duplicate()
	var area := Rect2(rim[0], Vector2.ZERO)
	for p in rim:
		area = area.expand(p)
	var add := func(p: Vector2, keep: float) -> void:
		if not Geometry2D.is_point_in_polygon(p, rim):
			return
		for q in spots if keep < 0.3 else rim:
			if q.distance_squared_to(p) < keep * keep:
				return
		spots.append(p)
		heights.append(top_at.call(p))
	for spot in _bare:
		for deep: float in [0.75, BARE, BARE + 0.3]:
			for k in range(-8, 9):
				add.call(spot.at - spot.out * deep + (spot.out as Vector2).orthogonal() * k * spot.wide / 14.0, 0.2)
	for j in range(floori(area.position.y), ceili(area.end.y) + 1):
		for i in range(floori(area.position.x), ceili(area.end.x) + 1):
			var p := Vector2(i, j)
			add.call(p + Vector2(_bend.get_noise_2d(p.x * 9.0, p.y * 9.0), _bend.get_noise_2d(p.y * 9.0 + 50.0, p.x * 9.0)) * 0.5, 0.45)
	var found := Geometry2D.triangulate_delaunay(spots)
	for t in range(0, found.size(), 3):
		var three := [found[t], found[t + 1], found[t + 2]]
		if not Geometry2D.is_point_in_polygon((spots[three[0]] + spots[three[1]] + spots[three[2]]) / 3.0, rim):
			continue
		var p := []
		var uv := []
		var k := []
		for c: int in three:
			p.append(_v(spots[c], heights[c]))
			uv.append(spots[c] / TilePaint.METRES)
			var bare := _bare_spot(spots[c])
			k.append(kind_at.call(spots[c]) if bare.is_empty() else TilePaint.LOOSE if bare.loose else TilePaint.CLIMBABLE)
		b.put(p, UP, TileBuilder.Face.GROUND, [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)], rng.randf_range(0.97, 1.03), Vector3(k[0], k[1], k[2]), uv)


## Stones that have come down, and grass at the foot of the rock. Nothing in front of a climb.
func _foot(wall: RockFace, open: Callable) -> void:
	for spot in wall.line:
		var s: float = spot.s
		if (open.is_valid() and open.call(spot.at)) or wall.top(s) - wall.base < 1.0 \
				or wall.climbs.any(func(climb: Dictionary) -> bool: return absf(climb.s - s) < climb.wide / 2.0 + 0.9):
			continue
		var foot := Vector2(s, wall.base)
		var at := wall.place(foot, wall.out_at(foot) + rng.randf_range(0.2, 0.55)) - UP * 0.05
		var lot := rng.randf()
		if lot < 0.05:
			var size := rng.randf_range(0.25, 0.5)
			var into := b if size > 0.35 else loose
			into.use(TilePaint.DARK_ROCK)
			into.stone(at + UP * size * 0.25, Vector3(size, size * 0.7, size * 0.85), 7)
		elif lot < 0.15:
			loose.tuft(at, rng.randf_range(0.8, 1.2))
		elif lot < 0.18:
			loose.fern(at, rng.randf_range(0.7, 0.95))


## A shelf sticking out of a wall, wide enough to stand on.
func shelf(at: Vector3, out: Vector3, wide: float, deep := 1.7) -> void:
	var along := UP.cross(out)
	b.use(TilePaint.DARK_ROCK)
	var planes: Array[Plane] = []
	for cut: Array in [[UP, at], [Vector3.DOWN, at - UP * 1.1], [out + UP * 0.12, at + out * deep], [-out, at - out], [out * 0.9 - UP * 1.2, at + out * deep - UP * 0.35],
			[along + out * 0.45, at + along * wide * 0.5 + out * deep * 0.55], [-along + out * 0.3, at - along * wide * 0.5 + out * deep * 0.65],
			[along - UP * 0.5, at + along * wide * 0.5 - UP * 0.2], [-along - UP * 0.4, at - along * wide * 0.5 - UP * 0.2]]:
		planes.append(Plane((cut[0] as Vector3).normalized(), cut[1] as Vector3))
	b.solid(planes)


## A natural arch of rock with turf on its back, between two feet on the ground. `high` is how
## high its top lies over the first foot, and `thick` how thick it is there; the feet are heavier.
func rock_arch(from: Vector3, to: Vector3, high: float, thick := 5.0, wide := 7.0) -> void:
	const ROUND := 10
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	var side := way.cross(UP).normalized()
	var pieces := maxi(roundi(way.length() / 3.0), 8)
	var rings: Array[PackedVector3Array] = []
	for i in pieces + 1:
		var t := float(i) / pieces
		# Steep at the feet, broad on top.
		var u := absf(t * 2.0 - 1.0)
		var heavy := 1.0 + 0.9 * pow(u, 3.0)
		var middle := from.lerp(to, t) + UP * ((high - thick * 0.5) * (1.0 - pow(u, 2.6)) - 1.0 * pow(u, 8.0))
		var along := (way.normalized() + UP * (-signf(t - 0.5) * pow(u, 1.6) * 2.6 * high / way.length())).normalized()
		var up := side.cross(along).normalized()
		var ring := PackedVector3Array()
		for k in ROUND:
			var a := TAU * k / ROUND
			var out := side * cos(a) * wide * 0.5 * heavy + up * sin(a) * thick * 0.5 * heavy
			var p := middle + out
			var bump := _bend.get_noise_3d(p.x * 0.7, p.y * 0.7, p.z * 0.7) * 1.7 + _bend.get_noise_3d(p.x * 2.1, p.y * 2.1, p.z * 2.1) * 0.6
			ring.append(p + out.normalized() * bump * (0.35 if sin(a) > 0.7 else 1.0))
		rings.append(ring)
	var none := Vector4(9, 0, 0, 0)
	for i in pieces:
		var inside := (rings[i][0] + rings[i][ROUND / 2] + rings[i + 1][0] + rings[i + 1][ROUND / 2]) / 4.0
		for k in ROUND:
			var next := (k + 1) % ROUND
			var four := [rings[i][k], rings[i][next], rings[i + 1][next], rings[i + 1][k]]
			for three: Array in [[0, 1, 2], [0, 2, 3]] if (i + k) % 2 else [[0, 1, 3], [1, 2, 3]]:
				var p := three.map(func(c: int) -> Vector3: return four[c])
				var out: Vector3 = (p[0] + p[1] + p[2]) / 3.0 - inside
				var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
				var green: bool = absf(n.y) > 0.72 and out.y > 0.0
				b.use(TilePaint.GRASS if green else TilePaint.DARK_ROCK)
				b.put(p, out, TileBuilder.Face.PLAIN, [none, none, none], rng.randf_range(0.92, 1.07), Vector3.ONE * b.kind)


func boulder(at: Vector3, size: float) -> void:
	b.use(TilePaint.DARK_ROCK)
	b.stone(at + UP * size * 0.4, Vector3(size, size * 0.75, size * 0.85), 10)


# --- Trees ----------------------------------------------------------------------------------------

## About ten metres tall at size 1.
func spruce(foot: Vector3, size := 1.0) -> void:
	b.use(TilePaint.BARK)
	b.bar(foot - UP * 0.2, foot + UP * 4.0 * size, _ring(0.36 * size, 7), 0.72)
	for i in 5:
		var out := Vector3.RIGHT.rotated(UP, TAU * i / 5 + 0.4)
		loose.use(TilePaint.BARK)
		loose.bar(foot + out * 0.18 * size + UP * 0.55 * size, foot + out * 0.85 * size - UP * 0.08, _ring(0.15 * size, 5), 0.45)
	var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)) * size
	var skirts := 7
	for k in skirts:
		var t := float(k) / (skirts - 1)
		var low := lerpf(2.2, 8.4, t) * size
		var high := low + lerpf(2.6, 1.9, t) * size
		var radius := lerpf(2.6, 0.62, pow(t, 0.9)) * size
		var peak := foot + UP * high + lean * high / 9.0
		var middle := foot + UP * low + lean * low / 9.0
		var turn := rng.randf() * TAU
		var sides := 9
		var hem := PackedVector3Array()
		for i in sides + 1:
			var out := Vector3.RIGHT.rotated(UP, turn + TAU * (i % sides) / sides)
			var reach := radius * (1.08 if i % sides % 2 == 0 else 0.86)
			hem.append(middle + out * reach - UP * (0.5 if i % sides % 2 == 0 else 0.1) * size)
		var tone := lerpf(0.88, 1.2, t) * rng.randf_range(0.95, 1.05)
		loose.use(TilePaint.NEEDLES)
		for i in sides:
			var out := (hem[i] + hem[i + 1]) / 2.0 - middle
			_bough(peak, hem[i], hem[i + 1], (Vector3(out.x, 0, out.z).normalized() + UP * 0.8).normalized(), tone, 0.55 * minf(size, 1.0))
			# The dark inside, seen from below.
			loose.use(TilePaint.NEEDLES, Color(0.4, 0.42, 0.45))
			_bough(middle + UP * 0.7 * size, hem[i], hem[i + 1], Vector3.DOWN, 1.0, 0.55 * minf(size, 1.0))
			loose.use(TilePaint.NEEDLES)


## A triangle of needles from the trunk out to a ragged hem. The boughs hang towards the hem.
func _bough(peak: Vector3, a: Vector3, c: Vector3, lit: Vector3, tone: float, ragged: float) -> void:
	var along := (c - a).normalized()
	var high := (peak - a).slide(along).length()
	var went := rng.randi_range(0, 127) * TilePaint.PIXEL
	var uv := [Vector2(went + (peak - a).dot(along), -high) / TilePaint.METRES, Vector2(went, 0) / TilePaint.METRES, Vector2(went + a.distance_to(c), 0) / TilePaint.METRES]
	loose.put([peak, a, c], lit, TileBuilder.Face.FRINGE, [Vector4(high, ragged, 0, 0), Vector4(0, ragged, 0, 0), Vector4(0, ragged, 0, 0)], tone, Vector3.ONE * TilePaint.NEEDLES, uv, lit)


## A broad old tree, about nine metres tall at size 1: a thick trunk that forks into boughs,
## each with a heavy clump of leaves.
func oak(foot: Vector3, size := 1.0) -> void:
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)) * size
	var fork := foot + UP * 2.9 * size + lean
	b.use(TilePaint.BARK)
	b.bar(foot - UP * 0.2, foot + UP * 1.3 * size + lean * 0.25, _ring(0.62 * size, 8), 0.74)
	b.bar(foot + UP * 1.24 * size + lean * 0.22, fork, _ring(0.47 * size, 8), 0.86)
	loose.use(TilePaint.BARK)
	for i in 6:
		var out := Vector3.RIGHT.rotated(UP, TAU * i / 6.0 + rng.randf_range(-0.25, 0.25))
		loose.bar(foot + out * 0.3 * size + UP * 0.75 * size, foot + out * rng.randf_range(1.15, 1.5) * size - UP * 0.12, _ring(0.24 * size, 5), 0.4)
	var turn := rng.randf() * TAU
	for i in 5:
		var out := Vector3.RIGHT.rotated(UP, turn + TAU * i / 5.0 + rng.randf_range(-0.2, 0.2))
		var at := fork + (out * rng.randf_range(1.9, 2.4) + UP * rng.randf_range(1.3, 2.3)) * size
		loose.use(TilePaint.BARK)
		loose.bar(fork - UP * 0.3 * size, fork.lerp(at, 0.55) - UP * 0.15 * size, _ring(0.26 * size, 6), 0.6)
		loose.bar(fork.lerp(at, 0.46) - UP * 0.16 * size, at, _ring(0.185 * size, 5), 0.5)
		_clump(at + UP * 0.35 * size, Vector3(1.75, 1.15, 1.75) * size * rng.randf_range(0.9, 1.1), Color(0.92, 0.95, 0.88), 0.42 * size)
	_clump(fork + UP * 4.2 * size + lean * 0.3, Vector3(2.2, 1.5, 2.2) * size, Color(1.06, 1.06, 0.92), 0.42 * size)
	_clump(fork + UP * 2.7 * size, Vector3(2.3, 1.3, 2.3) * size, Color(0.86, 0.9, 0.86), 0.42 * size)


## Slender and light, about eight metres at size 1.
func birch(foot: Vector3, size := 1.0) -> void:
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 0.7 * size
	var bend := foot + UP * 3.2 * size + lean * 0.25
	var peak := foot + UP * 7.2 * size + lean
	b.use(TilePaint.BIRCH)
	b.bar(foot - UP * 0.2, bend, _ring(0.2 * size, 7), 0.8)
	b.bar(bend - UP * 0.05, peak, _ring(0.16 * size, 6), 0.35)
	loose.use(TilePaint.BARK)
	for i in 4:
		var out := Vector3.RIGHT.rotated(UP, TAU * i / 4.0 + 0.3)
		loose.bar(foot + out * 0.08 * size + UP * 0.32 * size, foot + out * 0.5 * size - UP * 0.08, _ring(0.11 * size, 5), 0.4)
	var turn := rng.randf() * TAU
	for i in 6:
		var t := i / 5.0
		var out := Vector3.RIGHT.rotated(UP, turn + i * 2.4)
		var from := bend.lerp(peak, t * 0.85)
		var at := from + (out * lerpf(1.35, 0.35, t) + UP * lerpf(0.55, 0.6, t)) * size
		loose.use(TilePaint.BIRCH, Color(0.8, 0.78, 0.75))
		loose.bar(from, at, _ring(0.07 * size, 4), 0.5)
		_clump(at, Vector3(1.05, 0.8, 1.05) * size * lerpf(1.1, 0.75, t), Color(1.28, 1.24, 0.9), 0.32 * size)


## A clump of leaves: a rough lump, dark below and light on top, with leaves sticking out.
func _clump(at: Vector3, size: Vector3, color: Color, leaf: float) -> void:
	var dark := Color(color.r * 0.62, color.g * 0.66, color.b * 0.7)
	crowns.wobble = 0.08
	crowns.top_from = 0.3
	crowns.use(TilePaint.LEAVES, dark, TilePaint.LEAVES, color)
	crowns.stone(at, size, 17)
	var count := roundi(26.0 * size.x * size.x / (leaf * leaf * 8.0) + 14.0)
	for i in count:
		var y := 1.0 - 1.6 * (i + 0.5) / count
		var side := sqrt(1.0 - y * y)
		var out := Vector3(cos(i * 2.4) * side, y, sin(i * 2.4) * side)
		var light := rng.randf_range(0.92, 1.12) * lerpf(0.66, 1.08, smoothstep(-0.5, 0.6, y))
		crowns.use(TilePaint.LEAVES, Color(color.r * light, color.g * light, color.b * light))
		var way := (out + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.5, 0.5))).normalized()
		crowns.blade(at + out * size * rng.randf_range(0.74, 0.9), way * leaf, leaf * 0.95, leaf * 0.35, 2)


func _ring(radius: float, sides: int) -> PackedVector2Array:
	var section := PackedVector2Array()
	for i in sides:
		section.append(Vector2.from_angle(TAU * i / sides) * radius)
	return section


# --- Water ---------------------------------------------------------------------------------------------

## Still or running water at height `y` over whole cells. `bed_at` is the height of the bottom,
## `flow_at` gives how fast it runs towards +Z and how much it foams, both 0 to 1.
func water(parent: Node3D, cells: Rect2i, y: float, bed_at: Callable, flow_at: Callable) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	const FINE := 0.5
	var from := Vector2(cells.position) * CELL
	var many := Vector2i(cells.size * int(CELL / FINE))
	for j in many.y:
		for i in many.x:
			var four: Array[Vector2] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				four.append(from + Vector2(i + c.x, j + c.y) * FINE)
			if four.all(func(p: Vector2) -> bool: return bed_at.call(p) > y + 0.05):
				continue
			for k: int in [0, 1, 2, 0, 2, 3]:
				var p := four[k]
				var runs: Vector2 = flow_at.call(p)
				made.set_color(Color(clampf((y - bed_at.call(p)) / 2.0, 0, 1), runs.x, runs.y))
				made.set_normal(UP)
				made.set_uv(p)
				made.add_vertex(_v(p, y))
	_show_water(parent, made)


## A fall down the front of a wall, from `top` (the middle of its brink) to the height `foot`.
func waterfall(parent: Node3D, top: Vector3, wide: float, foot: float, back := 2.5) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Along its way: how far out, how high, foam.
	var way: Array[Vector3] = [Vector3(-back, 0, 0.05), Vector3(-0.4, 0, 0.1), Vector3(0.25, -0.12, 0.3)]
	var drop := top.y - foot
	for i in 9:
		var t := (i + 1) / 9.0
		way.append(Vector3(0.45 + 0.75 * sqrt(t), lerpf(-0.45, -drop, t), lerpf(0.2, 0.42, t * t)))
	var went := 0.0
	var pieces := 6
	for i in way.size() - 1:
		var long := Vector2(way[i].x, way[i].y).distance_to(Vector2(way[i + 1].x, way[i + 1].y))
		for k in pieces:
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var s: float = (k + c[0]) / float(pieces) - 0.5
				var step := way[i + c[1]]
				# Rounded in front, and white along the sides.
				var bulge := (0.25 - s * s) * 1.1 * smoothstep(0.0, 1.2, step.x)
				var x := s * wide * (1.0 + 0.12 * clampf(-step.y / 6.0, 0, 1))
				made.set_color(Color(0.45, 1.0, step.z + s * s * 0.3))
				made.set_normal(UP)
				made.set_uv(Vector2(x, went + long * c[1]))
				made.add_vertex(top + Vector3(x, step.y, step.x + bulge))
		went += long
	_show_water(parent, made)


func _show_water(parent: Node3D, made: SurfaceTool) -> void:
	var sheet := MeshInstance3D.new()
	sheet.mesh = made.commit()
	sheet.material_override = TilePaint.water()
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sheet)
