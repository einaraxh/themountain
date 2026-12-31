@tool
class_name MapPath
extends Path3D
## A trodden path, drawn along a line like a river (MapStream), as many as wanted in each map. Drag
## its points in the editor; their height means nothing. It is only paint, in stage 3, and it lies on
## the ground right under its line: never on what is above or below an edge beside it. It gets
## narrower at both ends until it is gone in the grass. Ramps get theirs by themselves.

## Metres between the places where it asks how high the ground is.
const EVERY := 0.5

@export_range(0.5, 8.0, 0.1) var width := 2.4


## Its line on the map, X and Z.
func line() -> PackedVector2Array:
	var found := PackedVector2Array()
	var long := curve.get_baked_length()
	var many := maxi(roundi(long / EVERY), 1)
	for i in many + 1:
		var p := transform * curve.sample_baked(long * i / many)
		found.append(Vector2(p.x, p.z))
	return found


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if get_parent() is PlatformMap else PackedStringArray(["A path belongs right under a map."])
