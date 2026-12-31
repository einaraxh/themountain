class_name ScreenPointer
extends RefCounted
## A spot on the screen that the mouse moves over the rock while the view stands still.
## Everything the dwarf builds is placed with it.

## Where it is, in pixels.
var at := Vector2.ZERO

var _player: Player


func _init(player: Player) -> void:
	_player = player


## Puts it on something in the world.
func put_on(point: Vector3) -> void:
	at = on_screen(point)


func on_screen(point: Vector3) -> Vector2:
	var camera := _player.get_viewport().get_camera_3d()
	var screen := _player.get_viewport().get_visible_rect().size
	return screen / 2.0 if camera.is_position_behind(point) else camera.unproject_position(point).clamp(Vector2.ZERO, screen)


## What the camera sees there, right through the dwarf.
func rock(point := at, far := 60.0) -> Dictionary:
	var camera := _player.get_viewport().get_camera_3d()
	return _player.probe(camera.project_ray_origin(point), camera.project_ray_normal(point) * far)


func move(motion: Vector2) -> void:
	at = (at + motion).clamp(Vector2.ZERO, _player.get_viewport().get_visible_rect().size)


## The rock on the way from `middle`, a point in the world that is surely in reach, to where
## it points, as far as `in_reach` accepts it. Empty if there is none.
func rock_towards(in_reach: Callable, middle: Vector3) -> Dictionary:
	var there := rock()
	if in_reach.call(there):
		return there
	var from := on_screen(middle)
	var best := rock(from)
	if not in_reach.call(best):
		return {}
	# Halve the way there until the edge is found.
	var inside := 0.0
	var outside := 1.0
	for i in 12:
		var share := (inside + outside) / 2.0
		var hit := rock(from.lerp(at, share))
		if in_reach.call(hit):
			inside = share
			best = hit
		else:
			outside = share
	return best
