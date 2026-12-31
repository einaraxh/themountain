class_name CaveFloor
extends RefCounted
## Lays the floor of a tunnel: a plain strip of even squares that follows the curve, level from side to
## side, and simply runs into the rock. It is never fitted to the walls.
##
## Where the tunnel widens into something else (its throat) the strip ends. From there to the edge of
## what comes after, be it a drop, a ledge, the floor of a room or the mouth, lies a landing: a level
## piece that belongs to that edge, goes into the walls, and shares every point with the strip along
## the seam.

## Metres that floors and walls go into the rock at their sides.
const MARGIN := 0.6
## The widest half of a floor.
const MOST := 30.0
## Metres before an edge where the floor turns to meet it straight on.
const TURN := 4.0
## Metres over which it goes from the height of the curve to that of a landing.
const MEET := 10.0
## Metres that everything together may be wider than the tunnel alone, before it counts as widening.
const WIDENS := 0.7
## Steeper than this and the tunnel gets a yellow sign.
const STEEP := 20.0

## A line across the tunnel that a floor begins or ends at. Everything that meets there has its points
## at whole steps from the middle, so they always fit.
class Edge:
	var middle: Vector3
	var side: Vector3
	var half := INF
	## At a CaveDrop, where the curve plunges past it.
	var plunging := false
	## Only at a CaveLedge: that one is its own landing.
	var ledge: CaveLedge
	## The points of the floor along it, once it has been laid.
	var row := PackedVector3Array()

	func _init(where: Vector3, along: Vector3, half_width := INF) -> void:
		middle = where
		side = along
		half = half_width


## A level or upright grid of even squares. Only what can be seen of it is kept, and a little more.
class Grid:
	## From one point to the next, along a row.
	var step: Vector3
	var margin: float
	var rows: Array[PackedVector3Array] = []
	## The first and last point of each row that count, as steps from its middle.
	var ends: Array[Vector2i] = []
	const MANY := 40
	const BESIDE := 2.5

	func _init(one_step: Vector3, into_rock: float) -> void:
		step = one_step
		margin = into_rock

	## `middle` is the row's middle, and `from` how many steps from there it is open.
	## With `own` it goes no farther than a little outside that, so not out through a window.
	func add(middle: Vector3, shape: CaveShape, from := 0, own: CaveShape = null) -> void:
		var found := Vector2i(from, from)
		while found.x > -MANY and shape.distance(middle + step * found.x) < margin and (own == null or own.distance(middle + step * found.x) < BESIDE):
			found.x -= 1
		while found.y < MANY and shape.distance(middle + step * found.y) < margin and (own == null or own.distance(middle + step * found.y) < BESIDE):
			found.y += 1
		ends.append(found)
		var row := PackedVector3Array()
		for k in range(-MANY, MANY + 1):
			row.append(middle + step * k)
		rows.append(row)

	## What is seen of one row, or of the space to the next.
	func reach(i: int) -> Vector2i:
		var its := ends[i]
		for other: int in [i - 1, i + 1]:
			if other >= 0 and other < ends.size():
				its = Vector2i(mini(its.x, ends[other].x), maxi(its.y, ends[other].y))
		return its

	func seen(i: int) -> PackedVector3Array:
		return rows[i].slice(reach(i).x + MANY, reach(i).y + MANY + 1)

	func build(part: CavePart, out: Vector3) -> void:
		for i in range(1, rows.size()):
			for k in range(mini(ends[i - 1].x, ends[i].x), maxi(ends[i - 1].y, ends[i].y)):
				var a := k + MANY
				part.quad(rows[i - 1][a], rows[i - 1][a + 1], rows[i][a + 1], rows[i][a], out)


## The rows of each stretch, as far as they can be seen.
var stretches: Array = []
## The middle of every row, all along each stretch.
var paths: Array[PackedVector3Array] = []
## Level pieces between a stretch and the edge it leads to, for drops, rooms and the mouth.
var landings: Array[CavePart] = []
var trouble := PackedStringArray()
## The edges where this tunnel and the floors of rooms meet, for each CaveRoom.
var doors := {}

var _tunnel: CaveTunnel
var _shape: CaveShape
var _spacing: float
## The tunnel without anything it runs into.
var _own := CaveShape.new()
var _margin: float


func _init(tunnel: CaveTunnel, shape: CaveShape, spacing: float) -> void:
	_tunnel = tunnel
	_shape = shape
	_spacing = spacing
	_own.hollows = [tunnel.hollow()]
	if tunnel.niches > 0.0:
		_own.hollows.append(tunnel.niche_hollow())
	_own.blend = shape.blend
	_margin = margin_in(shape)


## How far everything goes into the rock: more where it is rough.
static func margin_in(shape: CaveShape) -> float:
	return MARGIN + shape.roughness() * 0.7


## `start` is the edge at the mouth, or null. `rooms` are those with a floor.
func build(start: Edge, rooms: Array) -> CavePart:
	var part := CavePart.new(_shape)
	part.color = CavePart.FLOOR
	# Where floors end (0) and begin (1), in the order they come.
	var stops := []
	var open := true
	for room: CaveRoom in rooms:
		open = _pass(room, stops) and open
	for drop in _tunnel.drops():
		if drop.room_floor < INF:
			continue
		var s := _offset_of(drop.top_edge(), drop.out())
		var goes_down := _way(s).dot(drop.out()) > 0.0
		var foot := drop.foot_edge() if drop.floor_below else null
		stops.append([s, drop.top_edge() if goes_down else foot, foot if goes_down else drop.top_edge()])
	for ledge in _tunnel.ledges():
		var edge := ledge.back_edge()
		edge.ledge = ledge
		var out := ledge.on_map().basis.z
		var s := _offset_of(edge, out)
		stops.append([s, edge, null] if _way(s).dot(out) > 0.0 else [s, null, edge])
	stops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var from := _offset_of(start, start.side.cross(Vector3.UP)) if start else 0.0
	var begins := start
	for stop: Array in stops:
		if open and stop[1]:
			_stretch(part, from, begins, stop[0], stop[1])
		from = stop[0]
		begins = stop[2]
		open = stop[2] != null
	if open:
		_stretch(part, from, begins, _tunnel.curve.get_baked_length(), null)
	return part


## Stops at both sides of a room, or at the drops that stand in it. False if the tunnel begins inside.
func _pass(room: CaveRoom, stops: Array) -> bool:
	var length := _tunnel.curve.get_baked_length()
	var many := ceili(length / 0.1)
	var first := -1
	var last := -1
	for i in many + 1:
		if room.covers(_tunnel.at(length * i / many)):
			first = i if first < 0 else first
			last = i
	if first < 0:
		return true
	var edges: Array[Edge] = []
	# Going in, and going out.
	var ends := [first > 0, last < many]
	for drop in _tunnel.drops():
		if drop.room_floor == INF or not room.covers(Vector3(drop.top_edge().middle.x, room.position.y, drop.top_edge().middle.z)):
			continue
		var s := _offset_of(drop.top_edge(), drop.out())
		var goes_down := _way(s).dot(drop.out()) > 0.0
		stops.append([s, drop.top_edge(), null] if goes_down else [s, null, drop.top_edge()])
		ends[0 if goes_down else 1] = false
		edges.append(drop.foot_edge())
	# A tunnel that comes out on a ledge high up in the room leaves its floor alone.
	for ledge in _tunnel.ledges():
		var at := ledge.on_map()
		if room.covers(Vector3(at.origin.x, room.position.y, at.origin.z)):
			var s := _offset_of(ledge.back_edge(), at.basis.z)
			ends[0 if _way(s).dot(at.basis.z) > 0.0 else 1] = false
	for k in 2:
		if not ends[k]:
			continue
		var s: float = length * (first if k == 0 else last) / many
		var p := _tunnel.at(s)
		var edge := Edge.new(Vector3(p.x, room.low(), p.z), _way(s).cross(Vector3.UP))
		stops.append([s, edge, null] if k == 0 else [s, null, edge])
		edges.append(edge)
	doors[room] = edges
	return first > 0


## The floor of a room: all there is at its level, out to the edges where tunnels and drops take over.
static func room_floor(room: CaveRoom, edges: Array, shape: CaveShape, spacing: float) -> CavePart:
	var part := CavePart.new(shape)
	part.color = CavePart.FLOOR
	var centre := Vector3(room.position.x, room.low(), room.position.z)
	var widest := maxf(room.half().x, room.half().y)
	var close := shape.near(centre, widest * 2.0)
	var margin := margin_in(shape)
	for edge: Edge in edges:
		if edge.row.is_empty():
			var grid := Grid.new(edge.side * spacing, margin)
			grid.add(edge.middle, close)
			edge.row = grid.seen(0)
	# All that lies open round its middle, and then what others have taken over is cut away.
	var outline := PackedVector2Array()
	var many := maxi(ceili(TAU * widest / spacing), 12)
	for i in many:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / many)
		var p := centre + way * close.into_rock(centre, way, margin, widest * 2.5)
		outline.append(Vector2(p.x, p.z))
	for edge: Edge in edges:
		outline = _without(outline, edge.row, Vector2(centre.x, centre.z), spacing, false)
	for brink in room.brinks():
		outline = _without(outline, brink.row, Vector2(centre.x, centre.z), spacing, true)
	fill(part, outline, centre.y, spacing, Vector3.UP, rise(room, edges, close))
	return part


## How much a room's floor lies above its level at a place: low swells where it is rough, and a little
## higher along the walls. Nothing near an edge, which other things meet.
static func rise(room: CaveRoom, edges: Array, shape: CaveShape) -> Callable:
	if room.roughness <= 0.0:
		return Callable()
	var swell := FastNoiseLite.new()
	swell.seed = room.chance + 2
	swell.frequency = 1.0 / 7.0
	var rows: Array[PackedVector3Array] = []
	for edge: Edge in edges:
		rows.append(edge.row)
	for brink in room.brinks():
		rows.append(brink.row)
	return func(x: float, z: float) -> float:
		var p := Vector3(x, room.low(), z)
		var far := INF
		for row in rows:
			for q in row:
				far = minf(far, q.distance_to(p))
		var close := 1.0 - smoothstep(0.0, 3.0, -shape.around(p).distance(p + Vector3.UP * 0.5))
		return smoothstep(0.5, 5.0, far) * minf(room.roughness, 1.0) * (swell.get_noise_2d(x, z) * 0.32 + close * 0.25)


## Even triangles inside an outline, all at one level.
static func fill(part: CavePart, outline: PackedVector2Array, level: float, spacing: float, out: Vector3, higher := Callable()) -> void:
	var points := outline.duplicate()
	var box := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		box = box.expand(p)
	var centre := box.get_center()
	var chance := RandomNumberGenerator.new()
	chance.seed = 1
	var steps := Vector2i((box.size / 2.0 / spacing).ceil())
	for x in range(-steps.x, steps.x + 1):
		for z in range(-steps.y, steps.y + 1):
			# A hair uneven: Godot leaves triangles out of a perfect grid.
			var p := centre + Vector2(x, z) * spacing + Vector2(chance.randf(), chance.randf()) * spacing * 0.06
			if Geometry2D.is_point_in_polygon(p, outline) and CaveFace.far(p, outline) > spacing * 0.5:
				points.append(p)
	var order := Geometry2D.triangulate_delaunay(points)
	var levels := PackedFloat32Array()
	for p in points:
		levels.append(level + (higher.call(p.x, p.y) if higher.is_valid() else 0.0))
	for i in range(0, order.size(), 3):
		var a := points[order[i]]
		var b := points[order[i + 1]]
		var c := points[order[i + 2]]
		if Geometry2D.is_point_in_polygon((a + b + c) / 3.0, outline):
			part.tri(Vector3(a.x, levels[order[i]], a.y), Vector3(b.x, levels[order[i + 1]], b.y), Vector3(c.x, levels[order[i + 2]], c.y), out)


## The part of an outline on this side of a row of points, with all of those points on its edge. With
## `wide` the row goes on past both its ends.
static func _without(outline: PackedVector2Array, row: PackedVector3Array, centre: Vector2, spacing: float, wide: bool) -> PackedVector2Array:
	const FAR := 200.0
	var line := PackedVector2Array()
	for p in row:
		line.append(Vector2(p.x, p.z))
	var first := line[0]
	var last := line[-1]
	# Everything behind the row, straight out from both its ends.
	var across := (last - first).normalized()
	var out := across.orthogonal()
	if out.dot((first + last) / 2.0 - centre) < 0.0:
		out = -out
	var behind := line.duplicate()
	if wide:
		# Past its ends too, as they point: a pit goes on behind the walls beside it.
		behind.append_array([last + (last - line[-2]).normalized() * FAR, centre + (out + across) * FAR * 3.0,
				centre + (out - across) * FAR * 3.0, first + (first - line[1]).normalized() * FAR])
	else:
		behind.append_array([last + across * 0.01, last + out * FAR, first + out * FAR])
	var found := PackedVector2Array()
	for piece in Geometry2D.clip_polygons(outline, behind):
		if not Geometry2D.is_polygon_clockwise(piece) and Geometry2D.is_point_in_polygon(centre, piece):
			found = piece
	if found.is_empty():
		return outline
	# The rock's side is divided anew where it was cut. The points of the row stay as they are.
	var made := PackedVector2Array()
	for i in found.size():
		var a := found[i]
		var b := found[(i + 1) % found.size()]
		if made.is_empty() or made[-1].distance_to(a) > spacing * 0.12 or _is_of(a, line):
			if not made.is_empty() and made[-1].distance_to(a) < spacing * 0.12 and not _is_of(made[-1], line):
				made.remove_at(made.size() - 1)
			made.append(a)
		var pieces := roundi(a.distance_to(b) / spacing)
		for k in range(1, pieces):
			made.append(a.lerp(b, float(k) / pieces))
	return made


static func _is_of(p: Vector2, line: PackedVector2Array) -> bool:
	for q in line:
		if p.distance_squared_to(q) < 0.0004:
			return true
	return false


## Where along the tunnel its middle passes over an edge.
func _offset_of(edge: Edge, out: Vector3) -> float:
	var length := _tunnel.curve.get_baked_length()
	var best := 0.0
	var least := INF
	var many := ceili(length / 0.1)
	for i in many + 1:
		var off := _tunnel.at(length * i / many) - edge.middle
		var far := absf(off.dot(out)) + absf(off.dot(edge.side)) * 0.1 + absf(off.y) * 0.05
		if far < least:
			least = far
			best = length * i / many
	return best


## Level, along the tunnel.
func _way(s: float) -> Vector3:
	var length := _tunnel.curve.get_baked_length()
	for reach: float in [0.5, 2.0, 5.0]:
		var way := _tunnel.at(minf(s + reach, length)) - _tunnel.at(maxf(s - reach, 0.0))
		way.y = 0.0
		if way.length() > 0.3:
			return way.normalized()
	return Vector3.FORWARD


func _natural(s: float) -> float:
	return _tunnel.floor_at(s)


## From an edge back to the throat of the tunnel, `way` along it (1 or -1): lays the landing there and
## gives the seam, and where along the tunnel that is.
func _land(edge: Edge, s: float, way: int, most: float) -> Array:
	var back := edge.side.cross(Vector3.UP)
	if back.dot(_way(s)) * way < 0.0:
		back = -back
	var deep := 0.0
	var gone := 0.0
	while gone < most:
		var p := _tunnel.at(s + gone * way)
		p.y = maxf(_natural(s + gone * way), edge.middle.y) + 0.2
		var along := _way(s + gone * way)
		deep = (p - edge.middle).dot(back)
		if along.dot(back) * way < 0.7 or _widening(p, along.cross(Vector3.UP)) < WIDENS:
			break
		gone += 0.5
	if edge.ledge:
		deep = ceilf((maxf(deep, 0.0) + edge.ledge.depth) / _spacing - 0.2) * _spacing - edge.ledge.depth
		edge.ledge.back = edge.ledge.depth + deep
	else:
		deep = maxf(ceilf(deep / _spacing - 0.2) * _spacing, 0.0)
	# Where the tunnel is as far back as that.
	gone = 0.0
	while gone < most and (_tunnel.at(s + gone * way) - edge.middle).dot(back) < deep:
		gone += 0.1
	if is_zero_approx(deep):
		return [edge, s]
	var beside := func(at_: float) -> int: return roundi((_tunnel.at(at_) - edge.middle).dot(edge.side) / _spacing)
	var seam := Edge.new(edge.middle + back * deep + edge.side * _spacing * beside.call(s + gone * way), edge.side)
	if edge.ledge:
		return [seam, s + gone * way]
	var grid := Grid.new(edge.side * _spacing, _margin)
	var many := roundi(deep / _spacing)
	var q := 0.0
	for i in many + 1:
		while q < gone and (_tunnel.at(s + q * way) - edge.middle).dot(back) < _spacing * i:
			q += 0.1
		var middle := edge.middle + back * _spacing * i
		grid.add(middle, _shape.near(middle, MOST), beside.call(s + q * way) if i > 0 or not edge.plunging else 0)
	var part := CavePart.new(_shape)
	part.color = CavePart.FLOOR
	grid.build(part, Vector3.UP)
	landings.append(part)
	edge.row = grid.seen(0)
	return [seam, s + gone * way]


## Metres that it is wider here than the tunnel would be by itself, on the side where that is most.
func _widening(p: Vector3, side: Vector3) -> float:
	var all := _shape.near(p, MOST)
	var own := _own.near(p, MOST)
	var most := 0.0
	for way: Vector3 in [side, -side]:
		most = maxf(most, all.into_rock(p, way, 0.0, MOST) - own.into_rock(p, way, 0.0, MOST))
	return most


func _stretch(part: CavePart, from: float, begins: Edge, to: float, ends: Edge) -> void:
	var most := maxf((to - from) / 2.0 - _spacing * 2.0, 0.0)
	if begins:
		var found := _land(begins, from, 1, most)
		begins = found[0]
		from = found[1]
	if ends:
		var found := _land(ends, to, -1, most)
		ends = found[0]
		to = found[1]
	# Evenly divided as seen from above. A plunge takes no room there.
	var spots := PackedFloat32Array([from])
	var gone := PackedFloat32Array([0.0])
	var many := maxi(ceili((to - from) / 0.1), 1)
	for i in range(1, many + 1):
		var a := _tunnel.at(spots[-1])
		var b := _tunnel.at(lerpf(from, to, float(i) / many))
		gone.append(gone[-1] + Vector2(b.x - a.x, b.z - a.z).length())
		spots.append(lerpf(from, to, float(i) / many))
	var length := gone[-1]
	if length < 0.5:
		trouble.append("Two edges are too close together for a floor between them.")
		return
	var rows := maxi(roundi(length / _spacing), 1)
	var middles := PackedVector3Array()
	var k := 0
	for i in rows + 1:
		while k < gone.size() - 1 and gone[k] < length * i / rows - 0.0001:
			k += 1
		var p := _tunnel.at(spots[k])
		p.y = _natural(spots[k])
		middles.append(p)
	_level_out(middles, begins, ends)
	# Over a few metres to the exact middle of each edge.
	for edge: Edge in [begins, ends]:
		if edge == null:
			continue
		var off := edge.middle - middles[0 if edge == begins else rows]
		off.y = 0.0
		for i in rows + 1:
			middles[i] += off * (1.0 - smoothstep(0.0, TURN, length * (i if edge == begins else rows - i) / rows))

	# At a closed end the floor goes on until it meets the rock.
	var inside := Vector2i(0, rows)
	if _tunnel.roughness > 0.0:
		if begins == null and from <= 0.0:
			for p in _to_the_end(middles[0], -_way(0.0)):
				middles.insert(0, p)
			inside += Vector2i.ONE * (middles.size() - 1 - rows)
		if ends == null and to >= _tunnel.curve.get_baked_length():
			middles.append_array(_to_the_end(middles[-1], _way(to)))
		length *= float(middles.size() - 1) / rows
		rows = middles.size() - 1

	var grid := Grid.new(Vector3.ZERO, _margin)
	var before := Vector3.ZERO
	for i in rows + 1:
		var way := middles[mini(i + 1, rows)] - middles[maxi(i - 1, 0)]
		way.y = 0.0
		way = way.normalized()
		var side := way.cross(Vector3.UP)
		for edge: Edge in [begins, ends]:
			if edge == null:
				continue
			var its := edge.side if edge.side.dot(side) > 0.0 else -edge.side
			var far := length * (i if edge == begins else rows - i) / rows
			side = its.lerp(side, smoothstep(0.0, TURN, far)).normalized()
		var close := _shape.near(middles[i], MOST)
		grid.step = side * _spacing
		grid.add(middles[i], close, 0, _own.near(middles[i], MOST))
		if _tunnel.roughness > 0.0:
			_unsettle(grid, i, close, minf(INF if begins == null else length * i / rows, INF if ends == null else length * (rows - i) / rows))
		if i > 0:
			# In the inside of a sharp bend the rows would cross. There the points wait, height and all,
			# until the row has come past them.
			for n in grid.rows[i].size():
				var off := grid.rows[i][n] - grid.rows[i - 1][n]
				if off.dot(way) < 0.05 or off.dot(before) < 0.05:
					grid.rows[i][n] = grid.rows[i - 1][n]
			var rise_ := absf(middles[i].y - middles[i - 1].y)
			var run := Vector2(middles[i].x - middles[i - 1].x, middles[i].z - middles[i - 1].z).length()
			steepest = maxf(steepest, rad_to_deg(atan2(rise_, run)))
		before = Vector3.UP.cross(side)
		if i >= inside.x and i <= inside.y and close.distance(middles[i] + Vector3.UP * 0.3) > 0.0:
			outside += 1
	if steepest > STEEP and trouble.is_empty():
		trouble.append("The floor is as steep as %d degrees. Above %d is hard to walk." % [roundi(steepest), roundi(STEEP)])
	if outside:
		trouble.append("The floor leaves the tunnel in %d places. Move the edges nearer to the height of the curve." % outside)
	grid.build(part, Vector3.UP)
	var lines: Array[PackedVector3Array] = []
	for i in rows + 1:
		lines.append(grid.seen(i))
	if begins and begins.row.is_empty():
		begins.row = lines[0]
	if ends and ends.row.is_empty():
		ends.row = lines[rows]
	stretches.append(lines)
	paths.append(middles)


## Low swells, and a little higher along the walls, where dust and stones gather. `far` is how far it
## is to the nearest edge, which stays as it is.
func _unsettle(grid: Grid, i: int, close: CaveShape, far: float) -> void:
	var swell := FastNoiseLite.new()
	swell.seed = _tunnel.chance + 2
	swell.frequency = 1.0 / 5.0
	var much := smoothstep(0.0, 4.0, far) * minf(_tunnel.roughness, 1.0)
	for n in range(grid.ends[i].x - 1 + Grid.MANY, grid.ends[i].y + 2 + Grid.MANY):
		if n < 0 or n > Grid.MANY * 2:
			continue
		var p := grid.rows[i][n]
		var beside := 1.0 - smoothstep(0.0, 2.2, -close.distance(p))
		grid.rows[i][n].y += much * (swell.get_noise_2d(p.x, p.z) * 0.28 + beside * 0.22)


var steepest := 0.0
var outside := 0


func _to_the_end(from: Vector3, way: Vector3) -> PackedVector3Array:
	var found := PackedVector3Array()
	var far := _shape.near(from, MOST).into_rock(from, way, _margin, 12.0)
	# Open beyond: it comes out in something else.
	if far < 12.0:
		for i in range(1, ceili(far / _spacing) + 1):
			found.append(from + way * minf(_spacing * i, far))
	return found


## The heights of the floor: as the curve goes, but exact at both edges. Beside a drop the curve is
## already plunging, and there the floor stays level until the curve has come to its height.
func _level_out(middles: PackedVector3Array, begins: Edge, ends: Edge) -> void:
	var last := middles.size() - 1
	var heights := PackedFloat32Array()
	for p in middles:
		heights.append(p.y)
	for edge: Edge in [begins, ends]:
		if edge == null:
			continue
		var order := range(last + 1) if edge == begins else range(last, -1, -1)
		var off := edge.middle.y - heights[order[0]]
		for i: int in order:
			if edge.plunging:
				if (edge.middle.y - heights[i]) * off <= 0.0:
					break
				heights[i] = edge.middle.y
			else:
				var far := Vector2(middles[i].x - middles[order[0]].x, middles[i].z - middles[order[0]].z).length()
				heights[i] += off * (1.0 - smoothstep(0.0, MEET, far))
		heights[order[0]] = edge.middle.y
	for again in 8:
		var before := heights.duplicate()
		for i in range(1, last):
			heights[i] = (before[i - 1] + before[i] * 2.0 + before[i + 1]) / 4.0
	for i in last + 1:
		middles[i].y = heights[i]
