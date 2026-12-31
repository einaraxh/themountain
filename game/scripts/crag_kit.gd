class_name CragKit
extends ActOneKit
## Builds a large wall out of a Crag: give it one in `crag`, and call cliff(). The front of the
## wall is the first side of the path. Points are laid exactly along the edges between its faces,
## so that the great shapes stay sharp, and only few on the faces themselves.

## Metres between the places where it looks for edges.
const LOOK := 0.8

var crag: Crag
## The land behind the brink, if it is not what the brink says. Few points lie there, so where
## the brink is broken in blocks this has to stay under it, or it sticks up as thorns.
var land_at := Callable()

## Whether every edge is worked out and laid exactly. The first base was made without that.
var exact := true
## Where along the wall the brink bends, if that has to be exact too, and how high the wall was
## before bites were taken out of it, by metres along: it leans back as it did then.
var bends := PackedFloat32Array()
var lean_from := Callable()

static var _paint: ShaderMaterial


## Whether it is large rock, to be seen from afar.
var large := false


func commit(parent: Node3D) -> void:
	super(parent)
	if crag or large:
		b._mesh.material_override = far_paint()


## The paint of the tiles, but calmer the further away it is: the texture comes back every nine
## metres, and over a whole mountain that looks like noise.
static func far_paint() -> ShaderMaterial:
	if _paint == null:
		_paint = TilePaint.surface().duplicate()
		_paint.set_shader_parameter(&"calm_far", 0.85)
	return _paint


func _lay_ground(brink: PackedVector3Array, top_at: Callable, kind_at: Callable) -> void:
	super(brink, land_at if land_at.is_valid() else top_at, kind_at)


## No turf across a break in the brink.
func _drape(one: Dictionary, two: Dictionary, depths: Array[float]) -> void:
	for k in depths.size():
		var gap: Vector3 = two.points[k] - one.points[k]
		if crag and (gap.length() > 0.7 or absf(gap.y) > 0.4):
			return
	super(one, two, depths)


func _rock(wall: RockFace) -> void:
	if crag == null:
		super(wall)
		return
	wall.lean_from = lean_from
	wall.guess = func(p: Vector2) -> float: return crag.at(p.x, p.y - wall.base).x if p.x > 0.0 and p.x < crag.long else 0.0
	var bottom := wall.base - 0.8
	var points: Array[Vector2] = []
	var outs: Array[float] = []
	var ids: Array[int] = []
	var near := {}
	var add := func(p: Vector2, out: float, id: int) -> void:
		points.append(p)
		outs.append(out)
		ids.append(id)
		near.get_or_add(Vector2i(p.floor()), []).append(p)
	var free := func(p: Vector2, room: float) -> bool:
		var cell := Vector2i(p.floor())
		var far := ceili(room)
		for j in range(-far, far + 1):
			for i in range(-far, far + 1):
				for q: Vector2 in near.get(cell + Vector2i(i, j), []):
					if q.distance_squared_to(p) < room * room:
						return false
		return true
	# The height over the foot, as the crag counts.
	var ask := func(p: Vector2) -> Vector2: return crag.at(p.x, p.y - wall.base)
	# Between two places on different faces: the point on the edge itself, or two if it is a step.
	var meet := func(a: Vector2, c: Vector2, along_top: bool, room: float) -> void:
		var one: Vector2 = ask.call(a)
		var two: Vector2 = ask.call(c)
		if one.y == two.y or exact and minf(one.y, two.y) >= 0.0 and a.y > bottom and not along_top:
			return
		for i in 7:
			var m := (a + c) / 2.0
			if along_top:
				m.y = wall.top(m.x)
			var here: Vector2 = ask.call(m)
			if here.y == one.y:
				a = m
				one = here
			else:
				c = m
				two = here
		if not free.call(a, room):
			return
		if absf(one.x - two.x) < 0.12:
			add.call(a, one.x, int(one.y))
			return
		# What stands out keeps its place, what lies deeper begins a little further away.
		var way := (c - a).normalized() * 0.16
		if along_top:
			way.y = 0.0
		for side: Array in [[a - way, one], [c + way, two]]:
			var p: Vector2 = side[0]
			if along_top:
				p.y = wall.top(p.x)
			if not exact or free.call(p, 0.08):
				add.call(p, side[1].x, int(side[1].y))
	if exact:
		for s in bends:
			var p := Vector2(s, wall.top(s))
			var here: Vector2 = ask.call(p)
			add.call(p, here.x, int(here.y))
		# So close to each other that no facet can reach across an edge.
		var seams := crag.seams(60.0)
		for i in range(0, seams.size(), 2):
			var way := (seams[i + 1] - seams[i])
			var went := 0.0
			var last := false
			while true:
				var p := seams[i] + way.normalized() * went
				var on := p + Vector2(0, wall.base)
				if on.y > bottom + 0.15 and on.y < wall.top(on.x) - 0.15 and on.x > 0.2 and on.x < crag.long - 0.2 and free.call(on, 0.12):
					var here: Vector2 = ask.call(on)
					if here.y >= 0.0:
						add.call(on, here.x, int(here.y))
				if last:
					break
				var nearest := 1.7
				for k in range(0, seams.size(), 2):
					var off := Geometry2D.get_closest_point_to_segment(p, seams[k], seams[k + 1]).distance_to(p)
					if off > 0.02:
						nearest = minf(nearest, off)
				went += clampf(nearest * 0.75, 0.2, 1.3)
				if went > way.length() - 0.1:
					went = way.length()
					last = true
	# The brink and the foot.
	var many := roundi(crag.long / LOOK)
	for line: Array in [[true, 0.0], [false, 0.0]]:
		var before := Vector2.ZERO
		for i in many + 1:
			var s := crag.long * i / many
			var p := Vector2(s, wall.top(s) if line[0] else bottom)
			if i > 0:
				meet.call(before, p, line[0], 0.3)
			before = p
		for i in many + 1:
			var s := crag.long * i / many
			var p := Vector2(s, wall.top(s) if line[0] else bottom)
			if free.call(p, 0.35):
				var here: Vector2 = ask.call(p)
				add.call(p, here.x, int(here.y))
	# Edges, wherever they run.
	for i in many + 1:
		var s := crag.long * i / many
		var top := wall.top(s)
		var y := bottom + 0.4
		while y < top - 0.5:
			var p := Vector2(s, y)
			if i < many and y < wall.top(s + LOOK) - 0.5:
				meet.call(p, p + Vector2(crag.long / many, 0), false, 0.45)
			if y + LOOK < top - 0.5:
				meet.call(p, p + Vector2(0, LOOK), false, 0.45)
			y += LOOK
	# What he climbs on is uneven in a gentle way.
	if crag.climb:
		var half: float = crag.climb.wide / 2.0 + 1.5
		wall.climbs.append({"s": crag.climb.at, "wide": crag.climb.wide, "seed": 0.0})
		for j in roundi((crag.climb.top + 1.0) / 1.15):
			for i in roundi(half * 2.0 / 1.2):
				var p := Vector2(crag.climb.at - half + (i + 0.5 * (j % 2)) * 1.2, wall.base + j * 1.15) + Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
				var here: Vector2 = ask.call(p)
				if here.y < 0.0 and free.call(p, 0.7):
					add.call(p, here.x, int(here.y))
	# And the faces between them.
	const ROOM := 3.2
	var y := bottom + 0.6
	var row := 0
	while y < 80.0:
		row += 1
		var s := ROOM * (0.5 if row % 2 else 1.0)
		while s < wall.long:
			var front := s < crag.long
			var p := Vector2(s, y) + (Vector2.ZERO if front else Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * ROOM)
			if p.y < wall.top(p.x) - 0.5 and p.x > 0.3 and p.x < wall.long - 0.3 and free.call(p, ROOM * 0.62):
				if front:
					var here: Vector2 = ask.call(p)
					add.call(p, here.x, int(here.y))
				else:
					add.call(p, super._bumps(p), 0)
			s += ROOM if front else 3.4
		y += ROOM * 0.87
	for i in roundi((wall.long - crag.long) / 1.6):
		var s2 := crag.long + 0.8 + i * 1.6
		for p: Vector2 in [Vector2(s2, wall.top(s2)), Vector2(s2, bottom)]:
			if s2 < wall.long - 0.4:
				add.call(p, _bend.get_noise_2d(s2, p.y) * 0.3, 0)
	_lay_crag(wall, points, outs, ids)


## How light a face is that looks towards `n` (along the wall, up, out), stands `out` metres
## out, and `y` over the foot.
static func light(n: Vector3, out: float, y: float) -> float:
	var deep := lerpf(0.55, 1.0, smoothstep(-9.0, 1.0, out)) + 0.14 * smoothstep(1.0, 13.0, out)
	return lerpf(0.86, deep, smoothstep(0.2, 0.8, n.z)) * (1.0 - 0.3 * n.x + 0.25 * n.y) * lerpf(0.86, 1.0, smoothstep(0.0, 9.0, y))


func _lay_crag(wall: RockFace, points: Array[Vector2], outs: Array[float], ids: Array[int]) -> void:
	for i in points.size():
		for turn: float in [-1.0, 1.0]:
			var p := points[i] + Vector2(wall.long * turn, 0)
			if p.x > -5.0 and p.x < wall.long + 5.0:
				points.append(p)
				outs.append(outs[i])
				ids.append(ids[i])
	wall.flat = PackedVector2Array(points)
	wall.outs = PackedFloat32Array(outs)
	var found := Triangles.over(wall.flat) if exact else Geometry2D.triangulate_delaunay(wall.flat)
	var none := Vector4(9, 0, 0, 0)
	var bottom_ := wall.base - 0.8
	for t in range(0, found.size(), 3):
		var three := [found[t], found[t + 1], found[t + 2]]
		var middle := (points[three[0]] + points[three[1]] + points[three[2]]) / 3.0
		if middle.x < -2.5 or middle.x > wall.long + 2.5 or middle.y > wall.top(middle.x) + 0.02 or (exact and middle.y < bottom_):
			continue
		if absf((points[three[1]] - points[three[0]]).cross(points[three[2]] - points[three[0]])) < 0.004:
			continue
		var first := wall.facets.size()
		wall.facets.append_array(PackedInt32Array(three))
		var xs := [points[three[0]].x, points[three[1]].x, points[three[2]].x]
		for metre in range(floori(xs.min()), floori(xs.max()) + 1):
			wall.near.get_or_add(metre, []).append(first)
		if middle.x < 0.0 or middle.x >= wall.long:
			continue
		var p := three.map(func(i: int) -> Vector3: return wall.place(points[i], outs[i]))
		var out2 := wall.spot(middle.x)[1]
		var out := _v(out2, 0)
		var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
		if n.dot(out + UP * 0.2) < 0.0:
			n = -n
		var mine := three.map(func(i: int) -> int: return ids[i])
		var climbing: bool = mine.max() < 0
		var step: bool = mine.min() < 0 and not climbing
		var tone := 1.0
		var lit := n
		var which: int = mine.max()
		if middle.x < crag.long:
			# Each face of the crag is lit as one.
			var great := crag.faces(middle.x, middle.y - wall.base)
			var along := UP.cross(out)
			var way := (out * great.z - along * great.x + UP * (great.y + LEAN)).normalized()
			lit = way
			# What stands out is pale, and clefts are dark.
			var rock := crag.bold(middle.x, middle.y - wall.base)
			tone = light(great, rock.x, middle.y - wall.base)
			if rock.y >= Crag.BITES:
				# Not out in the weather for as long.
				tone *= 1.07
				# Dark under a roof, but not black.
				lit.y = maxf(lit.y, -0.5)
				lit = lit.normalized()
				which = int(rock.y)
			elif not exact:
				tone *= 1.0 - 0.16 * (n.dot(-along) - great.x)
			elif not climbing and not step:
				which = int(rock.y)
			if climbing:
				tone = lerpf(0.92, tone, 0.3)
		var green: bool = n.y > 0.74 and not climbing and (middle.x > crag.long or crag.kind(which) != Crag.FACE)
		b.use(TilePaint.CLIMBABLE if climbing else TilePaint.GRASS if green else TilePaint.DARK_ROCK, Color(0.72, 0.72, 0.76) if step else Color.WHITE)
		if green:
			lit = n
			tone = 1.0
		b.climbable = climbing
		b.put(p, out + UP * 0.2, TileBuilder.Face.PLAIN, [none, none, none], tone * rng.randf_range(0.985, 1.015), Vector3.ONE * b.kind, [], lit)
		b.climbable = false


## A rock that stands by itself, all flat faces, each in one shade. It is `size` wide, tall and
## deep, faces `turn`, leans out over its front by `lean` for each metre up, and its top falls
## towards one side by `fall`.
func outcrop(foot: Vector3, turn: float, size: Vector3, lean: float, fall: float) -> void:
	var half := size / 2.0
	var planes: Array[Plane] = [
		_side(Vector3(0.12, -lean, 1.0), half.z),
		_side(Vector3(-0.75, -lean * 0.6, 0.8), half.z * 0.75 + half.x * 0.5),
		_side(Vector3(-0.1, lean + 0.12, -1.0), half.z + 0.12 * size.y),
		_side(Vector3(1.0, 0.16, 0.15), half.x + 0.1 * size.y),
		_side(Vector3(-1.0, 0.1, -0.1), half.x + 0.06 * size.y),
		_side(Vector3(fall, 1.0, -0.25), size.y),
		_side(Vector3(0.9, 0.8, 0.3), half.x * 0.7 + size.y * 0.72),
		_side(Vector3.DOWN, 3.0)]
	var at := Transform3D(Basis(UP, turn), foot)
	b.use(TilePaint.DARK_ROCK)
	for plane in planes:
		var across := plane.normal.cross(UP if absf(plane.normal.y) < 0.9 else Vector3.RIGHT).normalized() * 60.0
		var over := plane.normal.cross(across)
		var middle := plane.normal * plane.d
		var face := PackedVector3Array([middle + across + over, middle - across + over, middle - across - over, middle + across - over])
		for other in planes:
			if other != plane and face.size() > 2:
				face = Geometry3D.clip_polygon(face, other)
		if face.size() < 3 or plane.normal.y < -0.9:
			continue
		var out := at.basis * plane.normal
		b.use(TilePaint.GRASS if out.y > 0.85 else TilePaint.DARK_ROCK)
		middle = Vector3.ZERO
		for p in face:
			middle += p / face.size()
		# The same light as on the wall: -Z is out, and -X along.
		var tone := 1.0 if out.y > 0.85 else light(Vector3(-out.x, out.y * 0.5, absf(out.z)), 6.0, 9.0)
		for i in face.size():
			var a := face[i]
			var c := face[(i + 1) % face.size()]
			var high := (middle - a).slide((c - a).normalized()).length()
			if a.distance_to(c) > 0.01:
				b.put([at * a, at * c, at * middle], out, TileBuilder.Face.PLAIN, [Vector4.ZERO, Vector4.ZERO, Vector4(high, 0, 0, 0)], tone, Vector3.ONE * b.kind, [], Vector3(out.x, maxf(out.y, 0.0), out.z).normalized())


static func _side(n: Vector3, reach: float) -> Plane:
	return Plane(n / n.length(), reach / n.length())
