@tool
extends Path3D
## Put this line under a platform, and the platform's top is no longer level: it follows the line.
## Each point of the line has its own height on the map, and every place on the top gets the height of
## the nearest place on the line. Past its ends the top goes on level. The platform's Top is then only
## the highest it gets, and is set by itself.
##
## MapPlatform finds it by its script. A ramp of its own (map_ramp_land.gd) has one too.

## Eases in and out between every two points, for land. Off, it is as steep all the way, for ramps.
@export var soft := true

const Heights := preload("res://map_tools/map_rise_heights.gd")


## The points on the map, with their heights.
func points() -> PackedVector3Array:
	var found := PackedVector3Array()
	if curve == null or curve.point_count < 2:
		return found
	var place := (get_parent() as Node3D).transform * transform
	for p in curve.tessellate_even_length(5, 2.0) if not soft else _corners():
		found.append(place * p)
	return found


func _corners() -> PackedVector3Array:
	var found := PackedVector3Array()
	for i in curve.point_count:
		found.append(curve.get_point_position(i))
	return found


func heights() -> Heights:
	var all := points()
	return Heights.new(all, soft) if all.size() > 1 else null


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if get_parent() is MapPlatform or get_parent() is MapArea else PackedStringArray(["It belongs under the platform whose top has to follow it."])
