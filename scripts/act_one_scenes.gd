class_name ActOneScenes
extends BasinScenes
## The first look at the basin: down over the lake, past the lift, and in behind him.


func opening() -> void:
	_begin()
	_title("Dwarf & Son", "Act 1: the high basin", 1.4, 4.6)
	var spots: Array[Vector3] = [Vector3(-104, 62, 74), Vector3(-40, 34, 46), Vector3(-10, 9, 14)]
	var looks: Array[Vector3] = [Vector3(130, 50, -90), Vector3(30, 26, -80), Vector3(0, 6, -40)]
	_playing.tween_method(_fly.bind(spots, looks, true), 0.0, 1.0, FIRST_TIME)
	_playing.tween_callback(_end)
