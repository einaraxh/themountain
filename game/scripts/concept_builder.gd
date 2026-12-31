@tool
class_name ConceptBuilder
extends FacetBuilder
## Shapes for the act 1 concept: cut stone with a few large faces, timber with cut
## corners, logs, wheels. Every face has one even tone, so that a piece is read by its
## outline and its planes. What is built is placed by `frame`, so a structure can be
## told in its own measures, with its foot at the origin.

const UP := Vector3.UP

## Where the next pieces go.
var frame := Transform3D.IDENTITY
## Faces that point up more than this get the top colour.
var top_from := 0.7
## How much the tone differs from face to face.
var wobble := 0.05
## Darker towards the foot: from this height (x) up to this one (y), by so much (z).
var grounded := Vector3.ZERO

var _tone := 0.0


func paint(color: Color, top := Color(0, 0, 0, 0)) -> void:
	side_color = color
	top_color = top if top.a > 0.0 else color


func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	_tri(a, b, c, outward, _rng.randf_range(1.0 - wobble, 1.0 + wobble) if _tone == 0.0 else _tone)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	var before := _tone
	if before == 0.0:
		_tone = _rng.randf_range(1.0 - wobble, 1.0 + wobble)
	tri(a, b, c, outward)
	tri(a, c, d, outward)
	_tone = before


func _tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, tone: float) -> void:
	a = frame * a
	b = frame * b
	c = frame * c
	outward = frame.basis * outward
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-8:
		return
	if n.dot(outward) < 0.0:
		n = -n
		var swap := b
		b = c
		c = swap
	n = n.normalized()
	var color := (top_color if n.y > top_from else side_color) * tone
	for v: Vector3 in [a, b, c]:
		var here := color
		if grounded.z > 0.0:
			here = color * (1.0 - grounded.z * (1.0 - smoothstep(grounded.x, grounded.y, v.y)))
		here.a = 1.0
		_verts.append(v)
		_normals.append(n)
		_colors.append(here)


## A flat face with any number of corners, in order round it.
func flat(points: PackedVector3Array, outward: Vector3) -> void:
	_tone = _rng.randf_range(1.0 - wobble, 1.0 + wobble)
	for i in range(1, points.size() - 1):
		tri(points[0], points[i], points[i + 1], outward)
	_tone = 0.0


## The body that is left when everything outside the planes is cut away.
func solid(planes: Array[Plane], placed := Transform3D.IDENTITY) -> void:
	var points := Geometry3D.compute_convex_mesh_points(planes)
	for plane in planes:
		var on_it: Array[Vector3] = []
		for p in points:
			if absf(plane.distance_to(p)) < 0.004 and not on_it.any(func(q: Vector3) -> bool: return q.distance_to(p) < 0.004):
				on_it.append(p)
		if on_it.size() < 3:
			continue
		var middle := Vector3.ZERO
		for p in on_it:
			middle += p / on_it.size()
		var x := (on_it[0] - middle).normalized()
		var y := plane.normal.cross(x)
		on_it.sort_custom(func(p: Vector3, q: Vector3) -> bool: return atan2((p - middle).dot(y), (p - middle).dot(x)) < atan2((q - middle).dot(y), (q - middle).dot(x)))
		var face := PackedVector3Array()
		for p in on_it:
			face.append(placed * p)
		flat(face, placed.basis * plane.normal)


## A loose stone, or anything lumpy, as if cut with a few strokes. `size` is half its
## measures.
func stone(middle: Vector3, size: Vector3, cuts := 9) -> void:
	var planes: Array[Plane] = [Plane(Vector3.DOWN, 0.8)]
	for i in cuts:
		var y := 1.0 - 1.7 * (i + 0.5) / cuts
		var turn := i * 2.4 + _rng.randf_range(-0.4, 0.4)
		var n := Vector3(cos(turn) * sqrt(1.0 - y * y), y + _rng.randf_range(-0.12, 0.12), sin(turn) * sqrt(1.0 - y * y)).normalized()
		planes.append(Plane(n, _rng.randf_range(0.72, 0.95)))
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		planes.append(Plane(n, 1.05))
	solid(planes, Transform3D(Basis(UP, _rng.randf() * TAU).scaled_local(size), middle))


## A tall split of rock. `at` is the foot of its front, `out` the way it faces.
func slab(at: Vector3, out: Vector3, wide: float, tall: float, deep: float, lean := 0.07) -> void:
	var along := UP.cross(out)
	var brow := at + UP * tall
	var planes: Array[Plane] = []
	var put := func(n: Vector3, through: Vector3) -> void: planes.append(Plane(n.normalized(), through))
	put.call(out.rotated(UP, _rng.randf_range(-0.26, 0.26)) + UP * lean, brow)
	for side: float in [-1.0, 1.0]:
		put.call(out.rotated(UP, side * _rng.randf_range(0.6, 1.0)) + UP * lean, brow + along * side * wide * _rng.randf_range(0.14, 0.38))
		put.call(along * side + UP * 0.03, brow + along * side * wide * 0.5)
	put.call(-out, at - out * deep)
	put.call(UP + out * _rng.randf_range(0.0, 0.28) + along * _rng.randf_range(-0.22, 0.22), brow)
	# A corner broken off at the top, and one long slanting break further down.
	if _rng.randf() < 0.55:
		var side := signf(_rng.randf() - 0.5)
		put.call(UP + along * side * _rng.randf_range(0.7, 1.4) + out * 0.5, brow + along * side * wide * _rng.randf_range(0.05, 0.3))
	if _rng.randf() < 0.6:
		var side := signf(_rng.randf() - 0.5)
		put.call(out + along * side * _rng.randf_range(0.25, 0.6) + UP * _rng.randf_range(0.12, 0.3), at + UP * tall * _rng.randf_range(0.45, 0.8) + out * lean * tall * 0.3)
	put.call(Vector3.DOWN, at - UP * 1.5)
	solid(planes)


## A bar with this cross-section from a to b, `narrow` times as thick at b.
func bar(a: Vector3, b: Vector3, section: PackedVector2Array, narrow := 1.0, grain := Color(0, 0, 0, 0)) -> void:
	var way := (b - a).normalized()
	var turned := Basis.looking_at(b - a, UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var from := PackedVector3Array()
	var to := PackedVector3Array()
	for p in section:
		from.append(a + turned * Vector3(p.x, p.y, 0))
		to.append(b + turned * Vector3(p.x, p.y, 0) * narrow)
	for i in section.size():
		var next := (i + 1) % section.size()
		quad(from[i], from[next], to[next], to[i], from[i] + from[next] - a * 2.0)
	var before := [side_color, top_color]
	if grain.a > 0.0:
		paint(grain)
	flat(from, -way)
	flat(to, way)
	side_color = before[0]
	top_color = before[1]


## Squared timber with its corners taken off.
func timber(a: Vector3, b: Vector3, wide: float, thick := 0.0, narrow := 1.0) -> void:
	var x := wide / 2.0
	var y := (thick if thick > 0.0 else wide) / 2.0
	var c := minf(x, y) * 0.3
	bar(a, b, PackedVector2Array([Vector2(-x + c, -y), Vector2(x - c, -y), Vector2(x, -y + c), Vector2(x, y - c), Vector2(x - c, y), Vector2(-x + c, y), Vector2(-x, y - c), Vector2(-x, -y + c)]), narrow, side_color.lightened(0.14))


func round_log(a: Vector3, b: Vector3, thick: float, narrow := 1.0, sides := 7, grain := Color(0.78, 0.62, 0.40)) -> void:
	var section := PackedVector2Array()
	var turn := _rng.randf()
	for i in sides:
		section.append(Vector2.from_angle(turn + TAU * i / sides) * thick / 2.0)
	bar(a, b, section, narrow, grain)


func plank(a: Vector3, b: Vector3, wide: float, thick := 0.09) -> void:
	bar(a, b, PackedVector2Array([Vector2(-wide / 2, -thick), Vector2(wide / 2, -thick), Vector2(wide / 2, 0), Vector2(-wide / 2, 0)]))


## A row of planks lying across the way from a to b, no two quite alike.
func deck(a: Vector3, b: Vector3, wide: float, board := 0.42, gone := 0.0) -> void:
	var way := (b - a).normalized()
	var side := way.cross(UP).normalized()
	var count := maxi(roundi(a.distance_to(b) / board), 1)
	var before := side_color
	for i in count:
		if _rng.randf() < gone:
			continue
		var middle := a.lerp(b, (i + 0.5) / count) + UP * _rng.randf_range(-0.008, 0.008)
		var half := wide / 2.0 + _rng.randf_range(-0.12, 0.12)
		paint(before * _rng.randf_range(0.88, 1.1))
		# Lying in the slope, so that it is no staircase.
		var up := side.cross(way)
		box(Transform3D(Basis(way, up, side), middle - up * 0.045) * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.012, 0.012)), Vector3.ZERO), Vector3(board * 0.95, 0.09, half * 2.0))
	paint(before)


func rope(a: Vector3, b: Vector3, thick := 0.07, sag := 0.0, pieces := 1) -> void:
	var from := a
	for i in range(1, pieces + 1):
		var t := float(i) / pieces
		var to := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		bar(from, to, PackedVector2Array([Vector2(0, thick), Vector2(thick * 0.87, -thick / 2), Vector2(-thick * 0.87, -thick / 2)]))
		from = to


## A wheel round the X axis of `at`: rim, spokes and hub.
func wheel(at: Transform3D, radius: float, wide: float, thick: float, pieces := 12, spokes := 4) -> void:
	for i in pieces:
		var turned := at * Transform3D(Basis(Vector3.RIGHT, TAU * i / pieces), Vector3.ZERO)
		var half := radius * sin(PI / pieces) * 1.02
		box(turned * Transform3D(Basis.IDENTITY, UP * (radius * cos(PI / pieces) - thick / 2)), Vector3(wide, thick, half * 2.0))
	for i in spokes:
		box(at * Transform3D(Basis(Vector3.RIGHT, PI * i / spokes), Vector3.ZERO), Vector3(wide * 0.6, (radius - thick * 0.6) * 2.0, thick * 0.8))
	box(at, Vector3(wide * 1.7, thick * 1.9, thick * 1.9))
	box(at * Transform3D(Basis(Vector3.RIGHT, PI / 4), Vector3.ZERO), Vector3(wide * 1.6, thick * 1.9, thick * 1.9))


func cog(at: Transform3D, radius: float, wide: float, teeth := 10) -> void:
	wheel(at, radius * 0.84, wide, radius * 0.24, teeth, 3)
	for i in teeth:
		var turned := at * Transform3D(Basis(Vector3.RIGHT, TAU * (i + 0.5) / teeth), Vector3.ZERO)
		box(turned * Transform3D(Basis.IDENTITY, UP * radius * 0.9), Vector3(wide * 0.9, radius * 0.26, radius * 0.24))


## An upright body from rings: each ring is height and radius.
func turned(rings: Array[Vector2], sides: int, middle := Vector3.ZERO) -> void:
	var turn := _rng.randf()
	for k in rings.size() - 1:
		for i in sides:
			var a := Vector3.RIGHT.rotated(UP, turn + TAU * i / sides)
			var b := Vector3.RIGHT.rotated(UP, turn + TAU * (i + 1) / sides)
			var low := UP * rings[k].x + middle
			var high := UP * rings[k + 1].x + middle
			var out := (a + b) * (rings[k + 1].x - rings[k].x) + UP * (rings[k].y - rings[k + 1].y) * 2.0
			quad(low + a * rings[k].y, low + b * rings[k].y, high + b * rings[k + 1].y, high + a * rings[k + 1].y, out)
