extends "res://scripts/shore.gd"
const BakedLand = preload("res://scripts/baked_layer_land.gd")


func _physics_process(delta: float) -> void:
	var baked := land as BakedLand
	var local: Vector3 = baked.cave_to_world.affine_inverse() * player.global_position
	var in_cave := baked.cave_bounds.has_point(local)
	_horizon.visible = _outside or not in_cave
	if not in_cave:
		super(delta)
		return
	if _outside or _busy or player.state == Player.State.FLY:
		return
	if local.y < 12.0:
		hud.say("The pit. Mind the edge.", 3.0)
		_put_back(player.place.bind(_dry))
	elif player.is_on_floor():
		for i in player.get_slide_collision_count():
			var body := player.get_slide_collision(i).get_collider() as Node
			if body and body.is_in_group(&"cave_floor"):
				_dry = player.global_transform
				break
