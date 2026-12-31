class_name MapBase
extends RefCounted
## Where a wall meets the ground: one line along one platform, without a break. Worked out from
## the outlines, exact to the corner, and never drawn by hand. A wall beside a ramp has one too,
## which goes up or down with the ground.

const SQUARE := 4.0

var platform: MapPlatform
## On the ground, on the map.
var points: PackedVector3Array
## How high up the edge of the wall is, above the map's zero, at each point.
var tops: PackedFloat32Array
## Straight out from the wall, X and Z, for each stretch between two points.
var outs: PackedVector2Array


## Every base of a map.
static func find(map: PlatformMap) -> Array[MapBase]:
	var solid: Array[MapPlatform] = map.platforms().filter(func(one: MapPlatform) -> bool: return one.solid)
	var ground := MapGround.new(map)
	var edges := []
	# Which stretches there are in each square, to find those beside one quickly.
	var by_square := {}
	for one in solid:
		var pieces := PackedVector3Array()
		for line in one.edges():
			for i in line.size() - 1:
				pieces.append_array([line[i], line[i + 1]])
		edges.append(pieces)
		for i in range(0, pieces.size(), 2):
			for square in _squares(_flat(pieces[i]), _flat(pieces[i + 1])):
				by_square.get_or_add(square, PackedVector2Array()).append_array([_flat(pieces[i]), _flat(pieces[i + 1])])
	var found: Array[MapBase] = []
	for n in solid.size():
		var one := solid[n]
		var pieces: PackedVector3Array = edges[n]
		var last: MapBase
		for i in range(0, pieces.size(), 2):
			var a := pieces[i]
			var b := pieces[i + 1]
			var along := _flat(b) - _flat(a)
			var long := along.length()
			if long < 0.01:
				continue
			var way := along / long
			# Cut wherever another outline crosses it, so that the ground changes only at the cuts.
			var cuts := PackedFloat32Array([0.0, long])
			var here := _flat(a)
			var there := _flat(b)
			for square in _squares(here, there):
				var others: PackedVector2Array = by_square[square]
				for k in range(0, others.size(), 2):
					var c := others[k]
					var d := others[k + 1]
					if c == here and d == there:
						continue
					var hit: Variant = Geometry2D.segment_intersects_segment(here, there, c, d)
					if hit != null:
						cuts.append(way.dot(hit - here))
					for end: Vector2 in [c, d]:
						var s := way.dot(end - here)
						if s > 0.0 and s < long and absf(way.cross(end - here)) < 0.02:
							cuts.append(s)
			cuts.sort()
			for k in cuts.size() - 1:
				var from := cuts[k]
				var to := cuts[k + 1]
				if to - from < 0.02:
					continue
				var out := way.orthogonal()
				var middle := _flat(a) + way * (from + to) / 2.0
				if one.height_at(middle.x + out.x * 0.05, middle.y + out.y * 0.05) > one.height_at(middle.x - out.x * 0.05, middle.y - out.y * 0.05):
					out = -out
				var little := minf(0.05, (to - from) * 0.1)
				var low := PackedFloat32Array()
				for s: float in [from + little, to - little]:
					low.append(ground.height(_flat(a) + way * s + out * 0.05))
				# It is even all the way, or slopes along a ramp. Anything else is the ground
				# round the corner, seen from too close to it.
				var between := ground.height(middle + out * 0.05)
				if absf((low[0] + low[1]) / 2.0 - between) > 0.02:
					low.fill(between)
				var top_from := lerpf(a.y, b.y, from / long)
				var top_to := lerpf(a.y, b.y, to / long)
				if low[0] == -INF or low[1] == -INF or maxf(top_from - low[0], top_to - low[1]) < PlatformMap.UNEVEN or minf(top_from - low[0], top_to - low[1]) < -0.1:
					continue
				# Another platform stands flush with this edge: the wall is counted as that one's.
				var inside := middle - out * 0.05
				if ground.height(inside) > (top_from + top_to) / 2.0 + 0.1:
					continue
				var start := Vector3(a.x + way.x * from, low[0], a.z + way.y * from)
				var stop := Vector3(a.x + way.x * to, low[1], a.z + way.y * to)
				if last == null or last.points[-1].distance_to(start) > 0.05:
					last = MapBase.new()
					last.platform = one
					last.points.append(start)
					last.tops.append(top_from)
					found.append(last)
				last.points.append(stop)
				last.tops.append(top_to)
				last.outs.append(out)
	return found


## The squares a stretch comes near.
static func _squares(a: Vector2, b: Vector2) -> Array[Vector2i]:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(0.05)
	var found: Array[Vector2i] = []
	for x in range(floori(box.position.x / SQUARE), floori(box.end.x / SQUARE) + 1):
		for z in range(floori(box.position.y / SQUARE), floori(box.end.y / SQUARE) + 1):
			found.append(Vector2i(x, z))
	return found


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## The height of the wall over a stretch, at its lowest and highest.
func walls(stretch: int) -> Vector2:
	var one := tops[stretch] - points[stretch].y
	var other := tops[stretch + 1] - points[stretch + 1].y
	return Vector2(minf(one, other), maxf(one, other))
