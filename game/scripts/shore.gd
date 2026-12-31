extends Segment
## A map as a model to turn around and look at from outside, and to step into at full
## size. Both are the same blocks: what changes is the camera. A menu in the corner
## changes the map.

## To add a map: a script that extends ModelLand, a scene like shore.tscn with it on
## Land, and a line here.
const MAPS: Array[Dictionary] = [
	{"title": "The shore", "scene": "res://scenes/shore.tscn"},
	{"title": "The high basin", "scene": "res://scenes/high_basin.tscn"},
	{"title": "Act 1 concept", "scene": "res://scenes/act1_concept.tscn"},
	{"title": "Act 1 stage 1", "scene": "res://scenes/act_1_stage_1.tscn"},
	{"title": "The spider cave", "scene": "res://scenes/spider_cave.tscn"},
	{"title": "Spider cave, stage 2", "scene": "res://scenes/spider_hall.tscn"},
	{"title": "The quarry", "scene": "res://scenes/quarry_cut.tscn"},
	{"title": "Cave engine test", "scene": "res://scenes/cave_test.tscn"},
	{"title": "Terrain showroom", "scene": "res://scenes/terrain_showroom.tscn"},
]

@export var turn_speed := 0.006
@export var zoom_limits := Vector2(12.0, 1000.0)
@export var start_distance := 640.0
## What the camera turns around at first.
@export var start_focus := Vector3(50, 45, -75)
## Begins as the dwarf, at this place, instead of with the model from outside.
@export var on_foot := false
@export var start_place := Vector3.ZERO
@export_range(-180.0, 180.0) var start_turn := 0.0
@export var lake_color := Color(0.22, 0.46, 0.60)

static var HELP := "Drag: turn     Wheel: zoom     Right-drag: move     Double-click: walk from there     Tab: walk as the dwarf     L: names and marks     1-%d: map" % MAPS.size()
const SHADOWS_CLOSE := 140.0

var _outside := true
var _yaw := -0.35
var _pitch := -0.62
var _distance := 0.0
var _focus := Vector3.ZERO
var _eye := Camera3D.new()
var _pin := MeshInstance3D.new()
var _names := Node3D.new()
var _panel := CanvasLayer.new()
var _horizon := MeshInstance3D.new()
## The last place he stood with dry boots.
var _dry := Transform3D.IDENTITY
var _look_before := 0

@onready var land: ModelLand = $Land
## Only the oldest models have one. New maps never do.
@onready var sun := get_node_or_null(^"Sun") as DirectionalLight3D
@onready var air: Environment = $WorldEnvironment.environment


func _ready() -> void:
	# Plain colours for a rough model, whichever style is picked for the other places.
	_look_before = Look.current
	Look.current = _plain_look()
	super()
	var arrival := get_node_or_null("Arrivals/%s" % arrive_at) as Marker3D if arrive_at else null
	if arrival == null:
		player.place(Transform3D(Basis.IDENTITY, Vector3(0, land.surface(0, -3) + 1.2, -3)))
	_dry = player.global_transform
	_distance = start_distance
	_focus = start_focus
	_eye.far = 4000.0
	_eye.fov = 45.0
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_eye)
	_make_pin()
	_make_names()
	_make_panel()
	_make_horizon()
	if on_foot and arrival == null:
		player.place(Transform3D(Basis(Vector3.UP, deg_to_rad(start_turn)), start_place + Vector3.UP * 1.2))
		player.visual.rotation.y = deg_to_rad(start_turn)
		_dry = player.global_transform
	_show_outside(not on_foot and arrival == null)


func _exit_tree() -> void:
	# Unless another style was picked while here.
	if Look.current == _plain_look():
		Look.current = _look_before


static func _plain_look() -> int:
	for i in Look.LOOKS.size():
		if Look.LOOKS[i].title == "Clean low-poly":
			return i
	return 0


func _show_outside(outside: bool) -> void:
	_outside = outside
	# The dwarf stands still while he is only a figure in the model.
	player.process_mode = PROCESS_MODE_DISABLED if outside else PROCESS_MODE_INHERIT
	rig.process_mode = player.process_mode
	hud.visible = not outside
	_panel.visible = outside
	_pin.visible = outside
	_show_names(outside)
	_horizon.visible = not outside
	air.background_mode = Environment.BG_COLOR if outside else Environment.BG_SKY
	air.fog_enabled = not outside
	if sun:
		sun.directional_shadow_max_distance = 1400.0 if outside else SHADOWS_CLOSE
	if outside:
		_eye.make_current()
		player.visual.visible = true
		_pin.global_position = player.global_position + Vector3.UP * 4.5
	else:
		rig.camera.make_current()
		rig.snap_behind()
		hud.say("Tab: back to the model", 4.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if outside else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_TAB:
		_show_outside(not _outside)
	elif not _outside:
		super(event)
	elif event is InputEventMouseMotion:
		_drag(event)
	elif event is InputEventMouseButton and event.pressed:
		_click(event)
	elif key and key.pressed and key.physical_keycode == KEY_L:
		_show_names(not _names.visible)
	elif key and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + MAPS.size():
		open_map(key.physical_keycode - KEY_1)
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"restart") or event.is_action_pressed(&"toggle_help"):
		super(event)


func open_map(index: int) -> void:
	var scene: String = MAPS[index].scene
	if _busy or scene == scene_file_path:
		return
	_busy = true
	arrive_at = &""
	# What was hammered into one map has no place in the next.
	RopeBase.forget_all()
	Zipline.forget_all()
	get_tree().change_scene_to_file(scene)


func _show_names(shown: bool) -> void:
	_names.visible = shown
	if land.marks:
		land.marks.visible = shown


func _drag(motion: InputEventMouseMotion) -> void:
	if motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw -= motion.relative.x * turn_speed
		_pitch = clampf(_pitch - motion.relative.y * turn_speed, -1.5, -0.04)
	elif motion.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		var move := Vector3(-motion.relative.x, 0, -motion.relative.y).rotated(Vector3.UP, _yaw)
		_focus = (_focus + move * _distance * 0.0011).limit_length(300.0)


func _click(click: InputEventMouseButton) -> void:
	match click.button_index:
		MOUSE_BUTTON_WHEEL_UP: _distance = maxf(_distance / 1.12, zoom_limits.x)
		MOUSE_BUTTON_WHEEL_DOWN: _distance = minf(_distance * 1.12, zoom_limits.y)
		MOUSE_BUTTON_LEFT:
			if click.double_click:
				_step_in_at(click.position)


func _step_in_at(point: Vector2) -> void:
	var from := _eye.project_ray_origin(point)
	var ray := PhysicsRayQueryParameters3D.create(from, from + _eye.project_ray_normal(point) * 2000.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	# Not in the lake, and not on the side of a cliff.
	if hit.is_empty() or hit.position.y < -0.3 or hit.normal.y < 0.7:
		return
	var inland := Basis(Vector3.UP, _yaw)
	player.place(Transform3D(inland, hit.position + Vector3.UP * 0.8))
	player.visual.rotation.y = _yaw
	_dry = player.global_transform
	_show_outside(false)


func _process(_delta: float) -> void:
	if not _outside:
		return
	# The menu takes the mouse when it closes.
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var turned := Basis.from_euler(Vector3(_pitch, _yaw, 0))
	_eye.global_transform = Transform3D(turned, _focus + turned.z * _distance)


func _physics_process(_delta: float) -> void:
	if _outside or _busy or player.state == Player.State.FLY:
		return
	var feet := player.global_position + Vector3.DOWN * Player.HALF_HEIGHT
	if land.river_depth(feet) > 1.0:
		hud.say("The river takes no passengers.", 3.0)
		_put_back(player.place.bind(_dry))
	elif player.global_position.y < -0.75:
		hud.say("Too deep. Dwarves do not float.", 3.0)
		_put_back(player.place.bind(_dry))
	elif player.is_on_floor() and feet.y > 0.0 and land.river_depth(feet) < 0.1:
		_dry = player.global_transform


## An arrow over the dwarf, who is hard to find from this far.
func _make_pin() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 1.3
	cone.bottom_radius = 0.0
	cone.height = 3.0
	cone.radial_segments = 6
	_pin.mesh = cone
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(1.0, 0.45, 0.12)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pin.material_override = paint
	_pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pin)


func _make_names() -> void:
	add_child(_names)
	var spots := land.places()
	for title: String in spots:
		var text := Label3D.new()
		text.text = title
		text.position = spots[title]
		text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		text.fixed_size = true
		text.no_depth_test = true
		text.pixel_size = 0.0008
		text.font_size = 34
		text.outline_size = 10
		text.outline_modulate = Color(0.08, 0.1, 0.2, 0.9)
		_names.add_child(text)


func _make_panel() -> void:
	add_child(_panel)
	var about := Menu.label(land.about(), 20, Menu.SOFT)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	about.position = Vector2(24, 18)
	_panel.add_child(about)
	_panel.add_child(_map_menu())
	var help := Menu.label(HELP, 18, Menu.SOFT)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 18)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.add_child(help)


func _map_menu() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", Ui.panel(22.0))
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 8)
	list.add_child(Ui.label("Maps", 28, Ui.BONE))
	for i in MAPS.size():
		if MAPS[i].scene == "res://scenes/act_1_stage_1.tscn":
			var development := Ui.button(Menu.ACT_1_DEVELOPMENT, _open_act_1_development)
			development.focus_mode = Control.FOCUS_NONE
			list.add_child(development)
			continue
		if MAPS[i].scene == "res://scenes/spider_hall.tscn":
			continue
		var item := Ui.button(MAPS[i].title, open_map.bind(i))
		Ui.style(item, MAPS[i].scene == scene_file_path)
		# The keys belong to the model, not to the buttons.
		item.focus_mode = Control.FOCUS_NONE
		item.custom_minimum_size.x = 230
		list.add_child(item)
	frame.add_child(list)
	frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	frame.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return frame


func _open_act_1_development() -> void:
	add_child(Menu.over_the_game(Menu.Page.ACT_1_DEVELOPMENT))


## Seen from inside, the lake goes on to the horizon.
func _make_horizon() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 6000.0
	_horizon.mesh = sheet
	_horizon.position.y = -0.25
	var water := StandardMaterial3D.new()
	water.albedo_color = lake_color
	_horizon.material_override = water
	_horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_horizon.set_meta(&"no_look", true)
	add_child(_horizon)
