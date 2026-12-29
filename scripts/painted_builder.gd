class_name PaintedBuilder
extends FacetBuilder
## A FacetBuilder whose rock takes light that can change: the dawn in the cloud harbour.
## bake() stores how much of each light reaches every corner, and the shader mixes them
## with the colours of the moment, so that the sun can rise without baking anything again.

## No side of a triangle is longer than this once it is cut up to be lit, in metres.
const LONGEST := 3.4
const NOOK := 5.0
const ROCK_LAYER := 1

var kind := TexturePaint.ROCK
var texture_metres := 5.0

var _kinds := PackedFloat32Array()


func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var before := _verts.size()
	super(a, b, c, outward)
	if _verts.size() > before:
		_kinds.append(TexturePaint.SNOW if _colors[before].get_luminance() > 0.7 else kind)


## Mesh and collision under `parent`. The mesh is dark until it is baked.
func finish(parent: Node3D, paint: ShaderMaterial, layer := ROCK_LAYER) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = layer
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var solid := ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(_verts)
	shape.shape = solid
	body.add_child(shape)
	var part := MeshInstance3D.new()
	part.name = "Mesh"
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta(&"painted", self)
	parent.add_child(part)


## How much of each light gets here: the sun through the gate, the sun over the rim, the
## open sky, and the lamps.
func bake(part: MeshInstance3D, sunward: Vector3, gate: Array[RID], lamps: Array[Vector3], lamp_reach: float) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var kinds := PackedVector2Array()
	var light := PackedFloat32Array()
	var place := part.global_transform
	var space := part.get_world_3d().direct_space_state
	var known := {}
	for i in range(0, _verts.size(), 3):
		var n := _normals[i]
		var world_n := (place.basis * n).normalized()
		var along := (Vector3.UP.cross(n) if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := n.cross(along)
		var near: Array[Vector3] = []
		var middle := place * ((_verts[i] + _verts[i + 1] + _verts[i + 2]) / 3.0)
		var wide := _verts[i].distance_to(_verts[i + 1]) + _verts[i].distance_to(_verts[i + 2])
		for lamp in lamps:
			if lamp.distance_to(middle) < lamp_reach + wide:
				near.append(lamp)
		var a := _verts[i]
		var u := _verts[i + 1] - a
		var v := _verts[i + 2] - a
		var longest := maxf(maxf(u.length(), v.length()), (v - u).length())
		# What is far below or above is never seen up close.
		var cuts := clampi(ceili(longest / (LONGEST if middle.y > -34.0 and middle.y < 40.0 else 12.0)), 1, 9)
		for row in cuts:
			for column in cuts - row:
				var small := [Vector2i(column, row), Vector2i(column + 1, row), Vector2i(column, row + 1)]
				if column < cuts - row - 1:
					small.append_array([Vector2i(column + 1, row), Vector2i(column + 1, row + 1), Vector2i(column, row + 1)])
				for c: Vector2i in small:
					var p := (a + u * (float(c.x) / cuts) + v * (float(c.y) / cuts)).snappedf(0.001)
					verts.append(p)
					normals.append(n)
					colors.append(_colors[i])
					uvs.append(Vector2(p.dot(along), -p.dot(up)) / texture_metres)
					kinds.append(Vector2(_kinds[i / 3], 0))
					var key := [p, n.snappedf(0.01)]
					if not known.has(key):
						var at := (place * p).lerp(middle, 0.03) + world_n * 0.08
						known[key] = _light(space, at, world_n, sunward, gate, near, lamp_reach)
					var l: Color = known[key]
					light.append_array([l.r, l.g, l.b, l.a])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = kinds
	arrays[Mesh.ARRAY_CUSTOM0] = light
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	part.mesh = mesh


static func _light(space: PhysicsDirectSpaceState3D, at: Vector3, n: Vector3, sunward: Vector3, gate: Array[RID],
		lamps: Array[Vector3], reach: float) -> Color:
	var through := 0.0
	var over := 0.0
	var facing := n.dot(sunward)
	if facing > 0.0:
		# A little more than it should be, for a low sun that grazes everything.
		facing = minf(facing * 1.15 + 0.1, 1.0)
		var ray := PhysicsRayQueryParameters3D.create(at, at + sunward * 330.0, ROCK_LAYER, gate)
		if space.intersect_ray(ray).is_empty():
			ray.exclude = []
			if space.intersect_ray(ray).is_empty():
				over = facing
			else:
				through = facing
	var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var blocked := 0.0
	for i in 5:
		var way := (n * 0.7 + side.rotated(n, TAU * i / 5.0)).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + way * NOOK, ROCK_LAYER | Cargo.SOLID))
		if not hit.is_empty():
			blocked += 1.0 - at.distance_to(hit.position) / NOOK
	var lamp_light := 0.0
	for lamp in lamps:
		var to := lamp - at
		var far := to.length()
		if far >= reach or n.dot(to) <= 0.0:
			continue
		if far > 0.8 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, lamp - to / far * 0.6, ROCK_LAYER)).is_empty():
			continue
		var fade := 1.0 - pow(far / reach, 2.0)
		lamp_light += fade * fade * n.dot(to / far) * 2.4 / maxf(far * 0.45, 1.0)
	return Color(through, over, 1.0 - 0.75 * blocked / 5.0, lamp_light)
