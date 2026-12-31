class_name HighScenes
extends BasinScenes
## The first look at the high basin, and the ride that ends the act.

var _lift: CargoLift
## Where he stands on the platform. Nothing else moves him while the view is elsewhere.
var _stands := Vector3.ZERO


func opening() -> void:
	_begin()
	_title("Dwarf & Son", "Act 1: the high basin", 1.4, 4.6)
	var spots: Array[Vector3] = [Vector3(-104, 62, 74), Vector3(-40, 34, 46), Vector3(-10, 9, 14)]
	var looks: Array[Vector3] = [Vector3(130, 60, -90), Vector3(30, 26, -80), Vector3(0, 6, -40)]
	_playing.tween_method(_fly.bind(spots, looks, true), 0.0, 1.0, FIRST_TIME)
	_playing.tween_callback(_end)


## Beside the platform as it leaves the wall, over the basin, and past the arch.
func ride(lift: CargoLift, minutes: int) -> void:
	_begin()
	_lift = lift
	_stands = lift.to_local(basin.player.global_position)
	_title("The lift runs", "%d %s, and the first load is two dwarves." % [minutes, "minute" if minutes == 1 else "minutes"], 7.0, 6.0, 0.55)
	_playing.tween_method(_beside.bind(lift), 0.0, 1.0, 17.0)
	_playing.tween_callback(_end)


func _physics_process(_delta: float) -> void:
	if _lift and is_playing():
		basin.player.global_position = _lift.to_global(_stands)


func _beside(share: float, lift: CargoLift) -> void:
	var t := smoothstep(0.0, 1.0, share)
	var middle := lift.get_global_transform_interpolated().origin
	var away := Vector3(-5, 6, 16).lerp(Vector3(16, 9, 5), t)
	if share > 0.8:
		away = away.lerp(Vector3(10, 12, 14), smoothstep(0.8, 1.0, share))
	var at := middle + away
	var look := middle.lerp(middle + Vector3(-60, -14, -30), 0.18 * sin(t * PI)) + Vector3.UP * 1.0
	_camera.global_transform = Transform3D(Basis.looking_at(look - at, Vector3.UP), at)
