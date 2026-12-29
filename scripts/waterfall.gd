@tool
class_name Waterfall
extends MeshInstance3D
## A ribbon of water along a line of points, from the top down.

@export var points: PackedVector3Array: set = _set_points
@export var width := 3.0


func _ready() -> void:
	set_meta(&"no_look", true)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	_build()


func _set_points(value: PackedVector3Array) -> void:
	points = value
	if is_node_ready():
		_build()


func _build() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var gone := 0.0
	for i in points.size():
		if i > 0:
			gone += points[i].distance_to(points[i - 1])
		var wide := width * (0.7 + 0.012 * gone)
		for side: float in [0.0, 1.0]:
			tool.set_uv(Vector2(side * wide, gone))
			tool.set_uv2(Vector2(side, 0))
			tool.set_normal(Vector3.BACK)
			tool.add_vertex(points[i] + Vector3((side - 0.5) * wide, 0, 0))
	mesh = tool.commit()
