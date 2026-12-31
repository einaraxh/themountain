extends RefCounted
## Loose rocks along the walls of a CaveTunnel or a CaveRoom: a few large ones, each with smaller ones round it.
## The middle of the floor is left free to walk. Each rock is a block with its corners cut off.

## Metres in the middle, to each side, where none lies.
const FREE := 1.15
## Metres between two places where there can be a group, with Rubble at 1.
const EVERY := 6.5
## Lower than this he walks over them, so they need no body.
const LOW := 0.24

## Those he bumps into, and the small ones.
var solid: CavePart
var loose: CavePart

var _shape: CaveShape
var _dice := RandomNumberGenerator.new()


func _init(shape: CaveShape, chance: int) -> void:
	_shape = shape
	solid = CavePart.new(shape)
	loose = CavePart.new(shape)
	_dice.seed = hash(chance * 15485863)


func along_tunnel(laid: CaveFloor, much: float) -> void:
	for n in laid.stretches.size():
		var lines: Array = laid.stretches[n]
		var middles := laid.paths[n]
		var gone := 0.0
		var next := _dice.randf_range(2.0, EVERY)
		for i in range(1, lines.size() - 1):
			gone += middles[i].distance_to(middles[i - 1])
			if gone < next:
				continue
			next = gone + EVERY / much * _dice.randf_range(0.35, 1.65)
			var out := middles[i + 1] - middles[i - 1]
			out.y = 0.0
			out = out.normalized().cross(Vector3.UP) * (1.0 if _dice.randf() < 0.5 else -1.0)
			var far := _far(middles[i], out)
			_group(middles[i] + out * far, out, far - FREE, 1.25, _level.bind(lines, i))


## Along the walls of a room's floor, but not where tunnels, drops and pits meet it, or under its rocks.
func round_room(room: CaveRoom, edges: Array, others: Array) -> void:
	var centre := Vector3(room.position.x, room.low(), room.position.z)
	var level := CaveFloor.rise(room, edges, _shape.near(centre, maxf(room.half().x, room.half().y) * 2.0))
	var taken := PackedVector3Array()
	for edge: CaveFloor.Edge in edges:
		taken.append_array(edge.row)
	for brink in room.brinks():
		taken.append_array(brink.row)
	var turned := _dice.randf() * 0.3
	while turned < TAU:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turned)
		var far := _far(centre, out)
		var foot := centre + out * far
		var q := (out * room._turn()) / Vector3(room.half().x, 1.0, room.half().y)
		turned += EVERY * 1.3 / room.rubble * _dice.randf_range(0.35, 1.65) / maxf(far, 3.0)
		# Straight into a tunnel.
		if far * q.length() > 1.3:
			continue
		if Array(taken).any(func(p: Vector3) -> bool: return p.distance_to(foot) < 4.5):
			continue
		if others.any(func(rock: CaveRock) -> bool: return Vector2(rock.position.x - foot.x, rock.position.z - foot.z).length() < 6.0):
			continue
		_group(foot, out, minf(far * 0.4, 4.0), 1.9, func(at: Vector3) -> float: return room.low() + (level.call(at.x, at.z) if level.is_valid() else 0.0))


## Where the wall meets the floor, going out from an open place on it.
func _far(from: Vector3, out: Vector3) -> float:
	return _shape.near(from, CaveFloor.MOST).into_rock(from + Vector3.UP * 0.35, out, 0.0, CaveFloor.MOST)


## `room` is how far in from the wall it may lie, and `level` gives the floor's height at a place.
func _group(foot: Vector3, out: Vector3, room: float, largest: float, level: Callable) -> void:
	if room < 0.4:
		return
	var along := out.cross(Vector3.UP)
	# The large one leans on the wall.
	var size := minf(lerpf(0.35, largest, pow(_dice.randf(), 1.6)), room * 0.62)
	_rock(foot - out * size * 0.45, size, level)
	for k in _dice.randi_range(2, 6):
		var small := size * _dice.randf_range(0.14, 0.5)
		var off := along * _dice.randf_range(-1.0, 1.0) * (size + 1.1) - out * minf(_dice.randf_range(0.2, 1.0) * (size + 0.7), room - small)
		_rock(foot + off, small, level)


## `size` is half its width. It lies on the floor, sunk in a bit.
func _rock(at: Vector3, size: float, height: Callable) -> void:
	var level: float = height.call(at)
	if level == -INF or _shape.around(at).distance(Vector3(at.x, level + 0.3, at.z)) > size * 0.8:
		return
	var turn := Basis.from_euler(Vector3(_dice.randf_range(-0.35, 0.35), _dice.randf() * TAU, _dice.randf_range(-0.35, 0.35)))
	var half := Vector3(1.0, _dice.randf_range(0.55, 0.85), _dice.randf_range(0.65, 0.95)) * size
	var planes: Array[Plane] = []
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		planes.append(_cut(way, half, _dice.randf_range(0.85, 1.0)))
	for k in 7:
		var way := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-0.3, 1), _dice.randf_range(-1, 1))
		if way.length() > 0.3:
			planes.append(_cut(way.normalized(), half, _dice.randf_range(0.62, 0.85)))
	var spot := Transform3D(turn, Vector3(at.x, level + half.y * 0.55, at.z))
	var part := solid if half.y * 1.5 > LOW else loose
	part.color = CavePart.ROCK * _dice.randf_range(0.92, 1.12)
	var points := Geometry3D.compute_convex_mesh_points(planes)
	for plane in planes:
		var side: Array[Vector3] = []
		for p in points:
			if absf(plane.distance_to(p)) < 0.002 and not side.any(func(other: Vector3) -> bool: return other.distance_to(p) < 0.002):
				side.append(p)
		if side.size() < 3:
			continue
		var centre := Vector3.ZERO
		for p in side:
			centre += p / side.size()
		var u := (side[0] - centre).normalized()
		var v := plane.normal.cross(u)
		side.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - centre).dot(v), (a - centre).dot(u)) < atan2((b - centre).dot(v), (b - centre).dot(u)))
		for k in range(2, side.size()):
			part.tri(spot * side[0], spot * side[k - 1], spot * side[k], turn * plane.normal)


## A flat side of a block of this half size: `share` is how much of the way out it is.
static func _cut(way: Vector3, half: Vector3, share: float) -> Plane:
	var out := (way / half).normalized()
	return Plane(out, (half * way).dot(out) * share)


## The floor's height there, from the rows close by.
func _level(at: Vector3, lines: Array, i: int) -> float:
	var best := INF
	var level := -INF
	for k in range(maxi(i - 5, 0), mini(i + 6, lines.size())):
		for p: Vector3 in lines[k]:
			var far := Vector2(p.x - at.x, p.z - at.z).length_squared()
			if far < best:
				best = far
				level = p.y
	return level if best < 1.5 else -INF
