class_name Swoosh
extends MeshInstance3D
## The white sweep of a charged swing. It covers exactly what the swing hits: the arc in
## front of where he ends up. It runs from his right to his left and is gone at once.

const STEPS := 20
const HEIGHT := 0.15

var _paint := StandardMaterial3D.new()
var _age := 0.0
var _time := 0.12
var _fade := 0.2
var _forward := Vector3.FORWARD
var _reach := 3.0
var _half := 1.0


static func arc(stage: Node3D, at: Vector3, forward: Vector3, reach: float, degrees: float) -> void:
	var one := Swoosh.new()
	stage.add_child(one)
	one.global_position = at
	one._forward = forward
	one._reach = reach
	one._half = deg_to_rad(degrees) / 2.0
	one._draw_to(0.05)


func _init() -> void:
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.vertex_color_use_as_albedo = true
	_paint.disable_fog = true
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta(&"no_look", true)


func _process(delta: float) -> void:
	_age += delta
	if _age < _time + delta and _time > 0.0:
		_draw_to(minf(_age / _time, 1.0))
	_paint.albedo_color.a = clampf(1.0 - (_age - _time) / _fade, 0.0, 1.0)
	if _age > _time + _fade:
		queue_free()


## From his right as far as `share` of the way round. Clear at his feet, solid at the edge.
func _draw_to(share: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS: Array[float] = [0.18, 0.62, 0.93, 1.0]
	const SHOWN: Array[float] = [0.12, 0.45, 0.85, 0.0]
	for i in STEPS:
		var a := float(i) / STEPS * share
		var b := float(i + 1) / STEPS * share
		for ring in RINGS.size() - 1:
			for corner: Array in [[a, ring], [b, ring], [b, ring + 1], [a, ring], [b, ring + 1], [a, ring + 1]]:
				# Fainter the longer ago the blade was there.
				tool.set_color(Color(1, 1, 1, SHOWN[corner[1]] * lerpf(0.35, 1.0, corner[0] / share)))
				tool.add_vertex(_forward.rotated(Vector3.UP, lerpf(-_half, _half, corner[0])) * _reach * RINGS[corner[1]] + Vector3.UP * HEIGHT * corner[0])
	mesh = tool.commit()
