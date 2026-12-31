class_name MapRules
extends RefCounted
## What a map needs room for, measured from the bases of its walls. Nothing is forbidden: a broken
## rule only gets a red patch (RuleMarks). All the numbers are here, in metres.

const TOP_GRADE := 20.0  ## Degrees on playable, variable-height platform tops.
const RAMP_FRONT := 5.0  ## Level ground in front of the lower end of a ramp.
const RAMP_TOP := 3.0  ## Level top to step out on at its upper end.
const LEDGE_FRONT := 2.0  ## Free below a ledge he jumps or grabs.
const CLIMB_FRONT := 3.0  ## Free at the foot of a climb.
const PASSAGE := 4.0  ## Between two bases that face each other.
const SLOPE_TO_RAMP := 3.0  ## Between a ramp and a half layer that is to be a slope.

## Shorter stretches than this are only corners.
const CORNER := 2.0
## Walls that face each other, turned at most this much from it, make a passage.
const FACING := 0.6
const STEP := 0.5


## A broken rule: why, and the places on the map that lack room, one for each half metre.
class Fault:
	var why := ""
	var patch: PackedVector2Array

	func _init(reason: String, places: PackedVector2Array) -> void:
		why = reason
		patch = places

	func middle() -> Vector2:
		var sum := Vector2.ZERO
		for p in patch:
			sum += p
		return sum / patch.size()


var _map: PlatformMap
var _solid: Array[MapPlatform]
var _ground: MapGround
var _faults: Array[Fault] = []


static func check(map: PlatformMap) -> Array[Fault]:
	var rules := MapRules.new()
	rules._map = map
	rules._solid = map.platforms().filter(func(one: MapPlatform) -> bool: return one.solid)
	rules._ground = MapGround.new(map)
	rules._tops()
	rules._ramps()
	rules._climbs()
	rules._bases()
	rules._bridges()
	return rules._faults


func _bridges() -> void:
	if not _map.shape():
		return
	for one in _solid:
		if one.has_method(&"exposed_roots"):
			var patch: PackedVector2Array = one.exposed_roots()
			if not patch.is_empty():
				var reason := "%s has exposed supports. Check Margin, brace depth and the receiving wall." % one.name
				_faults.append(Fault.new(reason, patch))


## Test both the authored height field and the displaced triangles. Noise must
## never erase a violation in the source. Wall faces and undersides are excluded.
func _tops() -> void:
	var shape := _map.shape()
	for one in _solid:
		if one.out_of_bounds_top or not one.rise or one.rise.has_method(&"under"):
			continue
		var patch := PackedVector2Array()
		var worst := TOP_GRADE
		for i in range(0, one.top_corners, 3):
			var a := one.faces[i]
			var b := one.faces[i + 1]
			var c := one.faces[i + 2]
			var normal := (c - a).cross(b - a)
			if normal.y < 0.0001 or normal.length() < 0.4:
				continue
			var middle := (a + b + c) / 3.0
			var p := Vector2(middle.x, middle.z)
			var grade := rad_to_deg(normal.angle_to(Vector3.UP))
			if shape:
				a.y += shape.lift(a.x, a.z, one)
				b.y += shape.lift(b.x, b.z, one)
				c.y += shape.lift(c.x, c.z, one)
				grade = rad_to_deg((c - a).cross(b - a).angle_to(Vector3.UP))
				a.y = one.level(Vector2(a.x, a.z))
				b.y = one.level(Vector2(b.x, b.z))
				c.y = one.level(Vector2(c.x, c.z))
				grade = maxf(grade, rad_to_deg((c - a).cross(b - a).angle_to(Vector3.UP)))
			if grade > TOP_GRADE and _ground.height(p) <= one.level(p) + 0.1:
				patch.append(p)
				worst = maxf(worst, grade)
		if not patch.is_empty():
			_faults.append(Fault.new("%s top reaches %.1f° (limit %.0f°). Ease the slope or add a cliff." % [one.name, worst, TOP_GRADE], patch))


func _level(p: Vector2, height: float) -> bool:
	return absf(_ground.height(p) - height) < MapHeights.RANGES[MapHeights.WALK].to + 0.05


## The ground before a line from `a` to `b`, out to `far`. A fault if it isn't level all over.
func _room(a: Vector2, b: Vector2, out: Vector2, far: float, height: float, why: String) -> void:
	var patch := PackedVector2Array()
	var has := far
	var side := (b - a).normalized()
	var wide := a.distance_to(b)
	var rows := roundi(far / STEP)
	var columns := maxi(roundi(wide / STEP), 1)
	for row in rows:
		for column in columns:
			var p := a + side * wide * (column + 0.5) / columns + out * (row + 0.5) * STEP
			patch.append(p)
			if not _level(p, height):
				has = minf(has, row * STEP)
	if has < far:
		_faults.append(Fault.new(why % [_metres(far), _metres(has)], patch))


static func _metres(much: float) -> String:
	return str(snappedf(much, 0.1)).trim_suffix(".0")


func _ramps() -> void:
	for area in _map.areas():
		if area.has_method(&"cut_cliffs") and area.made and area.made.steepest > MapArea.STEEPEST:
			var why := "Ramp: %.1f° exceeds %.0f°. Extend the run or add a cliff." % [area.made.steepest, MapArea.STEEPEST]
			_faults.append(Fault.new(why, PackedVector2Array([area.made.steepest_at])))
	var slopes: Array[MapLedge] = _map.ledges().filter(func(ledge: MapLedge) -> bool: return ledge.category == MapHeights.SMOOTH)
	for one in _solid:
		var at := Vector2(one.position.x, one.position.z)
		for ramp in one.ramps():
			var cuts := ramp.cuts.filter(func(cut: Dictionary) -> bool: return cut.t >= 0.0)
			if cuts.size() < 2:
				continue
			_ramp_end(cuts[0], cuts[1], at, RAMP_FRONT, "Ramp: needs %s m of level ground in front, has %s")
			_ramp_end(cuts[-1], cuts[-2], at, RAMP_TOP, "Ramp: needs %s m of level top to step out on, has %s")
			_slope_beside(ramp, at, slopes)


func _ramp_end(cut: Dictionary, next: Dictionary, at: Vector2, far: float, why: String) -> void:
	var a: Vector2 = cut.outer + at
	var b: Vector2 = cut.inner + at
	var out := (b - a).normalized().orthogonal()
	if out.dot((next.outer + next.inner) / 2.0 + at - (a + b) / 2.0) > 0.0:
		out = -out
	_room(a, b, out, far, cut.height, why)


func _slope_beside(ramp: MapRamp, at: Vector2, slopes: Array[MapLedge]) -> void:
	var line := Transform2D(0.0, at) * ramp.footprint()
	var patch := PackedVector2Array()
	var nearest := INF
	for ledge in slopes:
		for i in ledge.points.size() - 1:
			var a := MapBase._flat(ledge.points[i])
			var b := MapBase._flat(ledge.points[i + 1])
			for k in maxi(ceili(a.distance_to(b) / STEP), 1):
				var p := a.lerp(b, minf(k * STEP / maxf(a.distance_to(b), 0.01), 1.0))
				var far := 0.0 if Geometry2D.is_point_in_polygon(p, line) else INF
				for n in line.size():
					far = minf(far, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[n], line[(n + 1) % line.size()])))
				if far < SLOPE_TO_RAMP:
					patch.append(p)
					nearest = minf(nearest, far)
	if not patch.is_empty():
		_faults.append(Fault.new("Slope: needs %s m to the ramp, has %s" % [_metres(SLOPE_TO_RAMP), _metres(nearest)], patch))


func _climbs() -> void:
	for one in _solid:
		var walk := OutlineWalk.new(one.line)
		for climb in one.climbs():
			var middle := walk.nearest(climb.place())
			var a := walk.at(middle - climb.width / 2.0) + Vector2(one.position.x, one.position.z)
			var b := walk.at(middle + climb.width / 2.0) + Vector2(one.position.x, one.position.z)
			var out := (b - a).normalized().orthogonal()
			if out.dot(walk.outwards(middle, 0.1)) < 0.0:
				out = -out
			# On a round wall the line between the two lies in the rock.
			var bulge := out * maxf(out.dot(walk.at(middle) + Vector2(one.position.x, one.position.z) - a), 0.0)
			a += bulge
			b += bulge
			_room(a, b, out, CLIMB_FRONT, one.level(climb.place() + one._at()) - climb.height, "Climb: needs %s m free at its foot, has %s")


## Goes along every wall, half a metre at a time, and looks straight out from it.
func _bases() -> void:
	# Nobody gets up on a bridge that hangs between walls (Height in map_bridge.gd).
	var hung := _solid.filter(func(one: MapPlatform) -> bool: return one.rise and "hung" in one.rise and one.rise.hung)
	for base in _map.bases():
		if base.platform.to_be_smoothed:
			continue
		var tight := PackedVector2Array()
		var narrowest := INF
		var tight_long := 0.0
		var short := PackedVector2Array()
		var least := INF
		var short_long := 0.0
		for i in base.outs.size():
			var a := MapBase._flat(base.points[i])
			var b := MapBase._flat(base.points[i + 1])
			var pieces := maxi(roundi(a.distance_to(b) / STEP), 1)
			var piece := a.distance_to(b) / pieces
			var walls := base.walls(i)
			var before := (a + b) / 2.0 + base.outs[i] * 0.3
			if hung.any(func(one: MapPlatform) -> bool: return absf(one.height_at(before.x, before.y) - base.points[i].y) < 0.5):
				continue
			var is_low: bool = walls.y - walls.x < 0.05 and walls.y > MapHeights.RANGES[MapHeights.WALK].to + 0.05 and walls.y <= MapHeights.RANGES[MapHeights.GRAB].to
			for k in pieces:
				var p := a.lerp(b, (k + 0.5) / pieces)
				var ground := lerpf(base.points[i].y, base.points[i + 1].y, (k + 0.5) / pieces)
				var wide := _across(p, base.outs[i], ground) if walls.x > MapHeights.RANGES[MapHeights.WALK].to else INF
				if wide < PASSAGE:
					_add_row(tight, p, base.outs[i], wide)
					narrowest = minf(narrowest, wide)
					tight_long += piece
				else:
					_end_run(tight, tight_long, "Passage: needs %s m between the walls, has %s", PASSAGE, narrowest)
					tight = PackedVector2Array()
					narrowest = INF
					tight_long = 0.0
				var free := _free(p, base.outs[i], ground) if is_low else INF
				if free < LEDGE_FRONT:
					_add_row(short, p, base.outs[i], LEDGE_FRONT)
					least = minf(least, free)
					short_long += piece
				else:
					_end_run(short, short_long, "Ledge: needs %s m free below it, has %s", LEDGE_FRONT, least)
					short = PackedVector2Array()
					least = INF
					short_long = 0.0
		_end_run(tight, tight_long, "Passage: needs %s m between the walls, has %s", PASSAGE, narrowest)
		_end_run(short, short_long, "Ledge: needs %s m free below it, has %s", LEDGE_FRONT, least)


func _add_row(patch: PackedVector2Array, p: Vector2, out: Vector2, far: float) -> void:
	for k in maxi(ceili(far / STEP), 1):
		patch.append(p + out * (k + 0.5) * STEP)


func _end_run(patch: PackedVector2Array, long: float, why: String, needs: float, has: float) -> void:
	if long < CORNER:
		return
	var fault := Fault.new(why % [_metres(needs), _metres(has)], patch)
	# The same passage is seen from both of its walls.
	for old in _faults:
		if old.why.get_slice(":", 0) == why.get_slice(":", 0) and old.middle().distance_to(fault.middle()) < needs:
			return
	_faults.append(fault)


## How far it is to a wall that faces this one, or INF.
func _across(p: Vector2, out: Vector2, ground: float) -> float:
	var far := _to_wall(p, out, ground)
	if far >= PASSAGE:
		return INF
	var side := out.orthogonal() * 0.5
	var one := _to_wall(p + side, out, ground)
	var other := _to_wall(p - side, out, ground)
	return far if absf(one - far) < FACING * 0.5 and absf(other - far) < FACING * 0.5 else INF


func _to_wall(p: Vector2, out: Vector2, ground: float) -> float:
	var far := 0.1
	var big := 0.5
	while far < PASSAGE:
		var at := p + out * far
		var height := _ground.height(at)
		if height > ground + MapHeights.RANGES[MapHeights.WALK].to + 0.05:
			if big > 0.1 and far > 0.1:
				# Back, and on in smaller steps.
				far -= big - 0.1
				big = 0.1
				continue
			return INF if _ground.is_marked(at) else far
		if height < ground - MapHeights.RANGES[MapHeights.WALK].to - 0.05:
			return INF
		far += big
	return INF


func _free(p: Vector2, out: Vector2, ground: float) -> float:
	var far := 0.1
	while far < LEDGE_FRONT:
		if not _level(p + out * far, ground):
			return far
		far += 0.1
	return INF
