class_name Blunderbuss
extends Gun
## Point it at the crowd. Everything inside the cone goes, unless rock or timber is
## in the way. No targeting: it fires where the camera looks. One load of
## powder at a time, and it takes a while to stuff in the next.

## Full width of the cone in degrees.
@export_range(5.0, 180.0) var cone_angle := 60.0


func _shoot() -> void:
	var forward := _view_direction()
	_kick_back(forward)

	var stage := player.get_parent() as Node3D
	var at := muzzle.global_position
	Effects.play(stage, at, Effects.boom())
	Effects.flash(stage, at, Color(1.0, 0.75, 0.35), 12.0)
	Effects.cone(stage, player.global_position + Vector3.DOWN * 0.2, forward, shot_range, cone_angle)
	Effects.muzzle(stage, at, forward, 4.0, cone_angle * 0.8, 110)

	for enemy in _enemies_in_range():
		var to := (enemy.global_position - player.global_position) * Vector3(1, 0, 1)
		if rad_to_deg(to.angle_to(forward)) <= cone_angle / 2.0 and _clear_path(enemy):
			_hit(enemy, Splatter.Kind.BLAST)
