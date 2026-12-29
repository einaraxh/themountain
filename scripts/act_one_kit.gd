class_name ActOneKit
extends TileKit
## The tiles of the showroom for something as large as act 1. Tops can have holes, and are
## cut more coarsely where nobody comes close. Plants are only noted down, and drawn as many
## copies of a few, see ActOneGreen.

## Metres between points inside a top.
var spread := 1.0
## Whether stones and grass lie at the foot of the walls being built.
var strews := true
## How far the great shapes of a tall wall stand in and out, in metres.
var bold := 0.0
## {what: [Transform3D, ...]}
var plants := {}


## Tall walls stand in splits: broad upright shapes, each with a face of its own.
func _bumps(p: Vector2) -> float:
	var fine := super(p)
	if bold <= 0.0:
		return fine
	var splits := absf(fposmod(p.x / 7.0 + _bend.get_noise_2d(p.x * 0.35, p.y * 0.12) * 1.6, 2.0) - 1.0)
	return fine + (splits - 0.65) * bold + _bend.get_noise_2d(p.x * 0.5, p.y * 0.35 + 90.0) * bold * 0.6


func commit(parent: Node3D) -> void:
	for part: TileBuilder in [b, loose, crowns]:
		if not part._verts.is_empty():
			part.commit(parent)


func shade(space: PhysicsDirectSpaceState3D) -> void:
	for part: TileBuilder in [b, loose]:
		if not part._verts.is_empty():
			part.shade(space)


func plant(what: String, at: Vector3, size: float) -> void:
	if not plants.has(what):
		plants[what] = []
	plants[what].append(Transform3D(Basis(UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at))


## The same as strew(), but only noted down.
func sow(area: Rect2, count: int, on: Array, kind_at: Callable, height_at: Callable, what: Array[String]) -> void:
	for i in count:
		var p := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		if not kind_at.call(p) in on or bare_at(p, 0.6):
			continue
		var name_: String = what[rng.randi() % what.size()]
		var sizes: Vector2 = {"tuft": Vector2(1.0, 1.6), "fern": Vector2(0.75, 1.05), "bush": Vector2(0.7, 1.1), "flowers": Vector2(0.9, 1.1)}.get(name_, Vector2.ONE)
		plant(name_, Vector3(p.x, height_at.call(p) - 0.05, p.y), rng.randf_range(sizes.x, sizes.y))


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
	# What lies near the rim, by squares of two metres.
	var close := {}
	for p in rim:
		var square := Vector2i((p / 2.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				close.get_or_add(square + Vector2i(x, y), []).append(p)
	var add := func(p: Vector2, keep: float) -> void:
		for q: Vector2 in spots if keep < 0.3 else close.get(Vector2i((p / 2.0).floor()), []):
			if q.distance_squared_to(p) < keep * keep:
				return
		if Geometry2D.is_point_in_polygon(p, rim):
			spots.append(p)
			heights.append(top_at.call(p))
	for spot in _bare:
		if area.grow(1.0).has_point(spot.at):
			for deep: float in [0.75, BARE, BARE + 0.3]:
				for k in range(-8, 9):
					add.call(spot.at - spot.out * deep + (spot.out as Vector2).orthogonal() * k * spot.wide / 14.0, 0.2)
	for j in range(floori(area.position.y / spread), ceili(area.end.y / spread) + 1):
		for i in range(floori(area.position.x / spread), ceili(area.end.x / spread) + 1):
			var p := Vector2(i, j) * spread
			add.call(p + Vector2(_bend.get_noise_2d(p.x * 9.0, p.y * 9.0), _bend.get_noise_2d(p.y * 9.0 + 50.0, p.x * 9.0)) * 0.5 * spread, 0.45 * spread)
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
		if k.min() < 0:
			continue
		b.put(p, UP, TileBuilder.Face.GROUND, [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)], rng.randf_range(0.97, 1.03), Vector3(k[0], k[1], k[2]), uv)


func _foot(wall: RockFace, open: Callable) -> void:
	if not strews:
		return
	for i in range(0, wall.line.size(), 2):
		var spot := wall.line[i]
		var s: float = spot.s
		if (open.is_valid() and open.call(spot.at)) or wall.top(s) - wall.base < 1.0 \
				or wall.climbs.any(func(climb: Dictionary) -> bool: return absf(climb.s - s) < climb.wide / 2.0 + 0.9):
			continue
		var lot := rng.randf()
		if lot > 0.36:
			continue
		var foot := Vector2(s, wall.base)
		var out := wall.place(foot, wall.out_at(foot) + rng.randf_range(0.2, 0.55))
		var at := Vector3(out.x, foot_at.call(Vector2(out.x, out.z), wall.base) - 0.05, out.z)
		if lot < 0.07:
			var size := rng.randf_range(0.25, 0.55)
			b.use(TilePaint.DARK_ROCK)
			b.stone(at + UP * size * 0.25, Vector3(size, size * 0.7, size * 0.85), 7)
		else:
			plant("tuft" if lot < 0.27 else "fern", at, rng.randf_range(0.8, 1.2))


## The ground in front of a wall whose foot is `base`. The land knows better.
var foot_at := func(_p: Vector2, base: float) -> float: return base
