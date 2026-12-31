class_name HookBow
extends Crossbow
## The crossbow of the quarry. It has nothing to do with spiders: whatever can be hit (HookTarget)
## near the middle of the screen gets the triangle, and the bolt goes there. He can use it hanging
## from the crane too, as long as he holds nothing.

## Degrees from the middle of the screen to what it still finds.
@export var finds_within := 5.0
@export var bolt_speed := 90.0


func _init() -> void:
	super()
	shot_range = 130.0
	alone_time = 1.6
	helped_time = 1.6
	reload_time = 1.6
	start_ammo = 10
	recoil = 0.0
	air_recoil = 0.0
	air_lift = 0.0


func can_aim() -> bool:
	var crane := player.hands.helm as HookCrane
	return super() or (crane != null and crane.held == null)


func can_shoot() -> bool:
	return can_aim() and not player.busy and (player.hands.helm != null or not player.hands.are_full())


func _pick() -> Node3D:
	var camera := get_viewport().get_camera_3d()
	var best: Node3D = null
	var best_angle := finds_within
	for one: HookTarget in get_tree().get_nodes_in_group(&"hook_targets"):
		var to := one.global_position - camera.global_position
		var angle := rad_to_deg(to.angle_to(-camera.global_basis.z))
		if angle < best_angle and to.length() < shot_range and one.ready_for.call(player) and _sees(one):
			best_angle = angle
			best = one
	return best


## From his chest, or his eyes, to just in front of it.
func _sees(one: Node3D) -> bool:
	for high: float in [0.2, 0.6]:
		var from := player.global_position + Vector3.UP * high
		var to := one.global_position + (from - one.global_position).normalized() * 0.8
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, ROCK, [player.get_rid()])).is_empty():
			return true
	return false


func _aimed_at() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var from := camera.global_position
	var to := from - camera.global_basis.z * shot_range
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, ROCK, [player.get_rid()]))
	return hit.position if hit else to


func _shoot() -> void:
	var stage := player.get_parent() as Node3D
	var from := muzzle.global_position
	var goal := target as HookTarget
	target = null
	var end := goal.global_position if goal else _aimed_at()
	Effects.play(stage, from, Effects.twang(), 1.2, 3.0)
	add_ammo(1) # He never runs out here.
	var bolt := _new_bolt()
	bolt.set_meta(&"no_look", true)
	stage.add_child(bolt)
	var way := (end - from).normalized()
	bolt.global_transform = Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.95 else Vector3.UP).scaled(Vector3.ONE * 1.6), from)
	var flight := bolt.create_tween()
	flight.tween_property(bolt, "global_position", end - way * 0.3, from.distance_to(end) / bolt_speed)
	flight.tween_callback(func() -> void:
		Effects.play(stage, end, Effects.clang() if goal else Effects.crack(), 0.9, 6.0)
		if goal:
			goal.struck.call())
	flight.tween_interval(6.0)
	flight.tween_callback(bolt.queue_free)
