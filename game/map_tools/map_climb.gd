@tool
class_name MapClimb
extends Node3D
## A stretch of a platform's wall that can be climbed. Put it under a MapPlatform, near the
## edge: it takes the nearest place on it. It is paler than the rest and has a body of its own,
## so that a game can tell it from the rest. On flat layers it is a thin skin over the wall. In a
## map with a MapShape it is a recess in the rock with jagged sides, calmer than the rock round it, and
## nothing sticks out over it.

const OUT := 0.06
const COLOR := Color(0.67, 0.64, 0.57)
const LOOSE := Color(0.52, 0.45, 0.37)
## Metres it lies in behind the edge, and how much each side leans. RockWall makes them jagged.
const RECESS := 0.8
const BEVEL := 0.25

@export var width := 4.0:
	set(value):
		width = value
		if is_inside_tree() and get_parent() is MapPlatform:
			get_parent().carve()

## Cracked rock that can give way. Here it only has another colour: the game does the rest.
@export var loose := false:
	set(value):
		loose = value
		if paint:
			paint.set_shader_parameter(&"top_color", color())
			paint.set_shader_parameter(&"wall_color", color())

var height := 0.0
var paint: ShaderMaterial
var _along := PackedVector2Array()


func color() -> Color:
	return LOOSE if loose else COLOR


## What is seen of it.
func skin() -> MeshInstance3D:
	return body().get_child(1) as MeshInstance3D if body() else null


## The outline of its platform with the recess in it. `at` is where that platform is.
func sink(outline: PackedVector2Array, at: Vector2, spacing: float) -> PackedVector2Array:
	var walk := OutlineWalk.new(outline)
	var middle := walk.nearest(place() + at)
	var half := width / 2.0
	if walk.length < (half + BEVEL) * 4.0:
		return outline
	var into := -walk.outwards(middle, half) * RECESS
	var found := PackedVector2Array()
	var first := -1
	for i in outline.size():
		var off := wrapf(walk.corners[i] - middle, -walk.length / 2.0, walk.length / 2.0)
		if absf(off) > half + BEVEL + spacing * 0.4:
			found.append(outline[i])
		elif first < 0:
			first = found.size()
	# If the outline begins inside it, the place for it is where the points before it end.
	if first == 0:
		first = found.size()
	var many := maxi(roundi(width / spacing), 1)
	var added := PackedVector2Array([walk.at(middle - half - BEVEL)])
	for k in many + 1:
		added.append(walk.at(middle - half + width * k / many) + into)
	added.append(walk.at(middle + half + BEVEL))
	if first < 0:
		return outline
	for k in added.size():
		found.insert(first + k, added[k])
	return found


func body() -> StaticBody3D:
	return get_child(0, true) as StaticBody3D if get_child_count(true) else null


## Whether it is below this place on the edge.
func reaches(p: Vector2) -> bool:
	for i in range(1, _along.size()):
		if Geometry2D.get_closest_point_to_segment(p, _along[i - 1], _along[i]).distance_to(p) < 0.05:
			return true
	return false


## The stretch of edge above it, seen from the platform.
func along() -> PackedVector2Array:
	return _along


## Where it begins and ends on the edge.
func ends(at: Transform2D) -> Array[Vector2]:
	var found: Array[Vector2] = []
	if not _along.is_empty():
		found.assign([at * _along[0], at * _along[-1]])
	return found


## In rock it is this part of the wall itself. `faces` are on the finished map.
func cover(faces: PackedVector3Array, map_to_platform: Transform3D) -> void:
	if not faces.is_empty():
		_lay(map_to_platform * faces)


func place() -> Vector2:
	return Vector2(position.x, position.y)


## Along the outline, from the ground up to the top. `foot` is the height of the platform's zero.
func build(outline: PackedVector2Array, low: float, top: float, foot: float, spacing := 0.0) -> void:
	height = top - low
	var walk := OutlineWalk.new(outline)
	var middle := walk.nearest(place())
	var rows := maxi(ceili(height / spacing - 0.25), 1) if spacing > 0.0 else 1
	var faces := PackedVector3Array()
	var before: Array[Vector3] = []
	_along.clear()
	var from := middle - width / 2.0
	var to := middle + width / 2.0
	if spacing > 0.0:
		# Point for point like the wall behind it.
		from = middle + wrapf(walk.nearest_corner(from) - middle, -walk.length / 2.0, walk.length / 2.0)
		to = middle + wrapf(walk.nearest_corner(to) - middle, -walk.length / 2.0, walk.length / 2.0)
	for s in walk.places(from, to, INF if spacing > 0.0 else 0.5):
		_along.append(walk.at(s))
		var p := walk.at(s) + walk.outwards(s, 0.1) * OUT
		var now: Array[Vector3] = []
		for row in rows + 1:
			now.append(Vector3(p.x, p.y, foot - (low if row == 0 else top - (rows - row) * spacing)))
		for row in rows if before else 0:
			var some := [before[row], before[row + 1], now[row + 1], before[row], now[row + 1], now[row]]
			var facing: Vector3 = (some[2] - some[0]).cross(some[1] - some[0])
			var out := walk.outwards(s, 0.1)
			if facing.dot(Vector3(out.x, out.y, 0.0)) < 0.0:
				some.reverse()
			faces.append_array(some)
		before = now
	_lay(faces)


func _lay(faces: PackedVector3Array) -> void:
	for old in get_children(true):
		remove_child(old)
		old.queue_free()
	var spacing: float = get_parent().get_parent().spacing if get_parent().get_parent() is PlatformMap else 0.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var normals := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		var n := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		normals.append_array([n, n, n])
	arrays[Mesh.ARRAY_NORMAL] = normals
	var uvs := PackedVector2Array()
	for i in faces.size():
		uvs.append([Vector2(1, 0), Vector2(0, 1), Vector2.ZERO][i % 3])
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var skin := MeshInstance3D.new()
	skin.mesh = ArrayMesh.new()
	(skin.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	paint = MapPlatform.matte(color(), color())
	paint.set_shader_parameter(&"lined", spacing > 0.0)
	skin.material_override = paint
	var shape := CollisionShape3D.new()
	shape.shape = skin.mesh.create_trimesh_shape()
	var rock := StaticBody3D.new()
	rock.add_child(shape)
	rock.add_child(skin)
	# The outline is the platform's, not measured from here.
	rock.transform = transform.affine_inverse()
	add_child(rock, false, INTERNAL_MODE_FRONT)


func _get_configuration_warnings() -> PackedStringArray:
	if not get_parent() is MapPlatform:
		return ["A climb belongs under the platform whose wall it is."]
	if MapHeights.category(height) < MapHeights.CLIFF:
		return ["Only %.1f m high. Climbs start at two layers, about %d m." % [height, roundi(MapHeights.RANGES[MapHeights.CLIMB].build)]]
	return []
