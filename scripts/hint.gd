class_name Hint
extends PanelContainer
## A key and a few words, floating over the thing they are about. Only one at a time, and
## only for something the player looks at. The Player decides which.

const FADE := 8.0
## How far above the thing it floats, in pixels.
const ABOVE := 34.0

var _shown := {}
var _at := Vector3.ZERO


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	var back := Ui.frame("tag", 4.0).duplicate() as StyleBoxTexture
	back.content_margin_left = 13.0
	back.content_margin_right = 15.0
	back.content_margin_top = 7.0
	back.content_margin_bottom = 9.0
	add_theme_stylebox_override(&"panel", back)


## `hint` has the place `at`, the `text`, and the input action `key`, or &"" for none.
## Empty when there is nothing to say.
func follow(hint: Dictionary, camera: Camera3D, delta: float) -> void:
	var wanted := not hint.is_empty() and not camera.is_position_behind(hint.at)
	if wanted:
		_at = hint.at
		if hint.text != _shown.get("text") or hint.key != _shown.get("key"):
			_write(hint)
	modulate.a = move_toward(modulate.a, 1.0 if wanted else 0.0, FADE * delta)
	visible = modulate.a > 0.0 and not camera.is_position_behind(_at)
	if visible:
		var room := get_viewport_rect().size
		var spot := camera.unproject_position(_at) - Vector2(size.x / 2.0, size.y + ABOVE)
		position = spot.clamp(Vector2(12, 12), room - size - Vector2(12, 12)).round()


func _write(hint: Dictionary) -> void:
	_shown = {"text": hint.text, "key": hint.key}
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var parts: Array = [hint.key, hint.text] if hint.key else [hint.text]
	var row := KeyCap.row(parts)
	for part in row.get_children():
		if part is Label:
			part.add_theme_color_override(&"font_color", Ui.BONE)
	add_child(row)
	reset_size()
