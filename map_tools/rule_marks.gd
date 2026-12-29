@tool
class_name RuleMarks
extends Node3D
## A red patch with a short reason wherever the map breaks one of MapRules. They stop nobody.
## The reasons are also behind the yellow warning sign of this node. Hide it to be rid of them.

const COLOR := Color(1.0, 0.12, 0.10, 0.45)
const ABOVE := 0.07
## Further off than this the words are not shown.
const READABLE := 90.0

var faults: Array[MapRules.Fault] = []

var _paint := StandardMaterial3D.new()


func _ready() -> void:
	_paint.albedo_color = COLOR
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var map := get_parent() as PlatformMap
	map.changed.connect(_show_faults)
	map.ready.connect(_show_faults)


func _show_faults() -> void:
	for old in get_children(true):
		old.queue_free()
	var map := get_parent() as PlatformMap
	faults = MapRules.check(map)
	for fault in faults:
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half := MapRules.STEP / 2.0 + 0.02
		var lowest := INF
		for p in fault.patch:
			var height := map.ground(p.x, p.y)
			if height == -INF:
				continue
			lowest = minf(lowest, height)
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]:
				corners.append(Vector3(p.x + corner.x, height + ABOVE, p.y + corner.y))
			for k: int in [0, 1, 2, 0, 2, 3]:
				made.add_vertex(corners[k])
		if lowest == INF:
			continue
		var patch := MeshInstance3D.new()
		patch.mesh = made.commit()
		patch.material_override = _paint
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Not saved with the scene.
		add_child(patch, false, INTERNAL_MODE_BACK)
		var words := Label3D.new()
		words.text = fault.why
		words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		words.no_depth_test = true
		words.font_size = 48
		words.outline_size = 14
		words.pixel_size = 0.009
		words.modulate = Color(1.0, 0.80, 0.76)
		words.visibility_range_end = READABLE
		var middle := fault.middle()
		words.position = Vector3(middle.x, lowest + 2.4, middle.y)
		add_child(words, false, INTERNAL_MODE_BACK)
	update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var found := PackedStringArray()
	for fault in faults:
		var at := fault.middle()
		found.append("%s. At X %d, Z %d." % [fault.why, roundi(at.x), roundi(at.y)])
	return found
