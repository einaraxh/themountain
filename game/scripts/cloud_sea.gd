class_name CloudSea
extends Node3D
## The clouds that the barge sails on. Inside the basin they stand as high as the tide;
## outside they lie as they always have.

const TRAIL := 28
## Seconds until the clouds have closed behind the barge.
const TRAIL_TIME := 9.0
## The corner of the inner surface and its size, in metres.
const INSIDE := Rect2(-62, -121, 124, 236)

@export var barge: CloudBarge

## Where the clouds in the basin stand now.
var level := 0.0:
	set(value):
		level = value
		_inside.position.y = value
		_puffs.position.y = value

var inner := ShaderMaterial.new()
var outer := ShaderMaterial.new()
var soft := ShaderMaterial.new()
var horns: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]

var _inside := MeshInstance3D.new()
var _outside := MeshInstance3D.new()
var _puffs := MultiMeshInstance3D.new()
var _fall := MeshInstance3D.new()
var _fall_paint := ShaderMaterial.new()
var _trail: Array[Vector4] = []
var _born: Array[float] = []
var _time := 0.0


func _ready() -> void:
	for paint: ShaderMaterial in [inner, outer, soft]:
		paint.shader = preload("res://shaders/cloud_sea.gdshader")
	soft.set_shader_parameter(&"puff", true)
	inner.render_priority = -1
	outer.render_priority = -2
	_inside.mesh = _sheet(_even(INSIDE.position.x, INSIDE.end.x, 2.0), _even(INSIDE.position.y, INSIDE.end.y, 2.0), Rect2())
	_inside.material_override = inner
	var xs := _graded(0.0, 1900.0)
	var zs := _graded(-135.0, 1900.0)
	_outside.mesh = _sheet(xs, zs, Rect2(-66, -118, 132, 232))
	_outside.material_override = outer
	for part: GeometryInstance3D in [_inside, _outside, _puffs, _fall]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_meta(&"no_look", true)
		part.extra_cull_margin = 30.0
		add_child(part)
	_make_puffs()
	_make_fall()


static func _even(from: float, to: float, step: float) -> PackedFloat32Array:
	var line := PackedFloat32Array()
	for i in roundi((to - from) / step) + 1:
		line.append(from + i * step)
	return line


## Close together near `middle` and ever further apart towards the horizon.
static func _graded(middle: float, reach: float) -> PackedFloat32Array:
	var line := PackedFloat32Array([middle])
	var step := 2.5
	var out := 0.0
	while out < reach:
		out += step
		if out > 45.0:
			step *= 1.09
		line.append(middle + out)
		line.insert(0, middle - out)
	return line


static func _sheet(xs: PackedFloat32Array, zs: PackedFloat32Array, hole: Rect2) -> ArrayMesh:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for z in zs.size():
		for x in xs.size():
			# Every other row is shifted, for facets that do not lie in a grid.
			var shift := 0.0
			if z % 2 == 1 and x > 0 and x < xs.size() - 1:
				shift = (xs[x + 1] - xs[x]) * 0.5
			verts.append(Vector3(xs[x] + shift, 0, zs[z]))
	for z in zs.size() - 1:
		for x in xs.size() - 1:
			if hole.has_point(Vector2((xs[x] + xs[x + 1]) / 2.0, (zs[z] + zs[z + 1]) / 2.0)):
				continue
			var a := z * xs.size() + x
			var c := a + xs.size()
			if z % 2 == 0:
				index.append_array([a, a + 1, c, a + 1, c + 1, c])
			else:
				index.append_array([a, a + 1, c + 1, a, c + 1, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Heaps of cloud that lie half under, mostly along the rock.
func _make_puffs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ball := SphereMesh.new()
	ball.radial_segments = 9
	ball.rings = 5
	ball.radius = 1.0
	ball.height = 1.5
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = ball
	var spots: Array[Transform3D] = []
	var outline := HarbourLand.OUTLINE
	for i in 120:
		var k := rng.randi() % (outline.size() - 1)
		var at := outline[k].lerp(outline[k + 1], rng.randf())
		at = at.lerp(Vector2(0, clampf(at.y, -90, 80)), rng.randf_range(0.0, 0.16))
		if absf(at.x) < 18.0 and at.y < -100.0:
			continue
		var size := rng.randf_range(1.6, 4.6)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * 1.5, size * 0.62, size)), Vector3(at.x, -0.5, at.y)))
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	_puffs.multimesh = many
	_puffs.material_override = soft


## Clouds that pour in over the threshold when the gate opens.
func _make_fall() -> void:
	_fall.mesh = _sheet(_even(-14.0, 14.0, 1.4), _even(0.0, 1.0, 0.05), Rect2())
	_fall_paint.shader = preload("res://shaders/cloud_fall.gdshader")
	_fall.material_override = _fall_paint
	_fall.position = Vector3(0, 0, HarbourLand.GATE_Z - 1.0)
	_fall.custom_aabb = AABB(Vector3(-20, -40, -10), Vector3(40, 60, 60))
	_fall.hide()


## `flow` from 0 to 1 is how much is coming in.
func show_fall(flow: float) -> void:
	_fall.visible = flow > 0.01
	_fall_paint.set_shader_parameter(&"flow", flow)
	_fall_paint.set_shader_parameter(&"drop", -level)


func paint_all(key: StringName, value: Variant) -> void:
	for paint: ShaderMaterial in [inner, outer, soft, _fall_paint]:
		paint.set_shader_parameter(key, value)


func _process(delta: float) -> void:
	_time += delta
	paint_all(&"clock", _time)
	_follow_barge()
	for paint: ShaderMaterial in [inner, soft]:
		paint.set_shader_parameter(&"horns", horns)


func _follow_barge() -> void:
	var at := barge.get_global_transform_interpolated()
	var stern := at * Vector3(0, 0, 3.6)
	var here := Vector2(stern.x, stern.z)
	var strength := clampf(barge.speed_now() / barge.top_speed, 0.0, 1.0)
	var last := Vector2(_trail[0].x, _trail[0].y) if not _trail.is_empty() else Vector2.INF
	if strength > 0.06 and here.distance_to(last) > 2.2:
		_trail.push_front(Vector4(here.x, here.y, 0.0, strength))
		_born.push_front(_time)
		if _trail.size() > TRAIL:
			_trail.resize(TRAIL)
			_born.resize(TRAIL)
	var sent: Array[Vector4] = []
	for i in TRAIL:
		if i < _trail.size():
			var age := clampf((_time - _born[i]) / TRAIL_TIME, 0.0, 1.0)
			sent.append(Vector4(_trail[i].x, _trail[i].y, age, _trail[i].w))
		else:
			sent.append(Vector4.ZERO)
	for paint: ShaderMaterial in [inner, outer]:
		paint.set_shader_parameter(&"trail", sent)
	for paint: ShaderMaterial in [inner, outer, soft]:
		paint.set_shader_parameter(&"hull", Vector4(at.origin.x, at.origin.z, at.basis.get_euler().y, 1.0))
