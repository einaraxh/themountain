@tool
class_name MapHalfLedge
extends Node3D
## Put under a platform marked To Be Smoothed: here its edge stays a ledge in the slope, and gets
## lower and lower to both sides until it melts into the grass. So there are two ways up, by
## the slope or straight up the ledge. Move it to the edge; the nearest place on it counts.

## Metres where it is a full ledge, the height of a grab.
@export_range(0.0, 60.0, 0.5) var length := 8.0
## Metres on each side where it melts away.
@export_range(1.0, 40.0, 0.5) var fade := 10.0


## Places along the edge, on the platform's own outline: X, how much of a ledge (0 to 1), Z.
func line(outline: PackedVector2Array, every: float) -> PackedVector3Array:
	var walk := OutlineWalk.new(outline)
	var middle := walk.nearest(Vector2(position.x, position.y))
	var reach := length / 2.0 + fade
	var found := PackedVector3Array()
	for place in walk.places(middle - reach, middle + reach, every):
		var at := walk.at(place)
		found.append(Vector3(at.x, smoothstep(0.0, 1.0, minf((reach - absf(place - middle)) / fade, 1.0)), at.y))
	return found
