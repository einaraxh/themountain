class_name RockWall
extends RefCounted
## A stretch of wall as rock: large, flat slabs that meet in sharp edges, each divided into even
## triangles. It is worked out on the wall rolled out flat, where X is metres along the edge and Y
## is metres below the top. The top edge is the outline itself, point for point; below it the slabs
## go in under it, more in some places than in others, and come out again towards the ground.
##
## Every slab is uneven in itself too: the corners of its triangles stand out or lie in a little, and
## each triangle has a shade of its own. The higher the wall, the less of that, or it would look like
## crumpled foil from afar.

## Metres across a slab, along the wall and down it.
const SLAB := Vector2(3.6, 7.0)
## High walls have larger ones: so many times as large at 28 m.
const LARGER := 1.4
const LEDGE := Vector2(1.4, 2.6)
## No slab cuts off more of a bend than this, or than this share of how deep the wall may go.
const BEND := 0.35
const BEND_SHARE := 0.55
## Outlines that turn more than this at a point have a sharp corner there.
const SHARP := 0.6
## Metres in for each metre down, right under the top edge.
const STEEPEST := 0.36
## A slab's corners keep this far from the sides of a climb, and from each other.
const APART := 1.7
## Metres along the edge from a climb to the rim beside it.
static var SIDE := Vector2(MapClimb.BEVEL, MapClimb.RECESS).length()
## This far down the wall has left the bend of the edge for flat slabs.
const FLAT := 2.0

const OUT := 0.6
## A climb goes in under its edge by this share of what a wall may.
const CALM := 0.5
## Metres beside a climb before the rock is as rough as anywhere else.
const TO_CLIMB := 7.0
## How much paler or darker one slab may be than another, and how much darker the deepest places are.
const TONE := 0.09
const DEEP_TONE := 0.14
## Metres that the corners of triangles stand out or lie in at most, on a wall up to 8 m high, and how
## much paler or darker one triangle may be than the next. At 28 m it is so much less.
const FACET := 0.42
const FACET_TONE := 0.085
const FACET_CALM := 0.45
## The same on a climb, as shares of those.
const CLIMB_FACET := 0.3
const CLIMB_TONE := 0.6
## Metres below the top edge before they are uneven, and how far they may stand out in front of it.
const FROM_EDGE := 1.2
const FACET_OUT := 0.15
## The sides of a climb go in and out: so many metres into it, with so much beside them moved along,
## and none at the very top and foot.
const JAG := 0.8
const JAG_SOFT := 2.0
const JAG_FROM := 1.2
const JAG_STEP := 0.55
const CLIMB_ROW := 2.1
## The notches of the edge go on down the wall, less and less, to this share of them so far down.
const NOTCH_LEFT := 0.45
const NOTCH_DOWN := Vector2(0.8, 7.0)
## No face on a wall lies flatter than this (the height of its normal): one could stand on it.
const FLATTEST := 0.5
## The sides of a climb lie in their own shade.
const SIDE_TONE := 0.72

## Three to a triangle, on the map.
var corners := PackedVector3Array()
## And how far along the edge they are.
var along := PackedFloat32Array()
## How bright each triangle is painted. All of a slab is alike.
var tones := PackedFloat32Array()
## How deep the wall lies in behind the edge, by metres along it and below it.
var depths := MapHeightField.new()

var _line: PackedVector2Array
## How far each of its points is moved to where the edge really is, and the edge there.
var _shifts: PackedVector2Array
var _edge_line := PackedVector2Array()
var _ins := PackedVector2Array()
var _at := PackedFloat32Array()
var _deep: PackedFloat32Array
var _high: PackedFloat32Array
var _lifts: PackedFloat32Array
## Metres below the top where a wall is back at its planned height.
var _fades := PackedFloat32Array()
var _top := 0.0
var _down := 0.0
var _space := 1.5
var _round := false
## Places on the wall that are left even, since faces there would be too flat.
var _gentler := {}
var _too_flat := {}
## From where to where along the edge each climb goes.
var _climbs: Array[Vector2] = []
var _outline: PackedVector2Array
var _dice := RandomNumberGenerator.new()
var _noise: FastNoiseLite
## The corners of the slabs, rolled out and on the map.
var _spots := PackedVector2Array()
var _places := PackedVector3Array()
var _sides := {}


## `line` is the stretch of edge as it is drawn, without the notches in `shifts`, the same point first and last if it goes all the way round, and
## the others have a number for each of its points. `fixed` are points where a new slab has to begin.
func _init(outline: PackedVector2Array, line: PackedVector2Array, shifts: PackedVector2Array, ins: PackedVector2Array, deep: PackedFloat32Array, high: PackedFloat32Array, lifts: PackedFloat32Array, top: float, foot: float, spacing: float, fixed: PackedInt32Array, chance: int, climbs := []) -> void:
	_outline = outline
	_line = line
	_shifts = shifts
	for i in line.size():
		_edge_line.append(line[i] + shifts[i])
	_ins = ins
	_deep = deep
	_high = high
	_lifts = lifts
	_top = top
	_down = top - foot
	for one in high:
		# At the end of the map there is no ground in front, and so no height.
		_fades.append(one if one >= MapShape.STRICT else _down)
	_space = spacing
	_round = line[0].is_equal_approx(line[-1])
	_dice.seed = hash([chance, line[0].snappedf(0.01), roundi(top * 100.0)])
	_noise = FastNoiseLite.new()
	_noise.seed = chance + 31
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_noise.frequency = 1.0
	_at.append(0.0)
	for i in range(1, line.size()):
		_at.append(_at[-1] + line[i - 1].distance_to(line[i]))
	for ends: Array[Vector2] in climbs:
		_climbs.append(_stretch(ends[0], ends[1]) if ends.size() == 2 else Vector2(INF, INF))
	_straighten()
	# A sharp corner goes straight down too.
	for i in range(1, _line.size() - 1):
		if absf((_line[i] - _line[i - 1]).angle_to(_line[i + 1] - _line[i])) > SHARP and not fixed.has(i):
			fixed.append(i)
	var ribs := _find_ribs(fixed)
	_place_corners(ribs, fixed)
	_divide()


## A climb goes straight in all over, its sides too, so that it is as wide further down.
func _straighten() -> void:
	for its in _climbs:
		if its.x == INF:
			continue
		var way := _edge(fposmod(its.x, _at[-1])).direction_to(_edge(fposmod(its.y, _at[-1])))
		for i in _at.size():
			for turn: float in [0.0, _at[-1]] if _round else [0.0]:
				if _at[i] + turn > its.x - SIDE - 0.05 and _at[i] + turn < its.y + SIDE + 0.05:
					var into := way.orthogonal()
					_ins[i] = into if into.dot(_ins[i]) > 0.0 else -into


## --- the slabs ----------------------------------------------------------------------------------

## The points of the edge where slabs begin and end.
func _find_ribs(fixed: PackedInt32Array) -> PackedInt32Array:
	var must := {0: true, _line.size() - 1: true}
	for i in fixed:
		must[i] = true
	var ribs := PackedInt32Array([0])
	var wide := _wide(0.0)
	for i in range(1, _line.size()):
		if must.has(i):
			# Not a slab as thin as a hair just before it.
			if ribs.size() > 1 and not must.has(ribs[-1]) and _at[i] - _at[ribs[-1]] < SLAB.x * 0.6:
				ribs.remove_at(ribs.size() - 1)
			ribs.append(i)
		elif _at[i] - _at[ribs[-1]] >= wide or (_at[i] - _at[ribs[-1]] >= _space * 1.8 and _bends(ribs[-1], i + 1)):
			ribs.append(i)
		else:
			continue
		wide = _wide(_at[i])
	return ribs


## How large the next slab is to be.
func _wide(x: float) -> float:
	return _dice.randf_range(SLAB.x, SLAB.y) * _scale_at(x)


func _scale_at(x: float) -> float:
	return clampf(remap(_along(_high, x), 8.0, 28.0, 1.0, LARGER), 1.0, LARGER)


func _bends(from: int, to: int) -> bool:
	if maxf(_deep[from], _deep[to]) <= 0.0:
		return false
	for i in range(from + 1, to):
		if _line[i].distance_to(Geometry2D.get_closest_point_to_segment(_line[i], _line[from], _line[to])) > maxf(BEND, minf(_deep[from], _deep[to]) * BEND_SHARE):
			return true
	return false


func _place_corners(ribs: PackedInt32Array, fixed: PackedInt32Array) -> void:
	var straight := {0: true, _line.size() - 1: true}
	for i in fixed:
		straight[i] = true
	var edges := PackedFloat32Array()
	for i: int in straight:
		edges.append(_at[i])
	var first_rows := PackedFloat32Array()
	var middle := PackedVector2Array()
	for n in ribs.size():
		var i := ribs[n]
		_add_corner(Vector2(_at[i], 0.0), i)
		_add_corner(Vector2(_at[i], _down), i)
		var rows := PackedFloat32Array()
		if straight.has(i):
			# Close enough that the line between them is a line between slabs.
			if i == _line.size() - 1 and _round:
				rows = first_rows
			else:
				var by_climb := _to_climb(_at[i]) < SIDE + 0.05
				var many := maxi(ceili(_down / (CLIMB_ROW if by_climb else 2.8)), 1)
				for k in range(1, many):
					# Not the same on both sides of a climb, or there would be lines straight across it.
					rows.append(_down * (k + (_off_row(_at[i], k) if by_climb else 0.0)) / many)
			if i == 0:
				first_rows = rows
			for row in rows:
				_add_corner(Vector2(_at[i], row), i)
			continue
		var y := _dice.randf_range(LEDGE.x, LEDGE.y)
		while y < _down - LEDGE.x:
			rows.append(y)
			y += _wide(_at[i])
		for row in rows:
			var to_side := (_at[i] - _at[ribs[n - 1]] if _dice.randf() < 0.5 else _at[i] - _at[ribs[n + 1]]) * -0.35
			middle.append(Vector2(_at[i] + to_side * _dice.randf(), row))
	for p in middle:
		var free := true
		for x in edges:
			free = free and absf(p.x - x) > APART
		for q in _spots:
			free = free and p.distance_to(q) > APART * _scale_at(p.x)
		if free:
			_add_corner(p, -1)
	if _round:
		# The end is the beginning.
		for n in _spots.size():
			if is_equal_approx(_spots[n].x, _at[-1]):
				for k in _spots.size():
					if _spots[k].x == 0.0 and is_equal_approx(_spots[k].y, _spots[n].y):
						_places[n] = _places[k]


## The same for a side of a climb and its rim.
func _off_row(x: float, row: int) -> float:
	for its in _climbs:
		for turn: float in [-_at[-1], 0.0, _at[-1]] if _round else [0.0]:
			for n in 2:
				if absf(x + turn - its[n]) < SIDE + 0.05:
					return _noise.get_noise_2d(row * 7.3, n * 50.0 + 20.0) * 0.25
	return 0.0


func _add_corner(p: Vector2, i: int) -> void:
	_spots.append(p)
	_places.append(_bent(p, _depth_at(p)))


## How far in a corner of the slabs lies.
func _depth_at(p: Vector2) -> float:
	var deep := _along(_deep, p.x)
	if deep <= 0.0 or p.y <= 0.0:
		return 0.0
	var high := maxf(_along(_high, p.x), 1.0)
	var down := p.y / high
	# In under the edge, deepest near the middle, and out again to the ground.
	var share := lerpf(0.0, 1.0, smoothstep(0.0, 0.4, down)) * lerpf(1.0, 0.25, smoothstep(0.5, 1.0, down))
	# One even sweep at a climb, so that the recess has the same depth all the way up. The rock gets
	# rough little by little beside it.
	var calm := deep * share * CALM
	var rough := smoothstep(SIDE + 0.05, TO_CLIMB, _to_climb(p.x))
	if rough <= 0.0:
		return minf(calm, p.y * STEEPEST)
	var on := _edge(p.x)
	# Whole parts of the wall stand further out than others, and then single slabs do.
	var part := clampf(0.5 + _noise.get_noise_2d(on.x / 14.0, on.y / 14.0) * 1.4, 0.0, 1.0)
	var slab := _noise.get_noise_3d(on.x / 7.0, p.y / 9.0 + 40.0, on.y / 7.0) * 0.9 + _dice.randf_range(-0.18, 0.18)
	var wild := deep * clampf(share * lerpf(0.25, 1.0, part) + slab * minf(down * 4.0, 1.0) * 0.75, 0.0, 1.0)
	return minf(lerpf(calm, wild, rough), p.y * STEEPEST)


## --- places -------------------------------------------------------------------------------------

func _find(x: float) -> int:
	return clampi(_at.bsearch(x, false) - 1, 0, _at.size() - 2)


func _along(values: PackedFloat32Array, x: float) -> float:
	var i := _find(x)
	return lerpf(values[i], values[i + 1], clampf((x - _at[i]) / maxf(_at[i + 1] - _at[i], 0.0001), 0.0, 1.0))


func _edge(x: float) -> Vector2:
	var i := _find(x)
	return _line[i].lerp(_line[i + 1], clampf((x - _at[i]) / maxf(_at[i + 1] - _at[i], 0.0001), 0.0, 1.0))


## A place on the wall as it bends along the edge, so far in.
func _bent(p: Vector2, deep: float) -> Vector3:
	var i := _find(p.x)
	var share := clampf((p.x - _at[i]) / maxf(_at[i + 1] - _at[i], 0.0001), 0.0, 1.0)
	var on := _line[i].lerp(_line[i + 1], share) + _ins[i].lerp(_ins[i + 1], share) * deep
	return Vector3(on.x, _height(p), on.y)


func _height(p: Vector2) -> float:
	return _top - p.y + _along(_lifts, p.x) * (1.0 - clampf(p.y / _along(_fades, p.x), 0.0, 1.0))


## --- the triangles ------------------------------------------------------------------------------

func _divide() -> void:
	var joined := Geometry2D.triangulate_delaunay(_spots)
	# Again with less at the corners of faces that came out too flat, if there are any.
	for turn in 3:
		corners.clear()
		along.clear()
		tones.clear()
		depths = MapHeightField.new()
		_too_flat.clear()
		for i in range(0, joined.size(), 3):
			_divide_slab(joined[i], joined[i + 1], joined[i + 2])
		if _too_flat.is_empty():
			return
		_gentler.merge(_too_flat)


## The points between two corners of slabs, the same ones for both sides.
func _side(a: int, b: int) -> PackedVector2Array:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if not _sides.has(key):
		var from := _spots[key.x]
		var to := _spots[key.y]
		var points := PackedVector2Array()
		if from.y == 0.0 and to.y == 0.0:
			# The edge itself.
			var low := minf(from.x, to.x)
			var high := maxf(from.x, to.x)
			for x in _at:
				if x > low + 0.001 and x < high - 0.001:
					points.append(Vector2(x, 0.0))
			if from.x > to.x:
				points.reverse()
		else:
			var fine := JAG_STEP if is_equal_approx(from.x, to.x) and _to_climb(from.x) < SIDE + 0.05 else _space
			var many := maxi(roundi(from.distance_to(to) / fine), 1)
			for k in range(1, many):
				points.append(from.lerp(to, float(k) / many))
		_sides[key] = points
	var found: PackedVector2Array = _sides[key].duplicate()
	if a > b:
		found.reverse()
	return found


func _divide_slab(a: int, b: int, c: int) -> void:
	var whole := absf((_spots[b] - _spots[a]).cross(_spots[c] - _spots[a])) / 2.0
	if whole < 0.001:
		return
	var points := PackedVector2Array()
	for pair: Vector2i in [Vector2i(a, b), Vector2i(b, c), Vector2i(c, a)]:
		points.append(_spots[pair.x])
		points.append_array(_side(pair.x, pair.y))
	var border := points.duplicate()
	var closed := points + PackedVector2Array([points[0]])
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	var row := 0
	var y := box.position.y + _space * 0.4
	while y < box.end.y:
		var x := box.position.x + (_space / 2.0 if row % 2 else 0.0)
		while x < box.end.x:
			var p := Vector2(x, y) + Vector2(sin(points.size() * 12.9), cos(points.size() * 7.7)) * 0.01
			p += Vector2(_chance_at(p), _chance_at(p + Vector2(31.0, 7.0))) * _space * 0.26
			if Geometry2D.is_point_in_polygon(p, border) and MapFill._to_line(p, closed) > _space * 0.42:
				points.append(p)
			x += _space
		y += _space * 0.866
		row += 1
	var three := Geometry2D.triangulate_delaunay(points)
	var sum := 0.0
	for i in range(0, three.size(), 3):
		sum += absf((points[three[i + 1]] - points[three[i]]).cross(points[three[i + 2]] - points[three[i]])) / 2.0
	if absf(sum - whole) > whole * 0.002:
		# All round from the middle, which always works.
		points = border.duplicate()
		points.append((_spots[a] + _spots[b] + _spots[c]) / 3.0)
		three = PackedInt32Array()
		for i in border.size():
			three.append_array([i, (i + 1) % border.size(), border.size()])
	var places := PackedVector3Array()
	for p in points:
		places.append(_place(p, a, b, c))
	var tone := 1.0 + TONE * (float(hash([_spots[a].snappedf(0.1), _spots[b].snappedf(0.1), _spots[c].snappedf(0.1)]) % 1000) / 500.0 - 1.0)
	var deepest := maxf(_along(_deep, (_spots[a].x + _spots[b].x + _spots[c].x) / 3.0), 0.5)
	var center := (_spots[a] + _spots[b] + _spots[c]) / 3.0
	var on_climb := climb_at(center.x) >= 0
	if on_climb:
		tone = lerpf(1.0, tone, 0.5)
	elif _to_climb(center.x) < SIDE:
		tone *= SIDE_TONE
	tone -= DEEP_TONE * clampf((_own_depth(a) + _own_depth(b) + _own_depth(c)) / 3.0 / deepest, 0.0, 1.0)
	for i in range(0, three.size(), 3):
		var p := points[three[i]]
		var q := points[three[i + 1]]
		var r := points[three[i + 2]]
		if absf((q - p).cross(r - p)) < 0.0001:
			continue
		var middle := (p + q + r) / 3.0
		var shade := _chance_at(middle) * FACET_TONE * (CLIMB_TONE if on_climb else 1.0) - _facet(middle) * 0.25
		tones.append(tone * (1.0 + shade * _calm_by_height(middle.x)))
		for k in 3:
			corners.append(_jagged(places[three[i + k]], points[three[i + k]]))
			along.append(points[three[i + k]].x)
		var first := corners.size() - 3
		if absf((corners[first + 1] - corners[first]).cross(corners[first + 2] - corners[first]).normalized().y) > FLATTEST:
			for k in 3:
				_too_flat[points[three[i + k]]] = true
		depths.add(_rolled(p, places[three[i]]), _rolled(q, places[three[i + 1]]), _rolled(r, places[three[i + 2]]))


## How far a place on the wall is moved along with the notches of the edge.
func _shift_at(p: Vector2) -> Vector2:
	var i := _find(p.x)
	var its := _shifts[i].lerp(_shifts[i + 1], clampf((p.x - _at[i]) / maxf(_at[i + 1] - _at[i], 0.0001), 0.0, 1.0))
	return its * lerpf(1.0, NOTCH_LEFT, smoothstep(NOTCH_DOWN.x, NOTCH_DOWN.y, p.y))


## A number from -1 to 1 that is always the same at a place.
func _chance_at(p: Vector2) -> float:
	var on := _edge(p.x)
	return float(hash(Vector3i(roundi(on.x * 50.0), roundi(p.y * 50.0), roundi(on.y * 50.0) + _noise.seed + (77 if p.x > _at[-1] else 0))) % 2001) / 1000.0 - 1.0


func _calm_by_height(x: float) -> float:
	return clampf(remap(_along(_high, x), 8.0, 28.0, 1.0, FACET_CALM), FACET_CALM, 1.0)


## How much further in the rock lies at a place than its slab does, or less.
func _facet(p: Vector2) -> float:
	var share := 0.0 if _gentler.has(p) else smoothstep(0.0, FROM_EDGE, p.y) * smoothstep(0.0, 0.3, _along(_deep, p.x))
	if share <= 0.0:
		return 0.0
	var to_climb := _to_climb(p.x)
	if to_climb <= 0.0:
		share *= CLIMB_FACET
	else:
		# Its sides stay narrow and even.
		share *= smoothstep(SIDE, SIDE + 1.2, to_climb)
	var on := _edge(p.x)
	var by := _noise.get_noise_3d(on.x / 3.4, p.y / 6.0 + 90.0, on.y / 3.4) * 0.7 + _noise.get_noise_3d(on.x / 1.3, p.y / 1.5 + 200.0, on.y / 1.3) * 0.5
	return clampf(by, -1.0, 1.0) * FACET * share * _calm_by_height(p.x)


## Moves what is near the side of a climb along the wall, so that its outline is as rough as where
## rock has fallen off. It is widest at the top, so nothing hangs over the climb.
func _jagged(at: Vector3, p: Vector2) -> Vector3:
	var shift := _shift_at(p)
	at += Vector3(shift.x, 0.0, shift.y)
	if _gentler.has(p):
		return at
	for its in _climbs:
		if its.x == INF:
			continue
		for turn: float in [-_at[-1], 0.0, _at[-1]] if _round else [0.0]:
			var x := p.x + turn
			if x < its.x - SIDE - JAG_SOFT or x > its.y + SIDE + JAG_SOFT:
				continue
			var high := minf(_along(_high, p.x), _down)
			var share := smoothstep(0.0, JAG_FROM, p.y) * smoothstep(0.0, JAG_FROM, high - p.y)
			var way := _edge(fposmod(its.x, _at[-1])).direction_to(_edge(fposmod(its.y, _at[-1])))
			# The side and its rim move together, and less and less of what is on either hand.
			var by := 0.0
			for side: float in [1.0, -1.0]:
				var off := (x - its.x) * side if side > 0.0 else its.y - x
				var near := smoothstep(JAG_SOFT, 0.0, off if off > 0.0 else maxf(-off - SIDE, 0.0))
				var from := its.x if side > 0.0 else its.y
				by += side * near * clampf(0.5 + _noise.get_noise_2d(p.y / 1.9, from * 3.0 + 500.0) * 0.75 + _noise.get_noise_2d(p.y / 0.8, from * 3.0 + 900.0) * 0.3, 0.0, 1.0)
			return at + Vector3(way.x, 0.0, way.y) * by * JAG * share
	return at


## Whether a place inside the outline is in the rock at the height `y`, and not in under its edge.
func covers(on: Vector2, y: float, but: float) -> bool:
	var x := _nearest_on(_line, on).x
	var down := _down_at(x, y)
	on -= _shift_at(Vector2(x, down))
	var its := _nearest_on(_line, on)
	return Geometry2D.is_point_in_polygon(on, _outline) and its.y > maxf(depths.at(its.x, _down_at(its.x, y)), 0.0) + but


func _down_at(x: float, y: float) -> float:
	var lift := _along(_lifts, x)
	var high := _along(_fades, x)
	var down := (_top + lift - y) / (1.0 + lift / high)
	return down if down < high else _top - y


## How far along the edge the place on it nearest to `on` is (X), and how far away (Y).
func nearest(on: Vector2) -> Vector2:
	return _nearest_on(_edge_line, on)


func _nearest_on(line: PackedVector2Array, on: Vector2) -> Vector2:
	var best := INF
	var x := 0.0
	for i in line.size() - 1:
		var p := Geometry2D.get_closest_point_to_segment(on, line[i], line[i + 1])
		if p.distance_squared_to(on) < best:
			best = p.distance_squared_to(on)
			x = lerpf(_at[i], _at[i + 1], line[i].distance_to(p) / maxf(line[i].distance_to(line[i + 1]), 0.0001))
	return Vector2(x, sqrt(best))


## The place on the wall so far along the edge and so far below it, `out` metres in front of the rock.
func on_wall(x: float, down: float, out := 0.0) -> Vector3:
	var p := Vector2(clampf(x, 0.0, _at[-1]), clampf(down, 0.0, _down))
	return _jagged(_bent(p, maxf(depths.at(p.x, p.y), -FACET_OUT) - out), p)


## The way in from the edge.
func inwards(x: float) -> Vector2:
	var i := _find(x)
	return _ins[i].lerp(_ins[i + 1], clampf((x - _at[i]) / maxf(_at[i + 1] - _at[i], 0.0001), 0.0, 1.0)).normalized()


## Finds from where to where along the edge a climb goes, or nothing.
func _stretch(from: Vector2, to: Vector2) -> Vector2:
	var a := INF
	var b := INF
	for i in _line.size():
		if _line[i].distance_to(from) < 0.01:
			a = minf(a, _at[i])
		if _line[i].distance_to(to) < 0.01:
			b = minf(b, _at[i])
	if a == INF or b == INF:
		return Vector2(INF, INF)
	if absf(a - b) > _at[-1] / 2.0 and _round:
		# Past the place where the wall begins and ends.
		if a > b:
			b += _at[-1]
		else:
			a += _at[-1]
	return Vector2(minf(a, b), maxf(a, b))


## Which climb is at a place along the edge, or -1. `beside` also counts so much to its sides.
func climb_at(x: float, beside := 0.0) -> int:
	for n in _climbs.size():
		for turn: float in [0.0, _at[-1]] if _round else [0.0]:
			if x + turn > _climbs[n].x - beside and x + turn < _climbs[n].y + beside:
				return n
	return -1


## Metres along the edge to the nearest climb.
func _to_climb(x: float) -> float:
	var best := INF
	for its in _climbs:
		for turn: float in [-_at[-1], 0.0, _at[-1]] if _round else [0.0]:
			best = minf(best, maxf(its.x - x - turn, x + turn - its.y))
	return maxf(best, 0.0)


func _rolled(p: Vector2, at: Vector3) -> Vector3:
	var on := Vector2(at.x, at.z)
	var i := _find(p.x)
	var far := INF
	for k in range(maxi(i - 3, 0), mini(i + 4, _line.size() - 1)):
		far = minf(far, on.distance_to(Geometry2D.get_closest_point_to_segment(on, _line[k], _line[k + 1])))
	return Vector3(p.x, far if Geometry2D.is_point_in_polygon(on, _outline) else -far, p.y)


## A place on a slab: flat between its three corners, but for the edge it hangs from.
func _place(p: Vector2, a: int, b: int, c: int) -> Vector3:
	var ab := _spots[b] - _spots[a]
	var ac := _spots[c] - _spots[a]
	var ap := p - _spots[a]
	var area := ab.cross(ac)
	var v := ap.cross(ac) / area
	var w := ab.cross(ap) / area
	var deep := _own_depth(a) * (1.0 - v - w) + _own_depth(b) * v + _own_depth(c) * w
	var bent := _bent(p, deep)
	var rough := _bent(p, maxf(deep + _facet(p), -FACET_OUT)) - bent
	var share := smoothstep(0.0, FLAT, p.y) * smoothstep(0.0, 0.2, _along(_deep, p.x))
	if share <= 0.0:
		return bent + rough
	var flat := _places[a] * (1.0 - v - w) + _places[b] * v + _places[c] * w
	var found := bent.lerp(flat, share)
	found.y = bent.y
	# In a hollow bend a slab may stand out a little below the edge, but no more than that.
	var on := Vector2(found.x, found.z)
	return (found if Geometry2D.is_point_in_polygon(on, _outline) or on.distance_to(Vector2(bent.x, bent.z)) - deep < OUT else bent) + rough


func _own_depth(i: int) -> float:
	return Vector2(_places[i].x, _places[i].z).distance_to(_edge(_spots[i].x))
