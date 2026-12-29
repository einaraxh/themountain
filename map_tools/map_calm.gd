extends RefCounted
## Where long curves have to keep away, those in an outline (Sway) and those in a height (Roll): from
## the river, that can't run uphill or close to a wall, and from ramps, climbs and bridges, that meet an
## edge at one exact place. Near them there is nothing of a curve, and it comes softly after that.

const Ramp := preload("res://map_tools/map_ramp_land.gd")
const Bridge := preload("res://map_tools/map_bridge.gd")
## Metres from each with nothing at all, and from there on until all of it is there.
const RIVER := Vector2(12.0, 28.0)
const RAMP := Vector2(6.0, 22.0)
const CLIMB := Vector2(6.0, 18.0)
const BRIDGE := Vector2(14.0, 24.0)

## Places on the map, and for each how far nothing and how far something is taken away.
var spots := PackedVector2Array()
var reaches := PackedVector2Array()


## In the editor it is asked for all the time, and one that is this old, in milliseconds, still does.
const FRESH := 300
static var _last: RefCounted
static var _of := 0
static var _when := 0


static func of(map: PlatformMap) -> RefCounted:
	if Engine.is_editor_hint() and _last and _of == map.get_instance_id() and Time.get_ticks_msec() - _when < FRESH:
		return _last
	var found := new()
	_last = found
	_of = map.get_instance_id()
	_when = Time.get_ticks_msec()
	for one in map.get_children():
		if one is MapStream and one.visible and one.curve:
			for p: Vector3 in one.curve.tessellate_even_length(4, 5.0):
				var at: Vector3 = one.transform * p
				found._add(Vector2(at.x, at.z), RIVER + Vector2.RIGHT * one.width / 2.0)
		elif one is Ramp and one.visible:
			for line in one.get_children():
				if line.has_method(&"points"):
					for p: Vector3 in line.points():
						found._add(Vector2(p.x, p.z), RAMP + Vector2.RIGHT * maxf(one.foot_width, one.head_width) / 2.0)
		elif one is Bridge and one.visible:
			for marker in one.get_children():
				if marker is Marker3D:
					var at: Vector3 = one.transform * marker.position
					found._add(Vector2(at.x, at.z), BRIDGE + Vector2.RIGHT * maxf(one.from_width, one.to_width) / 2.0)
		elif one is MapPlatform and one.visible:
			for climb in one.climbs():
				found._add(climb.place() + one._at(), CLIMB)
	return found


func _add(p: Vector2, reach: Vector2) -> void:
	spots.append(p)
	reaches.append(reach)


## 0 where nothing may move, 1 where all of it may.
func share(p: Vector2) -> float:
	var least := 1.0
	for i in spots.size():
		var far := p.distance_squared_to(spots[i])
		var all := reaches[i].x + reaches[i].y
		if far < all * all:
			least = minf(least, smoothstep(0.0, 1.0, (sqrt(far) - reaches[i].x) / reaches[i].y))
			if least <= 0.0:
				return 0.0
	return least
