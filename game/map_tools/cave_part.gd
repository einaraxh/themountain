class_name CavePart
extends RefCounted
## Triangles for one part of a cave, painted with its own soft light: floors, drops, ledges, the skin.

const ROCK := MapPlatform.WALLS[MapPlatform.Kind.ROCK]
const LEDGE := MapPlatform.TOPS[MapPlatform.Kind.ROCK]
const FLOOR := MapPlatform.TOPS[MapPlatform.Kind.GRASS]

var corners := PackedVector3Array()
var colors := PackedColorArray()
var color := ROCK

## Without one, everything is as bright as it is open to the sky.
var _shape: CaveShape
var _lights := {}
## The colour of each corner without any light.
var _plain := PackedColorArray()


func _init(shape: CaveShape = null) -> void:
	_shape = shape


## `out` is about where it is seen from.
func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var facing := (c - a).cross(b - a)
	if facing.length_squared() < 0.000001:
		return
	if facing.dot(out) < 0.0:
		var swap := b
		b = c
		c = swap
		facing = -facing
	facing = facing.normalized()
	for p: Vector3 in [a, b, c]:
		corners.append(p)
		_plain.append(color)
		colors.append(_paint(p, facing))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	tri(a, b, c, out)
	tri(a, c, d, out)


## Lines of equally many points, one after the other.
func sheet(lines: Array[PackedVector3Array], out: Vector3) -> void:
	for i in range(1, lines.size()):
		for k in range(1, lines[i].size()):
			quad(lines[i - 1][k - 1], lines[i - 1][k], lines[i][k], lines[i][k - 1], out)


## For rough rock: paints it again as if every corner were round, but for edges sharper than about 70
## degrees, so that no triangle gets a shade of its own. `relief` is what it was roughened with: what
## stands out is a little lighter.
func round_off(relief: CaveShape.Hollow, from := 0) -> void:
	var around := {}
	var facing := PackedVector3Array()
	for i in range(from, corners.size(), 3):
		var out := (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i])
		facing.append(out)
		for k in 3:
			around.get_or_add(corners[i + k].snappedf(0.01), []).append(out)
	for i in range(from, corners.size()):
		var p := corners[i]
		var own := facing[(i - from) / 3].normalized()
		var sum := Vector3.ZERO
		for out: Vector3 in around[p.snappedf(0.01)]:
			if out.normalized().dot(own) > 0.35:
				sum += out
		var n := sum.normalized()
		var bright := _shape.around(p).light(p, n) * lerpf(0.8, 1.06, smoothstep(-0.8, 0.8, n.y))
		if relief and n.y < 0.75:
			bright *= 1.0 + clampf(relief.bulge(p) / relief.rough, -0.6, 0.6) * 0.32
		var plain := _plain[i]
		colors[i] = Color(plain.r * bright, plain.g * bright, plain.b * bright)


func _paint(p: Vector3, facing: Vector3) -> Color:
	var bright := 1.0 + 0.08 * facing.y
	if _shape:
		var key := [p.snappedf(0.01), facing.snappedf(0.2)]
		if not _lights.has(key):
			_lights[key] = _shape.around(p).light(p, facing)
		bright = _lights[key]
	return Color(color.r * bright, color.g * bright, color.b * bright)


func mesh() -> ArrayMesh:
	var made := ArrayMesh.new()
	if corners.is_empty():
		return made
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	var normals := PackedVector3Array()
	var sides := PackedVector2Array()
	for i in range(0, corners.size(), 3):
		var n := (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i]).normalized()
		normals.append_array([n, n, n])
		# Where in its triangle each corner is, for the thin lines (platform.gdshader).
		sides.append_array([Vector2(1, 0), Vector2(0, 1), Vector2.ZERO])
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = sides
	arrays[Mesh.ARRAY_COLOR] = colors
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
