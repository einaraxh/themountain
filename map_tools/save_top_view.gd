extends SceneTree
## Saves pictures of maps from straight above (MapPicture), from a terminal:
##   godot --path . -s map_tools/save_top_view.gd -- maps/act_1.tscn maps/bluff.tscn stage=1 layers
## Without a stage each map is shown as it is saved. With "layers" the slopes are left out.


func _initialize() -> void:
	await process_frame
	var stage := 0
	var with_slopes := true
	var files: Array[String] = []
	for word in OS.get_cmdline_user_args():
		if word.begins_with("stage="):
			stage = word.trim_prefix("stage=").to_int()
		elif word == "layers":
			with_slopes = false
		else:
			files.append(word)
	if files.is_empty():
		print("Which map? For example: -- maps/act_1.tscn stage=1")
	for file in files:
		var map := (load("res://" + file.trim_prefix("res://")) as PackedScene).instantiate() as PlatformMap
		root.add_child(map)
		for path in await MapPicture.save(map, stage, with_slopes):
			print("Saved ", path)
		map.queue_free()
	quit()
