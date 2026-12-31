class_name BasinLand
extends Node3D
## Builds the ground, the rock and the water of act 1 from BasinPlan.
## Rock that can be climbed is pale and smooth, in level layers. All other rock is dark
## and jagged.

const DARK := Color(0.33, 0.35, 0.41)
const DARK_WARM := Color(0.43, 0.40, 0.39)
const PALE := Color(0.84, 0.76, 0.62)
const SAND := Color(0.84, 0.74, 0.52)
const SOIL := Color(0.52, 0.41, 0.28)
const SNOW := Color(0.93, 0.95, 1.0)
## Metres between points along a cliff, and between its layers.
const STEP := 2.6
const LAYER := 2.9

var river_water: MeshInstance3D
var stream_water: MeshInstance3D
var pool_water: MeshInstance3D
var fall: Waterfall
var pool_level := 1.2

var _rng := RandomNumberGenerator.new()
var _rims: Array[PackedVector2Array] = []
## For finding the surface without waiting for physics.
var _tops: TriangleMesh


func build() -> void:
	_rng.seed = 5
	_rims.clear()
	for block in BasinPlan.BLOCKS:
		_rims.append(_rim(block))
	var faces := PackedVector3Array()
	faces.append_array(_build_ground())
	for i in BasinPlan.BLOCKS.size():
		faces.append_array(_build_block(BasinPlan.BLOCKS[i], _rims[i]))
	faces.append_array(_build_way("Ramp", BasinPlan.RAMP, 4.6, 0.3))
	faces.append_array(_build_way("Stairs", BasinPlan.STAIRS, 4.4, 0.95))
	_tops = TriangleMesh.new()
	_tops.create_from_faces(faces)
	_build_boulders()
	_build_water()


## The highest ground at a point, or the highest below `from`.
func on(x: float, z: float, up := 0.0, from := 300.0) -> Vector3:
	var hit := _tops.intersect_ray(Vector3(x, from, z), Vector3.DOWN)
	return Vector3(x, (hit.position.y if not hit.is_empty() else 0.0) + up, z)


func normal_at(x: float, z: float) -> Vector3:
	var hit := _tops.intersect_ray(Vector3(x, 300, z), Vector3.DOWN)
	return hit.normal if not hit.is_empty() else Vector3.UP


## The block that forms the surface here, or {} on the ground of the basin.
func block_at(p: Vector2) -> Dictionary:
	var best := {}
	for i in BasinPlan.BLOCKS.size():
		if Geometry2D.is_point_in_polygon(p, _rims[i]) and (best.is_empty() or BasinPlan.BLOCKS[i].top > best.top):
			best = BasinPlan.BLOCKS[i]
	return best


## Metres to the closest cliff, on either side of it.
func to_cliff(p: Vector2) -> float:
	var best := INF
	for i in BasinPlan.BLOCKS.size():
		var walls: int = BasinPlan.BLOCKS[i].get("walls", 0)
		var outline: Array = BasinPlan.BLOCKS[i].outline
		for k in (walls if walls else outline.size()):
			var a: Vector2 = outline[k]
			var b: Vector2 = outline[(k + 1) % outline.size()]
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, b).distance_squared_to(p))
	return sqrt(best)


## 1 where the wall can be climbed, 0 where it cannot.
static func pale_at(block: Dictionary, p: Vector2) -> float:
	var most := 0.0
	for spot: Vector3 in block.get("climb", []):
		most = maxf(most, 1.0 - smoothstep(spot.z - 0.2, spot.z + 0.6, p.distance_to(Vector2(spot.x, spot.y))))
	return most


# --- The basin ---------------------------------------------------------------------

func _build_ground() -> PackedVector3Array:
	var points := PackedVector2Array()
	var taken := {}
	for line: Array in [BasinPlan.STREAM]:
		var course := BasinPlan.smooth_flat(line, 2.5)
		for i in course.size():
			var along := course[mini(i + 1, course.size() - 1)] - course[maxi(i - 1, 0)]
			for off: float in [-5.0, -3.4, -1.6, 1.6, 3.4, 5.0]:
				_take(points, taken, course[i] + along.orthogonal().normalized() * off, 1.2)
	for i in 30:
		for r: float in [-3.0, 0.0, 2.2]:
			_take(points, taken, Vector2(BasinPlan.POOL.x, BasinPlan.POOL.y) + Vector2.from_angle(TAU * i / 30.0) * (BasinPlan.POOL.z + r), 1.4)
	for path in BasinPlan.PATHS:
		var course := BasinPlan.smooth_flat(path, 2.2)
		for i in course.size():
			var along := course[mini(i + 1, course.size() - 1)] - course[maxi(i - 1, 0)]
			for off: float in [-1.5, 1.5]:
				_take(points, taken, course[i] + along.orthogonal().normalized() * (off + _rng.randf_range(-0.4, 0.4)), 1.1)
	var hall := BasinPlan.HALL.grow(-0.1)
	for x in range(0, 7):
		for z in range(0, 10):
			_take(points, taken, hall.position + hall.size * Vector2(x / 6.0, z / 9.0), 1.0)
	var z := -128.0
	while z < 96.0:
		var x := -146.0
		while x < 190.0:
			_take(points, taken, Vector2(x + _rng.randf_range(-1.2, 1.2), z + _rng.randf_range(-1.2, 1.2)), 2.2 if z < 24.0 else 5.0)
			x += 3.6 if z < 24.0 else 9.0
		z += 3.6 if z < 24.0 else 9.0
	var soil := BasinBuilder.new(1)
	var corners := PackedVector3Array()
	var opens := {}
	for p in points:
		var corner := Vector3(p.x, BasinPlan.ground(p.x, p.y), p.y)
		corners.append(corner)
		var light := lerpf(0.55, 1.0, smoothstep(0.0, 7.0, to_cliff(p)))
		if BasinPlan.HALL.grow(-0.01).has_point(p):
			light = 0.36
		elif absf(p.x + 30) < 14 and absf(p.y + 50) < 9:
			light *= 0.6 # Under the roof of the sawmill.
		opens[corner] = light
	soil.open_at = func(at: Vector3) -> float: return opens.get(at, 1.0)
	var picks := Geometry2D.triangulate_delaunay(points)
	for i in range(0, picks.size(), 3):
		var a := corners[picks[i]]
		var b := corners[picks[i + 1]]
		var c := corners[picks[i + 2]]
		_soil(soil, (a + b + c) / 3.0, absf((b - a).cross(c - a).normalized().y))
		soil.tri(a, b, c, Vector3.UP)
	soil.finish(self, "Ground")
	return soil._verts


func _soil(soil: BasinBuilder, middle: Vector3, level: float) -> void:
	var here := Vector2(middle.x, middle.z)
	var inland := BasinPlan.inland(middle.x, middle.z)
	var spots := BasinPlan.noise(middle.x * 6.0, middle.z * 6.0)
	var color := BasinPlan.grass(clampf((middle.x - 30.0) / 190.0, 0.0, 0.4) + spots * 0.12)
	soil.use(BasinPaint.GRASS, color, color.lerp(Color(0.25, 0.44, 0.19), clampf(-spots, 0.0, 0.6)))
	if BasinPlan.HALL.has_point(here):
		soil.use(BasinPaint.PALE, Color(0.42, 0.42, 0.46), Color(0.42, 0.42, 0.46))
	elif inland < 13.0 + spots * 7.0:
		var wet := smoothstep(2.5, -2.0, inland)
		soil.use(BasinPaint.EARTH, SAND, SAND.lerp(Color(0.50, 0.47, 0.36), wet))
	elif middle.y < 1.9 and (BasinPlan.to_line(BasinPlan.STREAM, here) < 4.5 or here.distance_to(Vector2(BasinPlan.POOL.x, BasinPlan.POOL.y)) < BasinPlan.POOL.z + 1.5):
		soil.use(BasinPaint.ROCK, Color(0.44, 0.44, 0.42), Color(0.44, 0.44, 0.42))
	elif BasinPlan.to_path(here) < 1.5 + spots * 0.8:
		soil.use(BasinPaint.EARTH, SOIL, SOIL.lightened(0.12))
	elif here.distance_to(BasinPlan.YARD) < 15.0 + spots * 12.0:
		soil.use(BasinPaint.EARTH, SOIL, SOIL.lerp(Color(0.62, 0.50, 0.32), 0.4 + spots))
	elif to_cliff(here) < 2.4 + spots * 2.0 or level < 0.75:
		soil.use(BasinPaint.EARTH, Color(0.40, 0.40, 0.36), Color(0.40, 0.42, 0.34))


func _take(points: PackedVector2Array, taken: Dictionary, p: Vector2, room: float) -> void:
	var cell := Vector2i((p / 5.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other: Vector2 in taken.get(cell + Vector2i(x, y), []):
				if other.distance_to(p) < room:
					return
	if not taken.has(cell):
		taken[cell] = []
	taken[cell].append(p)
	points.append(p)


# --- Rock with a flat top ----------------------------------------------------------

## The rim, a point every few metres, crumpled except where it can be climbed.
func _rim(block: Dictionary) -> PackedVector2Array:
	var outline: Array = block.outline
	var walls: int = block.get("walls", outline.size())
	var rim := PackedVector2Array()
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var step := STEP if i < walls and not block.name.begins_with("Foot") else 9.0 if i < walls else 24.0
		var pieces := maxi(roundi(a.distance_to(b) / step), 1)
		for k in pieces:
			var p := a.lerp(b, float(k) / pieces)
			var pale := pale_at(block, p)
			var straight := _in_hall_wall(a, b)
			if k > 0 and i < walls and not straight:
				p += (b - a).orthogonal().normalized() * _rng.randf_range(-0.9, 0.9) * (1.0 - pale * 0.85)
			rim.append(p)
	return rim


static func _in_hall_wall(a: Vector2, b: Vector2) -> bool:
	var hall := BasinPlan.HALL.grow(1.2)
	return hall.has_point(a) and hall.has_point(b)


func _build_block(block: Dictionary, rim: PackedVector2Array) -> PackedVector3Array:
	var dark := BasinBuilder.new(hash(block.name) % 1000)
	var pale := BasinBuilder.new(3)
	var count := rim.size()
	var outline: Array = block.outline
	var last_wall: Vector2 = outline[mini(block.get("walls", 999), outline.size() - 1)]
	var top: float = block.top
	var base := -8.0
	for other in BasinPlan.BLOCKS: # No deeper than needed: down into the block below it.
		if other.name != block.name and other.top < top and not block.name.begins_with("Foot") and top - other.top < 13.0 and block.name in ["Lookout", "Perch"]:
			base = maxf(base, other.top - 3.0 if Geometry2D.is_point_in_polygon(outline[0], PackedVector2Array(other.outline)) else base)
	var huge: bool = block.name.begins_with("Foot")
	var layers := maxi(roundi((top - base) / (LAYER if not huge else 8.0)), 2)
	# Which way is out.
	var out := PackedVector2Array()
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(rim) else 1.0
	var how_pale := PackedFloat32Array()
	for i in count:
		out.append((rim[(i + 1) % count] - rim[i - 1]).orthogonal().normalized() * turn)
		how_pale.append(pale_at(block, rim[i]))
	if not Geometry2D.is_point_in_polygon(rim[0] - out[0] * 0.5, rim):
		for i in count:
			out[i] = -out[i]
	var rows: Array[PackedVector3Array] = []
	for k in layers + 1:
		var row := PackedVector3Array()
		for i in count:
			var p := rim[i]
			var down := (top - base) * k / layers
			if k > 0:
				var column := absf(BasinPlan.noise(p.x * 9.0, p.y * 9.0 + 77.0)) * 3.4 - 0.3
				var jag := column + _rng.randf_range(-0.55, 0.85) + down * (0.10 if not huge else 0.30)
				if huge:
					jag = down * 0.42 + _rng.randf_range(-3.5, 3.5)
				# Broad, level layers, each a little further in than the one below it.
				var calm := 0.10 + down * 0.035 + BasinPlan.noise(p.x * 5.0, down * 6.0) * 0.35 + 0.22 * float(k % 2)
				var far := lerpf(jag, calm, how_pale[i])
				if _in_hall_wall(p, p):
					far = 0.0
				p += out[i] * far
				down += _rng.randf_range(-0.8, 0.8) * (1.0 - how_pale[i]) * (1.0 if not huge else 2.5) * (0.0 if k == layers else 1.0)
			row.append(Vector3(p.x, top - down, p.y))
		rows.append(row)
	var walled := false
	for i in count:
		if rim[i].is_equal_approx(last_wall):
			walled = block.has("walls")
		if walled:
			break
		var j := (i + 1) % count
		for k in layers:
			var a := rows[k][i]
			var b := rows[k][j]
			var c := rows[k + 1][j]
			var d := rows[k + 1][i]
			var middle := (a + b + c + d) / 4.0
			if middle.y < -4.0:
				continue
			# The pale rock has a ragged edge.
			var paleness := (how_pale[i] + how_pale[j]) / 2.0
			var climb := paleness > 0.6 + BasinPlan.noise(middle.x * 7.0 + 50.0, middle.y * 14.0 + middle.z * 7.0) * 0.3
			var into := pale if climb else dark
			var outward := Vector3(out[i].x, 0.15, out[i].y)
			var foot := BasinPlan.ground(middle.x + out[i].x * 2.0, middle.z + out[i].y * 2.0)
			into.open = lerpf(0.62, 1.0, smoothstep(foot, foot + 7.0, middle.y)) * (0.4 if _in_hall_wall(rim[i], rim[j]) else 1.0)
			if climb:
				var tone := PALE.lerp(Color(0.74, 0.64, 0.52), 0.5 + 0.5 * sin(middle.y * 1.9))
				into.use(BasinPaint.PALE, tone, tone)
			else:
				var tone := DARK.lerp(DARK_WARM, clampf(0.5 + BasinPlan.noise(middle.x * 2.0, middle.y * 6.0), 0.0, 1.0) * (1.0 - block.dry * 0.6))
				tone = tone.lerp(Color(0.38, 0.45, 0.60), block.dry * 0.45)
				# Moss low down where it is green.
				if middle.y < foot + 5.0 and BasinPlan.noise(middle.x * 8.0, middle.z * 8.0) > 0.12 and not _in_hall_wall(rim[i], rim[j]) and block.dry < 0.4:
					tone = tone.lerp(Color(0.26, 0.40, 0.20), 0.65)
				tone = tone.lerp(PALE.darkened(0.25), paleness * 0.4)
				var ledge := SNOW if (middle.y > 34.0 if huge else block.dry > 0.7 and middle.y > 16.0) and BasinPlan.noise(middle.x * 1.5, middle.z * 1.5) > -0.1 else tone.lerp(BasinPlan.grass(block.dry), 0.75) if block.dry < 0.7 else tone.lightened(0.15)
				into.use(BasinPaint.ROCK, tone, ledge)
			# The diagonal goes this way and that, so that the facets do not line up.
			if (i + k) % 2:
				into.tri(a, b, c, outward)
				into.tri(a, c, d, outward)
			else:
				into.tri(a, b, d, outward)
				into.tri(b, c, d, outward)
	_build_top(block, rim, dark, walled)
	dark.finish(self, block.name)
	pale.finish(self, "%sClimb" % block.name, 1, true)
	return dark._verts


func _build_top(block: Dictionary, rim: PackedVector2Array, into: BasinBuilder, _open: bool) -> void:
	var huge: bool = block.name.begins_with("Foot")
	var points := rim.duplicate()
	var taken := {}
	var bounds := Rect2(rim[0], Vector2.ZERO)
	for p in rim:
		bounds = bounds.expand(p)
		_take(PackedVector2Array(), taken, p, 0.1)
	if block.name == "Bluff":
		var course := BasinPlan.smooth_flat(BasinPlan.RIVER, 4.0)
		for i in course.size():
			var along := course[mini(i + 1, course.size() - 1)] - course[maxi(i - 1, 0)]
			for off: float in [-0.75, -0.62, -0.3, 0.3, 0.62, 0.75]:
				var p := course[i] + along.orthogonal().normalized() * off * BasinPlan.RIVER_WIDE
				if Geometry2D.is_point_in_polygon(p, rim) and _rim_distance(p, rim) > 0.8:
					_take(points, taken, p, 1.1)
	var x := bounds.position.x
	var step := 3.4 if not huge else 12.0
	while x < bounds.end.x:
		var z := bounds.position.y
		while z < bounds.end.y:
			var p := Vector2(x, z) + Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.9, 0.9))
			z += step
			# Far from where anyone gets, a few big triangles will do.
			if block.name == "Bluff" and (p.y < -168.0 or p.x < -118.0) and (roundi((p.x + p.y) / step) % 4 or roundi(p.x / step) % 3):
				continue
			if Geometry2D.is_point_in_polygon(p, rim) and _rim_distance(p, rim) > 1.4:
				_take(points, taken, p, 1.8)
		x += step
	var corners := PackedVector3Array()
	for i in points.size():
		var p := points[i]
		corners.append(Vector3(p.x, block.top if i < rim.size() else BasinPlan.top_of(block, p, _rim_distance(p, rim)), p.y))
	into.open = 1.0
	var picks := Geometry2D.triangulate_delaunay(points)
	for i in range(0, picks.size(), 3):
		var a := corners[picks[i]]
		var b := corners[picks[i + 1]]
		var c := corners[picks[i + 2]]
		var middle := (a + b + c) / 3.0
		var here := Vector2(middle.x, middle.z)
		if not Geometry2D.is_point_in_polygon(here, rim):
			continue
		var spots := BasinPlan.noise(middle.x * 6.0, middle.z * 6.0)
		var dry: float = block.dry + spots * 0.18
		var color := BasinPlan.grass(dry)
		into.use(BasinPaint.GRASS if dry < 0.85 else BasinPaint.ROCK, color.darkened(0.1), color)
		var rim_near := _rim_distance(here, rim)
		if block.name == "Bluff":
			var river := BasinPlan.to_line(BasinPlan.RIVER, here)
			if river < BasinPlan.RIVER_WIDE * 0.62:
				into.use(BasinPaint.ROCK, Color(0.40, 0.42, 0.42), Color(0.40, 0.42, 0.42))
			elif middle.z < -108.0 or BasinPlan.beyond_river(here):
				var floor_color := Color(0.30, 0.40, 0.18).lerp(Color(0.44, 0.36, 0.20), clampf(0.4 + spots * 2.0, 0.0, 1.0))
				into.use(BasinPaint.GRASS, floor_color, floor_color)
		elif block.dry > 0.66 and BasinPlan.noise(middle.x * 2.4 + 9.0, middle.z * 2.4) > 0.22 - (block.dry - 0.66) * 1.1:
			into.use(BasinPaint.SNOW, SNOW, SNOW)
		elif spots < -0.22 and block.dry > 0.3 and block.dry < 0.8:
			into.use(BasinPaint.ROCK, Color(0.5, 0.49, 0.5), Color(0.52, 0.50, 0.49))
		if pale_at(block, here) > 0.3 and rim_near < 2.6:
			into.use(BasinPaint.PALE, PALE, PALE.lightened(0.05))
		into.tri(a, b, c, Vector3.UP)


static func _rim_distance(p: Vector2, rim: PackedVector2Array) -> float:
	var best := INF
	for i in rim.size():
		var a := rim[i]
		if absf(a.x - p.x) > 30.0 or absf(a.y - p.y) > 30.0:
			continue
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, rim[(i + 1) % rim.size()]).distance_squared_to(p))
	return minf(sqrt(best), 30.0)


# --- Ways up on foot ---------------------------------------------------------------

## A broad way along a line, with rough stone under it.
func _build_way(title: String, line: Array, wide: float, dry: float) -> PackedVector3Array:
	var stone := BasinBuilder.new(9)
	var course := BasinPlan.smooth(line, 1.5)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in course.size():
		var along := course[mini(i + 1, course.size() - 1)] - course[maxi(i - 1, 0)]
		var side := Vector3(-along.z, 0, along.x).normalized() * wide / 2.0
		left.append(course[i] - side * _rng.randf_range(0.92, 1.12))
		right.append(course[i] + side * _rng.randf_range(0.92, 1.12))
	var foot := [PackedVector3Array(), PackedVector3Array()]
	var waist := [PackedVector3Array(), PackedVector3Array()]
	for i in course.size():
		for k in 2:
			var a: Vector3 = [left, right][k][i]
			var away := (a - course[i]) * Vector3(1, 0, 1)
			var low := Vector3(a.x, minf(BasinPlan.ground(a.x, a.z) - 1.0, a.y - 6.0) if dry < 0.6 else a.y - 11.0, a.z) + away * 0.35
			foot[k].append(low)
			waist[k].append(a.lerp(low, 0.5) + away * _rng.randf_range(-0.05, 0.3))
	var worn := SOIL.lightened(0.15).lerp(Color(0.62, 0.6, 0.6), dry)
	var rock := DARK_WARM.lerp(Color(0.40, 0.46, 0.60), dry * 0.5)
	for i in course.size() - 1:
		stone.use(BasinPaint.EARTH if dry < 0.6 else BasinPaint.PALE, rock, worn.lightened(_rng.randf_range(-0.05, 0.08)))
		stone.quad(left[i], left[i + 1], right[i + 1], right[i], Vector3.UP)
		stone.use(BasinPaint.ROCK, rock)
		for k in 2:
			var edge: PackedVector3Array = [left, right][k]
			var away := (edge[i] - course[i]) * Vector3(1, 0, 1)
			stone.quad(edge[i], edge[i + 1], waist[k][i + 1], waist[k][i], away)
			stone.quad(waist[k][i], waist[k][i + 1], foot[k][i + 1], foot[k][i], away)
	stone.finish(self, title)
	return stone._verts


# --- Loose boulders ----------------------------------------------------------------

func _build_boulders() -> void:
	var rock := BasinBuilder.new(21)
	var spots: Array[Vector4] = []
	for i in 260:
		var p := Vector2(_rng.randf_range(-100, 100), _rng.randf_range(-98, 4))
		if to_cliff(p) < 5.0 and block_at(p).is_empty() and not in_the_way(p):
			spots.append(Vector4(p.x, p.y, _rng.randf_range(0.5, 1.9), 0.2))
	for block in BasinPlan.BLOCKS:
		if block.name.begins_with("T"):
			for i in 5:
				var p: Vector2 = (block.outline[_rng.randi() % block.outline.size()] as Vector2).lerp(_middle(block), _rng.randf_range(0.12, 0.35))
				if not in_the_way(p):
					spots.append(Vector4(p.x, p.y, _rng.randf_range(0.4, 1.3), block.dry))
	for spot in spots:
		var tone := DARK_WARM.lerp(Color(0.42, 0.48, 0.60), spot.w).lightened(_rng.randf_range(0.0, 0.12))
		rock.use(BasinPaint.ROCK, tone, SNOW if spot.w > 0.8 else tone.lerp(BasinPlan.grass(spot.w), 0.4))
		rock.open = 0.85
		rock.lump(on(spot.x, spot.y) + Vector3.UP * spot.z * 0.25, Vector3(1, _rng.randf_range(0.7, 1.1), 1) * spot.z, _rng.randf() * TAU)
	rock.finish(self, "Boulders")


static func _middle(block: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for p: Vector2 in block.outline:
		sum += p
	return sum / block.outline.size()


## Where nothing should stand by chance: paths, buildings, climbs and water.
func in_the_way(p: Vector2) -> bool:
	if BasinPlan.to_path(p) < 3.0 or p.distance_to(BasinPlan.YARD) < 22.0 or BasinPlan.HALL.grow(7.0).has_point(p):
		return true
	if BasinPlan.to_line(BasinPlan.STREAM, p) < 5.0 or p.distance_to(Vector2(BasinPlan.POOL.x, BasinPlan.POOL.y)) < BasinPlan.POOL.z + 2.0:
		return true
	for way: Array in [BasinPlan.RAMP, BasinPlan.STAIRS]:
		for at: Vector3 in way:
			if p.distance_to(Vector2(at.x, at.z)) < 6.0:
				return true
	for at: Vector3 in [BasinPlan.LIFT_LOW, BasinPlan.LIFT_HIGH]:
		if p.distance_to(Vector2(at.x, at.z)) < 8.0:
			return true
	for at: Vector2 in [Vector2(78, -45), Vector2(70, -45), Vector2(87, -45), Vector2(120, -26), Vector2(120, -10), Vector2(104, -52), Vector2(108, -52), Vector2(-100, -24)]:
		if p.distance_to(at) < 6.0:
			return true
	for block in BasinPlan.BLOCKS:
		for spot: Vector3 in block.get("climb", []):
			if p.distance_to(Vector2(spot.x, spot.y)) < spot.z + 1.5:
				return true
	return false


# --- Water ---------------------------------------------------------------------------

func _build_water() -> void:
	var lake := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 7000.0
	lake.mesh = sheet
	lake.name = "Lake"
	_as_water(lake, 0.0)
	add_child(lake)
	river_water = _ribbon("River", BasinPlan.RIVER, BasinPlan.RIVER_WIDE * 1.25, func(_t: float) -> float: return BasinPlan.RIVER_LEVEL, 1.6)
	stream_water = _ribbon("Stream", BasinPlan.STREAM, BasinPlan.STREAM_WIDE * 1.5, func(t: float) -> float: return lerpf(pool_level, 0.02, pow(t, 1.6)), 2.2)
	pool_water = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = BasinPlan.POOL.z + 2.5
	disc.bottom_radius = disc.top_radius
	disc.height = 0.01
	disc.radial_segments = 24
	pool_water.mesh = disc
	pool_water.name = "Pool"
	pool_water.position = Vector3(BasinPlan.POOL.x, pool_level + 0.02, BasinPlan.POOL.y)
	_as_water(pool_water, 0.0)
	add_child(pool_water)
	fall = Waterfall.new()
	fall.name = "Fall"
	fall.points = PackedVector3Array([Vector3(0, 0, -3), Vector3(0, -0.3, 0), Vector3(0, -3.5, 1.6), Vector3(0, -8.0, 2.4), Vector3(0, -13.0, 3.0), Vector3(0, -18.3, 3.4)])
	fall.width = 7.5
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/waterfall.gdshader")
	fall.material_override = paint
	fall.position = Vector3(-63, BasinPlan.RIVER_LEVEL + 0.1, -83)
	add_child(fall)


func _as_water(part: MeshInstance3D, flow: float) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/basin_water.gdshader")
	paint.set_shader_parameter(&"flow", flow)
	part.material_override = paint
	part.set_meta(&"no_look", true)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ribbon(title: String, line: Array, wide: float, height: Callable, flow: float) -> MeshInstance3D:
	var course := BasinPlan.smooth_flat(line, 2.5)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var gone := 0.0
	for i in course.size():
		if i > 0:
			gone += course[i].distance_to(course[i - 1])
		var along := course[mini(i + 1, course.size() - 1)] - course[maxi(i - 1, 0)]
		var side := along.orthogonal().normalized() * wide / 2.0
		var y: float = height.call(float(i) / (course.size() - 1))
		for way: float in [-1.0, 1.0]:
			tool.set_uv(Vector2(way * wide / 2.0, gone))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(course[i].x + side.x * way, y, course[i].y + side.y * way))
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.name = title
	_as_water(part, flow)
	add_child(part)
	return part
