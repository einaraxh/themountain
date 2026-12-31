@tool
class_name CaveOpening
extends Path3D
## The outline of a cave's mouth, drawn on the wall of a CaveFace: a closed curve in X and Y. Let it go
## down below the ground. From here to Funnel metres into the rock it turns into the shape of the
## tunnel, whose curve should begin at the wall.

@export var funnel := 8.0


## The outline as the wall sees it, finely divided.
func line() -> PackedVector2Array:
	var found := PackedVector2Array()
	if curve == null or curve.point_count < 3:
		return found
	var length := curve.get_baked_length()
	var many := clampi(roundi(length / 0.8), 12, 60)
	for i in many:
		var p := transform * curve.sample_baked(length * i / many, true)
		found.append(Vector2(p.x, p.y))
	return found


func state() -> Array:
	return [transform, funnel, line()]


func _get_configuration_warnings() -> PackedStringArray:
	return [] if get_parent() is CaveFace else PackedStringArray(["An opening belongs under a CaveFace, whose wall it is in."])
