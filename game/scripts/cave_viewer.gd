extends "res://scripts/shore.gd"
## The model viewer for a cave (CaveLand): no lake, and whoever falls into a pit is put back on the
## last ledge or floor he stood on.


func _make_horizon() -> void:
	add_child(_horizon)


func _physics_process(_delta: float) -> void:
	if _outside or _busy or player.state == Player.State.FLY:
		return
	if player.global_position.y < land.pit_level:
		hud.say("The pit. Mind the edge.", 3.0)
		_put_back(player.place.bind(_dry))
	elif player.is_on_floor():
		for i in player.get_slide_collision_count():
			if land.is_ground(player.get_slide_collision(i).get_collider()):
				_dry = player.global_transform
