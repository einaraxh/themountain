extends "res://scripts/shore.gd"


func _ready() -> void:
	_yaw = 0.0
	_pitch = -0.83
	super()
	# Keep J assigned to the slope comparison in this showroom.
	$LayersCave.set_process_unhandled_key_input(false)
	$ShapedCave.set_process_unhandled_key_input(false)
	player.place(Transform3D(Basis.IDENTITY, Vector3(132, 41.5, 15)))
	_dry = player.global_transform
	_pin.position = player.position + Vector3.UP * 4.5


func _make_horizon() -> void:
	add_child(_horizon)
