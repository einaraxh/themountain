extends RefCounted
## The height of a top that follows a line (map_rise.gd): what the map tools ask, from any thread.

const HAIR := 0.001

var flat := PackedVector2Array()
var high := PackedFloat32Array()
var soft := true
## Metres along the line to each point, and in all.
var along := PackedFloat32Array()
var long := 0.0
var low := INF
var top := -INF
## For a ramp: half its width at the foot and at the head, and how much its sides fall for each metre
## out from there. 0 for land, that goes on level to the sides.
var foot_half := 0.0
var head_half := 0.0
var fall := 0.0
## For a ramp: points along both sides of the way, that its surface has corners in.
var rails := PackedVector2Array()


func _init(points: PackedVector3Array, is_soft: bool) -> void:
	soft = is_soft
	for p in points:
		var at := Vector2(p.x, p.z)
		if not flat.is_empty():
			long += flat[-1].distance_to(at)
		flat.append(at)
		high.append(p.y)
		along.append(long)
		low = minf(low, p.y)
		top = maxf(top, p.y)


## Metres along the line to the place nearest to this one, and how far off it is.
func nearest(p: Vector2) -> Vector2:
	var best := INF
	var place := 0.0
	for i in range(1, flat.size()):
		var way := flat[i] - flat[i - 1]
		var share := clampf((p - flat[i - 1]).dot(way) / maxf(way.length_squared(), HAIR), 0.0, 1.0)
		var off := p.distance_squared_to(flat[i - 1] + way * share)
		if off < best:
			best = off
			place = lerpf(along[i - 1], along[i], share)
	return Vector2(place, sqrt(best))


func height_along(place: float) -> float:
	var i := clampi(along.bsearch(place), 1, along.size() - 1)
	var share := clampf((place - along[i - 1]) / maxf(along[i] - along[i - 1], HAIR), 0.0, 1.0)
	return lerpf(high[i - 1], high[i], smoothstep(0.0, 1.0, share) if soft else share)


## Half the width of a ramp there. It opens out at the foot.
func half_along(place: float) -> float:
	var share := 1.0 - clampf(place / maxf(long, HAIR), 0.0, 1.0)
	return lerpf(head_half, foot_half, share * share)


func at(p: Vector2) -> float:
	var on := nearest(p)
	var height := height_along(on.x)
	return height - maxf(on.y - half_along(on.x), 0.0) * fall if fall > 0.0 else height


## Whether this is where one walks on a ramp, and not its side.
func is_way(p: Vector2) -> bool:
	var on := nearest(p)
	return fall > 0.0 and on.y <= half_along(on.x) + 0.1


func state() -> Array:
	return [flat, high, soft, foot_half, head_half, fall]
