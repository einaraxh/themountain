@tool
class_name MapPicture
extends SubViewport
## Takes pictures of a map from straight above, without perspective, so that everything has its true
## place and size. There are two of each: a plain one to draw on, and one with notes (MapNotes): a
## grid in metres, names, heights and the kinds of ledges.
##
## Use the button "Save top view" on the root of a map (PlatformMap), or from a terminal:
##   godot --path . -s map_tools/save_top_view.gd -- maps/act_1.tscn stage=1
## They end up in map_pictures/ beside the maps.

const FOLDER := "res://map_pictures"
## Pixels for each metre, and the most a picture may be along its longer side.
const FINE := 10.0
const MOST := 4096
## Pixels round the map, where the numbers of the grid stand.
const MARGIN := 110
const HEIGHT := 500.0
const BACKGROUND := Color(0.10, 0.12, 0.17)

## Pixels for each metre in this one, and what of the map it shows.
var scaled := FINE
var shows := Rect2()

var _map: PlatformMap
var _camera := Camera3D.new()


## Saves both pictures and gives their paths. `of` is not changed, and has to be in a tree. A `stage`
## of 0 is the one it has. `with_slopes` false shows the layers that the slopes are made of.
static func save(of: PlatformMap, stage := 0, with_slopes := true) -> PackedStringArray:
	var picture := MapPicture.new()
	picture._map = of.duplicate()
	if stage > 0:
		picture._map.stage = stage
	for one in picture._map.get_children():
		if one is MapSlopes:
			one.smoothed = one.smoothed and with_slopes
	of.get_tree().root.add_child(picture)
	var file := of.scene_file_path.get_file().get_basename() if of.scene_file_path else String(of.name).to_snake_case()
	var saved := await picture._take("%s_stage_%d%s" % [file, picture._map.stage, "" if with_slopes else "_layers"])
	picture.queue_free()
	return saved


func _take(title: String) -> PackedStringArray:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_map.transform = Transform3D.IDENTITY
	add_child(_map)
	for one in _map.platforms():
		if one.solid:
			shows = one.bounds() if not shows.has_area() else shows.merge(one.bounds())
	scaled = minf(FINE, (MOST - MARGIN * 2) / maxf(shows.size.x, shows.size.y))
	size = Vector2i((shows.size * scaled).floor()) + Vector2i.ONE * MARGIN * 2
	_look_down()
	# Thin ropes would hardly be seen from here: MapNotes draws the ledges instead.
	for one in _map.get_children():
		if one is LedgeRopes or one is BaseRopes or one is RuleMarks:
			one.hide()
	_map.lined = false
	if _map.finish and not _map.finish.is_shaded and not Engine.is_editor_hint():
		await _map.finish.shaded
	var folder := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(folder)
	# So that Godot doesn't take them for parts of the game.
	FileAccess.open(folder.path_join(".gdignore"), FileAccess.WRITE)
	var saved := PackedStringArray()
	var notes := MapNotes.new(_map, self, title)
	add_child(notes)
	for with_notes: bool in [false, true]:
		notes.has_words = with_notes
		# Flat layers say nothing without their edges. The finished look does.
		notes.visible = with_notes or _map.stage < 3
		notes.queue_redraw()
		for i in 4:
			await RenderingServer.frame_post_draw
		var path := folder.path_join(title + ("_notes.png" if with_notes else ".png"))
		if get_texture().get_image().save_png(path) == OK:
			saved.append(path)
	return saved


func _look_down() -> void:
	var middle := shows.get_center()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = size.y / scaled
	_camera.near = 1.0
	_camera.far = HEIGHT * 2.0
	# North, into the land, is up.
	_camera.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(middle.x, HEIGHT, middle.y))
	# The same soft light from everywhere as in the maps, and no sun.
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = BACKGROUND
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.78, 0.81, 0.84)
	air.ambient_light_energy = 1.25
	_camera.environment = air
	add_child(_camera)
	_camera.make_current()


## Where a place on the map is in the picture.
func on_picture(p: Vector2) -> Vector2:
	return Vector2(size) / 2.0 + (p - shows.get_center()) * scaled
