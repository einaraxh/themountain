extends Node3D
## Sets everything under it down on the land when the map starts, wherever that is now. Things
## can be moved about on the map without minding their height, also after the land has changed.
## What would end up in water is taken away.

const DRY := 0.1


func _ready() -> void:
	var land := owner.get_node(^"Land") as ModelLand
	for thing: Node3D in get_children():
		var at := thing.global_position
		var height := land.surface(at.x, at.z)
		if height < DRY and not absf(height) < 0.01:
			push_warning("%s stands in water" % thing.name)
			thing.queue_free()
			continue
		thing.global_position.y = height
