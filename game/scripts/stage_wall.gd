class_name StageWall
extends Node3D
## A skin of climbable rock over the pale faces of a land whose rock is otherwise closed to
## him. The rock itself is one body, so what holds pitons needs a body of its own.

const OUT := 0.04


func build(land: HighBasinLand) -> void:
	var mesh := (land.get_node(^"Rock/Generated").get_child(0) as MeshInstance3D).mesh
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var skin := FacetBuilder.new(9)
	skin.side_color = HighBasinLand.PALE
	skin.top_color = HighBasinLand.PALE
	for i in range(0, points.size(), 3):
		if normals[i].y < 0.5 and _is_pale(colors[i]):
			var away := normals[i] * OUT
			skin.tri(points[i] + away, points[i + 1] + away, points[i + 2] + away, normals[i])
	add_to_group(&"climbable")
	if skin._verts.size():
		skin.commit(self)


## The same colour, whatever the light on that facet was made to be.
func _is_pale(color: Color) -> bool:
	var pale := HighBasinLand.PALE
	var share := color.g / pale.g
	return share > 0.75 and absf(color.r - pale.r * share) < 0.02 and absf(color.b - pale.b * share) < 0.02
