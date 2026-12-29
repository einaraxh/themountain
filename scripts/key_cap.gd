class_name KeyCap
extends Control
## A picture of a key or a mouse button. Give it an input action and it shows what
## that action is set to in the project settings, so it follows any change there.

const HEIGHT := 30.0
const FACE := Color(0.85, 0.8, 0.7)
const PRESSED := Color(0.93, 0.52, 0.16)
const FONT_SIZE := 18
## Stands for moving the mouse, which is not an action.
const MOUSE := &"mouse"
const MOVE: Array[StringName] = [&"move_forward", &"move_left", &"move_back", &"move_right"]

var _text := ""
var _mouse_button := MOUSE_BUTTON_NONE


## Key caps for actions (StringName) with plain words (String) in between.
static func row(parts: Array) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 5)
	for part: Variant in parts:
		if part is StringName:
			box.add_child(KeyCap.new(part))
		else:
			box.add_child(Ui.label(part, 20, Ui.SOFT))
	return box


## Turns words such as "W: lower   E: let go" into keys with words after them.
static func sentence(words: String) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	for part in words.split("  ", false):
		part = part.strip_edges()
		var colon := part.find(": ")
		if box.get_child_count() > 0:
			box.add_child(Control.new())
			box.add_child(Control.new())
		if colon > 0 and colon <= 11:
			box.add_child(KeyCap.new(&"", part.left(colon)))
			part = part.substr(colon + 2)
		box.add_child(Ui.label(part, 21, Ui.BONE))
	return box


## Give it `written` for a key or button by name instead: "E", "Click" or "Right click".
func _init(action: StringName, written := "") -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER
	match written:
		"Click":
			_mouse_button = MOUSE_BUTTON_LEFT
		"Right click":
			_mouse_button = MOUSE_BUTTON_RIGHT
		"":
			if action != MOUSE:
				_read(action)
		_:
			_text = written
	var width := HEIGHT
	if _text:
		width = maxf(HEIGHT, Ui.BOLD.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 20.0)
	custom_minimum_size = Vector2(width, HEIGHT)


func _read(action: StringName) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			_mouse_button = event.button_index
			return
		if event is InputEventKey:
			var code: Key = event.keycode
			if code == KEY_NONE:
				# The letter on the player's own keyboard, whatever its layout.
				code = DisplayServer.keyboard_get_label_from_physical(event.physical_keycode)
			if code == KEY_NONE:
				code = event.physical_keycode
			_text = OS.get_keycode_string(code).replace("Escape", "Esc")
			return


func _draw() -> void:
	if _text:
		draw_style_box(Ui.frame("key", 3.0), Rect2(Vector2.ZERO, custom_minimum_size))
		draw_string(Ui.BOLD, Vector2(0, 20), _text, HORIZONTAL_ALIGNMENT_CENTER, custom_minimum_size.x, FONT_SIZE, Ui.INK)
	else:
		_draw_mouse()


func _draw_mouse() -> void:
	_draw_box(Rect2(4, 0, 22, HEIGHT), Ui.INK, 11)
	_draw_box(Rect2(6, 2, 18, HEIGHT - 4), FACE, 9)
	if _mouse_button == MOUSE_BUTTON_LEFT:
		_draw_box(Rect2(6, 2, 9, 11), PRESSED, 0, 9)
	elif _mouse_button == MOUSE_BUTTON_RIGHT:
		_draw_box(Rect2(15, 2, 9, 11), PRESSED, 0, 0, 9)
	draw_line(Vector2(6, 13), Vector2(24, 13), Ui.INK, 2.0)
	draw_line(Vector2(15, 2), Vector2(15, 13), Ui.INK, 2.0)
	if _mouse_button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_draw_box(Rect2(11, 4, 8, 13), Ui.INK, 4)
		_draw_box(Rect2(13, 6, 4, 9), PRESSED, 2)


func _draw_box(area: Rect2, color: Color, round_all: int, round_left := 0, round_right := 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(round_all)
	box.corner_radius_top_left = maxi(round_all, round_left)
	box.corner_radius_top_right = maxi(round_all, round_right)
	draw_style_box(box, area)
