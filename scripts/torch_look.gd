extends Look
## The usual styles, with torches in the light on figures.

const TorchBaker := preload("res://scripts/torch_baker.gd")


func _bake_and_dress() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree() and _look.surface == "baked" and _baker == null:
		_baker = TorchBaker.new(_stage, player, _look.lamps)
		_dress_all()
		dressed.emit()
