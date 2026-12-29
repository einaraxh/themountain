extends RefCounted
## The height of a top with height targets (map_land.gd): what the map tools ask, from any thread.

## The land it lies on, if it follows any, with its own heights or level.
var under: RefCounted
## The level of a top without targets, or how much higher than what it follows.
var rest := 0.0
## For each target its place, how far it is full, how far it fades, and its height.
var places := PackedVector2Array()
var reaches := PackedVector2Array()
var highs := PackedFloat32Array()
## Long soft hills: metres up or down at most, how much of that there may be, on a grid, and its place.
var roll := 0.0
var noise: FastNoiseLite
var shares := PackedFloat32Array()
var corner := Vector2.ZERO
var cell := 6.0
var wide := 0
var low := 0.0
var top := 0.0
## What a ramp has (map_rise_heights.gd), and land never does.
var fall := 0.0
var rails := PackedVector2Array()


func add(place: Vector2, full: float, fade: float, high: float) -> void:
	places.append(place)
	reaches.append(Vector2(full, maxf(fade, 0.01)))
	highs.append(high)


func close() -> void:
	low = rest + (under.low if under else 0.0) - roll
	top = rest + (under.top if under else 0.0) + roll
	for high in highs:
		low = minf(low, high)
		top = maxf(top, high)


func at(p: Vector2) -> float:
	var height: float = rest + (under.at(p) if under else 0.0)
	if roll > 0.0:
		height += clampf(noise.get_noise_2d(p.x, p.y) * 1.4, -1.0, 1.0) * roll * _share(p)
	for i in places.size():
		height = lerpf(highs[i], height, smoothstep(0.0, 1.0, (p.distance_to(places[i]) - reaches[i].x) / reaches[i].y))
	return height


func _share(p: Vector2) -> float:
	var on := (p - corner) / cell
	var x := clampi(floori(on.x), 0, wide - 2)
	var z := clampi(floori(on.y), 0, shares.size() / wide - 2)
	var i := z * wide + x
	var by := Vector2(clampf(on.x - x, 0.0, 1.0), clampf(on.y - z, 0.0, 1.0))
	return lerpf(lerpf(shares[i], shares[i + 1], by.x), lerpf(shares[i + wide], shares[i + wide + 1], by.x), by.y)


func is_way(_p: Vector2) -> bool:
	return false


func state() -> Array:
	return [rest, places, reaches, highs, roll, noise.frequency if noise else 0.0, shares, under.state() if under else []]
