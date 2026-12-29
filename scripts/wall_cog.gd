class_name WallCog
extends Cog
## The cog on the wall. It can never be lost: from anywhere it cannot lie it comes back to
## the last place where it did.

var _home := Vector3.INF


func _physics_process(_delta: float) -> void:
	if not is_lying():
		return
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 0.6, 5)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_home = global_position
	elif _home != Vector3.INF:
		global_position = _home
