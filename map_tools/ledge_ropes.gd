@tool
class_name LedgeRopes
extends Node3D
## A rope along every ledge of the map it stands in, in the colour of its category in
## MapHeights. Nothing bumps into it. Hide this node to be rid of them.

const HALF_WIDTH := 0.06
const SIDES := 5

var _paints: Array[ShaderMaterial] = []
## One set of ropes for the layers (false) and one for the slopes (true).
var _sets := {}


func _ready() -> void:
	for kind in MapHeights.RANGES:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://map_tools/rope.gdshader")
		paint.set_shader_parameter(&"color", kind.get("rope", Color.WHITE))
		paint.set_shader_parameter(&"half_width", HALF_WIDTH)
		_paints.append(paint)
	var map := get_parent() as PlatformMap
	map.changed.connect(_lay_again)
	map.switched.connect(_lay)
	# The platforms have to be carved first.
	map.ready.connect(_lay)


func _lay_again() -> void:
	for old: Node in _sets.values():
		old.queue_free()
	_sets.clear()
	_lay()


func _lay() -> void:
	var map := get_parent() as PlatformMap
	var on_slopes := map.is_smoothed()
	if not _sets.has(on_slopes):
		var ropes := Node3D.new()
		for ledge in map.slopes().ledges() if on_slopes else map.ledges():
			ropes.add_child(rope(map.lifted_line(ledge.points, ledge.platform), _paints[ledge.category], HALF_WIDTH))
		# Not saved with the scene.
		add_child(ropes, false, INTERNAL_MODE_BACK)
		_sets[on_slopes] = ropes
	for which: bool in _sets:
		_sets[which].visible = which == on_slopes


static func rope(points: PackedVector3Array, paint: Material, half_width: float) -> MeshInstance3D:
	# A tube with five sides, one ring at each point.
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)])
		if along.length() < 0.001:
			along = Vector3.FORWARD
		var side := along.cross(Vector3.UP if absf(along.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
		for k in SIDES:
			var out := side.rotated(along.normalized(), TAU * k / SIDES)
			spots.append(points[i] + out * half_width)
			normals.append(out)
			if i > 0:
				var a := i * SIDES + k
				var b := i * SIDES + (k + 1) % SIDES
				order.append_array([a - SIDES, a, b, a - SIDES, b, b - SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var shown := MeshInstance3D.new()
	shown.mesh = made
	shown.set_meta(&"no_look", true)
	shown.material_override = paint
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shown
