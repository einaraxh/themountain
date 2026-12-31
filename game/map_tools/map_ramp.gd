@tool
class_name MapRamp
extends Node3D
## A ramp that is part of a platform's outline, never something leaning against it. Put it
## under a MapPlatform with two markers, Lower and Upper. Each is the loose end of a mark drawn
## straight from the edge: how far it is from the edge is how wide the ramp is there, and the
## side it is on says which way the ramp goes.
##
## Lower inside the outline: the whole ramp is cut out of the rock, with a bite in front of it
## to walk in by. Lower outside: it begins beside the rock and slides into it on the way up.
##
## `t` goes from 0 at Lower to 1 at Upper along the edge. The height grows evenly with it, and
## so do both sides of the ramp glide from one mark to the other.

const STEEPEST := 20.0
## How far beyond Lower the bite reaches, in widths of the ramp.
const BITE := 1.4
## The bite goes a little deeper than the ground in front of it, so the two never flicker.
const UNDER := 0.05
const BESIDE := 0.5

## Round the platform the other way.
@export var long_way := false

## One cut across the ramp: "outer" and "inner" are places in the platform's outline, "height"
## is above the map's zero, "t" is below 0 in the bite.
var cuts: Array[Dictionary] = []
var angle := 0.0
var carved_in := false
var folded := false


func mark(title: NodePath) -> Vector2:
	var spot := transform * (get_node(title) as Node3D).position
	return Vector2(spot.x, spot.y)


func lower_place(outline: PackedVector2Array) -> Vector2:
	var walk := OutlineWalk.new(outline)
	return walk.at(walk.nearest(mark(^"Lower")))


## Works out the ramp from the outline, the height of the ground at its foot and the top.
func plan(outline: PackedVector2Array, low: float, top: float, fine := false) -> void:
	# A new list: others may still hold on to the old one.
	cuts = []
	folded = false
	var walk := OutlineWalk.new(outline)
	var lower := mark(^"Lower")
	var upper := mark(^"Upper")
	var from := walk.nearest(lower)
	var to := walk.nearest(upper)
	if fine:
		# From point to point, so that it shares them all with the platform.
		from = walk.nearest_corner(from)
		to = walk.nearest_corner(to)
	var ahead := fposmod(to - from, walk.length)
	var way := 1.0 if (ahead <= walk.length / 2.0) != long_way else -1.0
	var far := ahead if way > 0.0 else walk.length - ahead
	var wide_low := walk.at(from).distance_to(lower)
	var wide_high := walk.at(walk.nearest(upper)).distance_to(upper)
	carved_in = Geometry2D.is_point_in_polygon(lower, outline)
	angle = rad_to_deg(atan2(top - low, far))
	if far < 1.0 or wide_low < 0.5 or wide_high < 0.5:
		return
	var soft := maxf(wide_low, wide_high)
	# A fine outline has points enough of its own.
	var step := INF if fine else 0.5
	if carved_in:
		# Keep the approach full width before tapering into the cliff.
		var reach := BITE * wide_low + MapRules.RAMP_FRONT
		if fine:
			reach = absf(wrapf(walk.nearest_corner(from - way * reach) - from, -walk.length / 2.0, walk.length / 2.0))
		for place in walk.places(from - way * reach, from - way * 0.1, step):
			var share := 1.0 - maxf(absf(place - from) - MapRules.RAMP_FRONT, 0.0) / maxf(reach - MapRules.RAMP_FRONT, 0.01)
			_cut(walk, place, soft, 0.0, wide_low * sin(share * PI / 2.0), low - UNDER, -absf(place - from) / reach)
	for place in walk.places(from, from + way * far, step):
		var t := absf(place - from) / far
		var outer := lerpf(0.0 if carved_in else -wide_low, 0.0, t)
		var inner := lerpf(wide_low if carved_in else 0.0, wide_high, t)
		_cut(walk, place, soft, outer, inner, lerpf(low, top, t), t)
	for i in range(1, cuts.size()):
		var along := walk.at(cuts[i].place) - walk.at(cuts[i - 1].place)
		for side: String in ["outer", "inner"]:
			if (cuts[i][side] - cuts[i - 1][side]).dot(along) < 0.0:
				folded = true


## `outer` and `inner` are metres into the rock from the edge.
func _cut(walk: OutlineWalk, place: float, soft: float, outer: float, inner: float, height: float, t: float) -> void:
	var on := walk.at(place)
	var out := walk.outwards(place, soft)
	cuts.append({"place": place, "t": t, "height": height, "out": out, "outer": on - out * outer, "inner": on - out * inner})


## The rock the ramp needs outside the outline, up to the platform's top. Null if none.
func rock(foot: float, top: float) -> ArrayMesh:
	if carved_in or cuts.is_empty():
		return null
	var rows := []
	for cut in cuts:
		# A little into the platform, to grow together with it.
		rows.append([cut.outer, cut.inner - cut.out * BESIDE, 0.0, top - foot])
	return _solid(rows)


## What is taken away again: everything above the ramp.
func air(foot: float, top: float) -> ArrayMesh:
	if cuts.is_empty():
		return null
	var rows := []
	for cut in cuts:
		rows.append([cut.outer + cut.out * BESIDE, cut.inner, cut.height - foot, top - foot + 1.0])
	if not carved_in:
		# From just before the ramp, so that nothing is left standing at its foot.
		var before: Vector2 = (cuts[0].outer - cuts[1].outer).normalized() * 0.3
		rows.push_front([rows[0][0] + before, rows[0][1] + before, rows[0][2], rows[0][3]])
	return _solid(rows)


## The ground it takes from the platform's top, a little more on the outside.
func footprint() -> PackedVector2Array:
	var line := PackedVector2Array()
	for cut in cuts:
		line.append(cut.outer + cut.out * BESIDE)
	for i in range(cuts.size() - 1, -1, -1):
		line.append(cuts[i].inner)
	return line


## The ramp itself seen from above, from `since` on: -INF takes the bite along.
func exact_footprint(since := 0.0) -> PackedVector2Array:
	var line := PackedVector2Array()
	for cut in cuts:
		if cut.t >= since:
			line.append(cut.outer)
	for i in range(cuts.size() - 1, -1, -1):
		if cuts[i].t >= since and line[-1].distance_to(cuts[i].inner) > 0.01:
			line.append(cuts[i].inner)
	return line


## The height of the ramp at a place in the outline, or -INF beside it.
func height_at(p: Vector2) -> float:
	return height_on(cuts, p)


static func height_on(some: Array[Dictionary], p: Vector2) -> float:
	for i in range(1, some.size()):
		var a := some[i - 1]
		var b := some[i]
		if Geometry2D.is_point_in_polygon(p, PackedVector2Array([a.outer, a.inner, b.inner, b.outer])):
			var off_a := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a.outer, a.inner))
			var off_b := p.distance_to(Geometry2D.get_closest_point_to_segment(p, b.outer, b.inner))
			return lerpf(a.height, b.height, off_a / maxf(off_a + off_b, 0.0001))
	return -INF


## A closed body along rows of [outer, inner, from, to], lying down like the platform.
static func _solid(rows: Array) -> ArrayMesh:
	var faces := PackedVector3Array()
	var ring := func(row: Array) -> Array[Vector3]:
		return [Vector3(row[0].x, row[0].y, -row[2]), Vector3(row[1].x, row[1].y, -row[2]), Vector3(row[1].x, row[1].y, -row[3]), Vector3(row[0].x, row[0].y, -row[3])]
	for i in range(1, rows.size()):
		var a: Array[Vector3] = ring.call(rows[i - 1])
		var b: Array[Vector3] = ring.call(rows[i])
		for k in 4:
			var n := (k + 1) % 4
			faces.append_array([a[k], b[k], b[n], a[k], b[n], a[n]])
	var first: Array[Vector3] = ring.call(rows[0])
	var last: Array[Vector3] = ring.call(rows[-1])
	faces.append_array([first[0], first[1], first[2], first[0], first[2], first[3]])
	faces.append_array([last[0], last[2], last[1], last[0], last[3], last[2]])
	var volume := 0.0
	for i in range(0, faces.size(), 3):
		volume += faces[i].dot(faces[i + 1].cross(faces[i + 2]))
	# Godot wants the front of a face clockwise.
	if volume > 0.0:
		for i in range(0, faces.size(), 3):
			var kept := faces[i]
			faces[i] = faces[i + 1]
			faces[i + 1] = kept
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _get_configuration_warnings() -> PackedStringArray:
	if not get_parent() is MapPlatform:
		return ["A ramp belongs under the platform it is carved from."]
	if not has_node(^"Lower") or not has_node(^"Upper"):
		return ["It needs two Marker3D: Lower and Upper."]
	var found := PackedStringArray()
	if cuts.is_empty():
		found.append("The marks are too close to each other or to the edge.")
	elif angle > STEEPEST:
		found.append("%d degrees is steep. Move Lower and Upper further apart." % roundi(angle))
	if folded:
		found.append("It folds over itself where the edge bends. Make it narrower, or the bend wider.")
	return found
