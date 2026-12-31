class_name HealthBars
extends Control
## A small bar over every enemy that has been hurt but not yet killed. Works for
## anything in the group `enemies` with the properties `health` and `toughness`.

## For each point of health.
const WIDTH := 17.0
const HEIGHT := 7.0
## With more health than this, a line stands for five points.
const FEW := 6
const BACK := Color(0.05, 0.07, 0.12, 0.75)
const FILL := Color(0.93, 0.27, 0.22)

## Above the enemy's feet, in metres.
@export var height := 1.15
@export var furthest := 25.0

## What each bar showed a moment ago, by enemy, so a loss drains away in white.
var _shown := {}


func _process(delta: float) -> void:
	var still := {}
	for enemy in _hurt():
		var id := enemy.get_instance_id()
		var share := float(enemy.get(&"health")) / full_health(enemy)
		still[id] = move_toward(_shown.get(id, 1.0), share, delta * 1.2)
	if not still.is_empty() or not _shown.is_empty():
		queue_redraw()
	_shown = still


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for enemy in _hurt():
		var over := enemy.get_global_transform_interpolated().origin + Vector3.UP * (height + extra_height(enemy))
		if camera.is_position_behind(over) or not _in_sight(camera.global_position, over):
			continue
		var full := full_health(enemy)
		var share := float(enemy.get(&"health")) / full
		var in_tens: bool = full > FEW
		var size := Vector2(26.0 + full * 1.6 if in_tens else WIDTH * full, HEIGHT)
		var parts := roundi(full / 5.0) if in_tens else full
		var corner := (camera.unproject_position(over) - size / 2.0).round()
		draw_rect(Rect2(corner - Vector2.ONE * 2.0, size + Vector2.ONE * 4.0), BACK)
		draw_rect(Rect2(corner, Vector2(size.x * _shown.get(enemy.get_instance_id(), share), size.y)), Color.WHITE)
		draw_rect(Rect2(corner, Vector2(size.x * share, size.y)), FILL)
		for i in range(1, parts):
			var x := roundf(size.x * i / parts)
			draw_line(corner + Vector2(x, 0), corner + Vector2(x, size.y), BACK, 2.0)


## Big ones say how much further up it has to be.
static func extra_height(enemy: Node3D) -> float:
	var extra: Variant = enemy.get(&"extra_height")
	return extra if extra != null else 0.0


## The size of an enemy says how much it can take, unless it says so itself.
static func full_health(enemy: Node3D) -> int:
	var own: Variant = enemy.get(&"full_health")
	if own != null and own > 0:
		return own
	var size: Variant = enemy.get(&"toughness")
	return size if size != null else 1


func _hurt() -> Array[Node3D]:
	var found: Array[Node3D] = []
	var camera := get_viewport().get_camera_3d()
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		var health: Variant = enemy.get(&"health")
		if camera and health != null and health > 0 and health < full_health(enemy) \
				and enemy.global_position.distance_to(camera.global_position) < furthest:
			found.append(enemy)
	return found


func _in_sight(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, Gun.ROCK | Gun.TIMBER)
	return get_viewport().world_3d.direct_space_state.intersect_ray(ray).is_empty()
