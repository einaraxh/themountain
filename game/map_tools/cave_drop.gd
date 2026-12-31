@tool
class_name CaveDrop
extends Node3D
## A straight wall across a CaveTunnel, where it plunges. The floor above ends at its top edge and the
## one below begins at its foot. It goes on into the rock on both sides by itself.
##
## Put it under the tunnel. This node is the middle of the top edge, and its blue arrow (Z) points out
## over the drop.

## Metres from the top edge down to the foot. In a room with a floor the foot is that floor instead.
@export var height := 8.0
@export var climbable := true
## Turn it off where nothing but a pit or a CaveLedge is below, and the tunnel begins or ends at the top.
@export var floor_below := true

## The level of the floor of the room it stands in, set by the map, or INF.
var room_floor := INF


func deep() -> float:
	return height if room_floor == INF else maxf(_on_map().origin.y - room_floor, 0.5)


## The edges the floors meet, on the map.
func top_edge() -> CaveFloor.Edge:
	return _edge(0.0)


func foot_edge() -> CaveFloor.Edge:
	return _edge(deep())


func _edge(down: float) -> CaveFloor.Edge:
	var edge := CaveFloor.Edge.new(_on_map().origin + Vector3.DOWN * down, _on_map().basis.x)
	edge.plunging = true
	return edge


func out() -> Vector3:
	return _on_map().basis.z


func _on_map() -> Transform3D:
	var at: Transform3D = get_parent().transform * transform
	# Always upright.
	var way := Vector3(at.basis.z.x, 0.0, at.basis.z.z).normalized()
	return Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), at.origin)


## Its face, three corners for every triangle.
func build(shape: CaveShape, spacing: float) -> CavePart:
	var part := CavePart.new(shape)
	var height := deep()
	part.color = MapClimb.COLOR if climbable else CavePart.ROCK
	var at := _on_map()
	var close := shape.near(at.origin + Vector3.DOWN * height / 2.0, height + CaveFloor.MOST)
	var rows := maxi(roundi(height / spacing), 1)
	# The same steps from the middle as the floors that meet it.
	# Only just into the rock, or it would come out again where a wall runs along with it.
	var grid := CaveFloor.Grid.new(at.basis.x * spacing, 0.02)
	for i in rows + 1:
		grid.add(at.origin + Vector3.DOWN * height * i / rows, close)
	grid.build(part, at.basis.z)
	return part


func state() -> Array:
	return [transform, height, climbable, floor_below]
