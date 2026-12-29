@tool
class_name MapSeam
extends Path3D
## A line that the ground of a MapArea has to meet, with a height at every point. Put it under the
## area, and draw it along the area's outline or inside it. Straight or bent, it is divided into
## even stretches.

## How close the edge of a platform has to be to be meant, and how much of the line has to be.
const CLOSE := 2.0
const MOST_OF_IT := 0.8

## Lies on the edge of the platform it is drawn along, if there is one at about its height, point
## for point. Off, it stays exactly as drawn.
@export var on_edges := true

## The platform whose edge it lies on, if any. Found by `line`.
var platform: MapPlatform


## Its points on the map.
func line(map: PlatformMap) -> PackedVector3Array:
	platform = null
	var drawn := PackedVector3Array()
	var place := (get_parent() as Node3D).transform * transform
	var long := curve.get_baked_length() if curve else 0.0
	if long < 0.1:
		return drawn
	var many := maxi(roundi(long / map.spacing), 1)
	for k in many + 1:
		drawn.append(place * curve.sample_baked(long * k / many))
	if on_edges:
		for one in map.platforms():
			var found := _along(one, drawn)
			if not found.is_empty():
				platform = one
				return found
	return drawn


## The stretch of a platform's edge that runs along a line, or nothing.
static func _along(one: MapPlatform, drawn: PackedVector3Array) -> PackedVector3Array:
	var found := PackedVector3Array()
	if not one.solid:
		return found
	var walk := OutlineWalk.new(one.outline())
	var near := 0
	for p in drawn:
		var flat := Vector2(p.x, p.z)
		if absf(p.y - one.top) < 1.0 and walk.at(walk.nearest(flat)).distance_to(flat) < CLOSE:
			near += 1
	if near < drawn.size() * MOST_OF_IT:
		return found
	var from := walk.nearest_corner(walk.nearest(Vector2(drawn[0].x, drawn[0].z)))
	var to := walk.nearest_corner(walk.nearest(Vector2(drawn[-1].x, drawn[-1].z)))
	# The way round that passes the middle of the line.
	var half := drawn[drawn.size() / 2]
	var middle := walk.nearest(Vector2(half.x, half.z))
	var ahead := fposmod(to - from, walk.length)
	if fposmod(middle - from, walk.length) > ahead:
		ahead -= walk.length
	for place in walk.places(from, from + ahead, INF):
		var p := walk.at(place)
		found.append(Vector3(p.x, one.top, p.y))
	return found


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if get_parent() is MapArea else PackedStringArray(["A seam belongs under the MapArea that has to meet it."])
