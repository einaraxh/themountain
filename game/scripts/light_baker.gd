class_name LightBaker
extends RefCounted
## Works out the light on a place once and stores it in the corners of its meshes,
## the way old games did: sun with shadows, lanterns, and darker nooks. Also looks
## up the light at a point, to tint whoever stands there.

const ROCK_AND_TIMBER := 5
## Every triangle is cut into this many pieces along each side, so that shadows and
## pools of light have corners to sit in.
const CUTS := 4
## Small triangles need fewer pieces: no piece has to be shorter than this, in metres.
const SMALLEST_PIECE := 0.3
## Metres that one texture covers.
const TEXTURE_METRES := 4.5
## Rock outside this height is never seen up close: not cut, and no rays spent on it.
const FROM_Y := -14.0
const TO_Y := 46.0
const NOOK_REACH := 3.0

## Baked meshes by place and size, so that coming back to a place is instant.
static var _done := {}

var _space: PhysicsDirectSpaceState3D
var _ignore: Array[RID] = []
var _fill := Vector3.ZERO
## Each: light, color (with energy), and for lanterns the position.
var _lights: Array[Dictionary] = []


func _init(stage: Node3D, player: Player, lamp_share: float) -> void:
	_space = stage.get_world_3d().direct_space_state
	_ignore = [player.get_rid()]
	for world: WorldEnvironment in stage.find_children("*", "WorldEnvironment", true, false):
		_fill = _linear(world.environment.ambient_light_color) * world.environment.ambient_light_energy
	for light: Light3D in stage.find_children("*", "Light3D", true, false):
		var normal: Array = light.get_meta(&"normal", [light.light_energy, true])
		var sun := light is DirectionalLight3D
		if not sun and not light is OmniLight3D:
			continue
		_lights.append({"sun": sun, "color": _linear(light.light_color) * normal[0] * (1.0 if sun else lamp_share),
				"towards": light.global_basis.z, "at": light.global_position,
				"range": 0.0 if sun else (light as OmniLight3D).omni_range,
				"decay": 1.0 if sun else (light as OmniLight3D).omni_attenuation})


## For a place where the light changes: what moves about is tinted by the new colours. The
## rock keeps what it was given.
func relight(fill: Color, sun: Color, sun_energy: float) -> void:
	_fill = _linear(fill)
	for light in _lights:
		if light.sun:
			light.color = _linear(sun) * sun_energy


static func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


# --- Rock and timber ---------------------------------------------------------------

func bake(node: MeshInstance3D, key: String) -> Mesh:
	key += "%s %d" % [node.mesh.get_aabb(), (node.mesh as ArrayMesh).surface_get_array_len(0)]
	if not _done.has(key):
		_done[key] = _bake(node)
	return _done[key]


func _bake(node: MeshInstance3D) -> Mesh:
	var from := node.mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var flat: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var paint: PackedColorArray = from[Mesh.ARRAY_COLOR]
	var place := node.global_transform
	# Something inside the rock can ask for the light a little way out.
	var shift: Vector3 = node.get_meta(&"light_from", Vector3.ZERO)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var light := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var kinds := PackedVector2Array()
	var wooden := node.get_parent().get_parent().name == &"Timber"
	for i in range(0, corners.size(), 3):
		var a := corners[i]
		var u := corners[i + 1] - a
		var v := corners[i + 2] - a
		var middle := place * (a + (u + v) / 3.0)
		var seen := middle.y > FROM_Y and middle.y < TO_Y
		var longest := sqrt(maxf(maxf(u.length_squared(), v.length_squared()), (v - u).length_squared()))
		var cuts := clampi(ceili(longest / SMALLEST_PIECE), 1, CUTS) if seen else 1
		var normal := (place.basis * flat[i]).normalized()
		# The texture lies flat on each face: sideways and up on rock, along the beam on wood.
		var kind := Vector2(TexturePaint.WOOD if wooden else TexturePaint.SNOW if paint[i].get_luminance() > 0.7 else TexturePaint.ROCK, 0)
		var along := _beam_direction(u, v) if wooden else (Vector3.UP.cross(normal) if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := normal.cross(along)
		# Only lanterns whose light gets as far as this triangle.
		var near := _lights.filter(func(light: Dictionary) -> bool:
			return light.sun or middle.distance_to(light.at) < light.range + longest)
		# Light at every point of a triangular grid, then the small triangles between.
		var lit: Array[Vector3] = []
		for row in cuts + 1:
			for column in cuts + 1 - row:
				var p := place * (a + u * (float(column) / cuts) + v * (float(row) / cuts))
				# A little towards the middle, so that rays do not start inside a neighbour.
				lit.append(_on_surface(p.lerp(middle, 0.04) + normal * 0.06 + shift, normal, seen, near))
		for row in cuts:
			for column in cuts - row:
				var small := [Vector2i(column, row), Vector2i(column + 1, row), Vector2i(column, row + 1)]
				if column < cuts - row - 1:
					small.append_array([Vector2i(column + 1, row), Vector2i(column + 1, row + 1), Vector2i(column, row + 1)])
				for c: Vector2i in small:
					# Rounded, so that neighbours agree on shared edges and no gaps open up.
					verts.append((a + u * (float(c.x) / cuts) + v * (float(c.y) / cuts)).snappedf(0.001))
					normals.append(flat[i])
					uvs.append(Vector2(verts[-1].dot(along), -verts[-1].dot(up)) / TEXTURE_METRES)
					kinds.append(kind)
					colors.append(paint[i])
					var l := lit[c.y * (cuts + 1) - c.y * (c.y - 1) / 2 + c.x]
					light.append_array([l.x, l.y, l.z])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = light
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = kinds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


## Half of a beam's side has a short edge, a long edge and a diagonal: the long edge
## runs along the wood.
static func _beam_direction(u: Vector3, v: Vector3) -> Vector3:
	var edges := [u, v, v - u]
	edges.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length() < b.length())
	return (edges[1] as Vector3).normalized()


func _on_surface(at: Vector3, normal: Vector3, seen: bool, lights: Array[Dictionary]) -> Vector3:
	var total := _fill * (_openness(at, normal) if seen else 1.0)
	for light in lights:
		var towards: Vector3 = light.towards if light.sun else (light.at - at).normalized()
		var facing := normal.dot(towards)
		if facing > 0.0:
			total += _from(light, at, seen) * facing
	return total


## 1 in the open, lower in corners.
func _openness(at: Vector3, normal: Vector3) -> float:
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var blocked := 0.0
	for i in 5:
		var way := (normal * 0.7 + side.rotated(normal, TAU * i / 5.0)).normalized()
		var hit := _hit(at, at + way * NOOK_REACH)
		if not hit.is_empty():
			blocked += 1.0 - at.distance_to(hit.position) / NOOK_REACH
	return 1.0 - 0.75 * blocked / 5.0


# --- Anyone who moves ----------------------------------------------------------------

## One colour for a whole figure: no side of it is brighter than another.
func tint_at(at: Vector3) -> Vector3:
	var total := _fill
	for light in _lights:
		total += _from(light, at, true) * (0.8 if light.sun else 0.6)
	return total


func _from(light: Dictionary, at: Vector3, shadows: bool) -> Vector3:
	if light.sun:
		return Vector3.ZERO if shadows and not _hit(at, at + light.towards * 90.0).is_empty() else light.color
	var distance: float = at.distance_to(light.at)
	if distance >= light.range:
		return Vector3.ZERO
	# Stop short of the lantern, which hangs right against its post.
	if shadows and distance > 0.8 and not _hit(at, light.at + (at - light.at) / distance * 0.7).is_empty():
		return Vector3.ZERO
	var fade := maxf(1.0 - pow(distance / light.range, 4.0), 0.0)
	return light.color * fade * fade * pow(maxf(distance, 0.5), -light.decay)


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, ROCK_AND_TIMBER, _ignore))
