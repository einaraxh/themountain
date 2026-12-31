extends CanvasLayer
## What the boxes for testing have in common: a key opens and closes it, Esc closes it too,
## the game waits meanwhile, and a dot shows the middle of the view. Used by dev_info.gd and
## dev_spawn.gd. To make another: extend this, give super() a key, build it in _fill(), and
## add it in segment.gd.
## No class_name: then it works without Godot having scanned the folder first.

## How far it looks, in metres.
const SIGHT := 4000.0
## Everything but the invisible slopes over stairs (layer 4).
const SEEN := 0xFFFFFFFF & ~8

## For a tall box, which would hide the dot at the top of the screen.
var on_the_left := false
var _segment: Segment
var _action: StringName
var _page: Control
var _mouse := Input.MOUSE_MODE_CAPTURED


func _init(segment: Segment, action: StringName, key: Key) -> void:
	_segment = segment
	_action = action
	DodgeRoll.listen_for(action, key)
	layer = 9
	process_mode = PROCESS_MODE_ALWAYS


## What is in the box.
func _fill(_column: VBoxContainer) -> void:
	pass


func _panel_style() -> StyleBox:
	return Ui.panel()


func is_open() -> bool:
	return _page != null


func _exit_tree() -> void:
	if is_open():
		_resume()


func _input(event: InputEvent) -> void:
	if is_open():
		if event.is_action_pressed(_action) or event.is_action_pressed(&"ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(_action) and not get_tree().paused:
		open()
		get_viewport().set_input_as_handled()


## What the middle of the view hits, as from intersect_ray. Empty for the sky.
func looked_at(mask := SEEN) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	var from := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * SIGHT, mask, [_segment.player.get_rid()])
	return camera.get_world_3d().direct_space_state.intersect_ray(ray)


func open() -> void:
	get_tree().paused = true
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	for part: Array in [[10.0, Ui.INK], [6.0, Ui.GLOW]]:
		var dot := ColorRect.new()
		dot.color = part[1]
		dot.set_anchors_preset(Control.PRESET_CENTER)
		dot.size = Vector2.ONE * part[0]
		dot.position = -dot.size / 2.0
		_page.add_child(dot)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", _panel_style())
	if on_the_left:
		frame.position = Vector2(30, 30)
	else:
		frame.set_anchors_preset(Control.PRESET_CENTER_TOP)
		frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
		frame.offset_top = 40
	_page.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	frame.add_child(column)
	_fill(column)


func close() -> void:
	_page.queue_free()
	_page = null
	_resume()


func _resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = _mouse
