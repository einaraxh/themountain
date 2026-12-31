class_name Ui
extends RefCounted
## The look of the menus and everything on the screen: colours, letters and frames.
## The frames are dark slate and brass, painted in blocks like the textures in the game
## (images/ui, made by test-tools/make_ui.py).

const INK := Color(0.027, 0.035, 0.06)
const NIGHT := Color(0.045, 0.06, 0.105)
## For words that matter, and for the rest.
const BONE := Color(0.94, 0.9, 0.82)
const SOFT := Color(0.69, 0.73, 0.8)
## Whatever is chosen.
const GLOW := Color(1.0, 0.76, 0.42)
const ALARM := Color(1.0, 0.45, 0.36)

const TITLE: Font = preload("res://fonts/title.tres")
const BODY: Font = preload("res://fonts/body.tres")
const BOLD: Font = preload("res://fonts/bold.tres")
## From this size words are set in the title letters.
const TITLE_FROM := 23

## One painted pixel, in pixels on the screen.
const PIXEL := 3.0

const MARK: Texture2D = preload("res://images/ui/mark.png")
const RULE: Texture2D = preload("res://images/ui/rule.png")

static var _frames := {}


## A frame from images/ui. `border` is how much of its edge is never stretched, in painted
## pixels, and `room` the space inside it, in pixels.
static func frame(title: String, border: float, room := -1.0) -> StyleBoxTexture:
	var id := "%s %s %s" % [title, border, room]
	if not _frames.has(id):
		var box := StyleBoxTexture.new()
		box.texture = load("res://images/ui/%s.png" % title)
		box.set_texture_margin_all(border * PIXEL)
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		if room >= 0.0:
			box.set_content_margin_all(room)
		_frames[id] = box
	return _frames[id]


static func panel(room := 30.0) -> StyleBoxTexture:
	return frame("panel", 10.0, room)


static func label(text: String, size: int, color: Color) -> Label:
	var words := Label.new()
	words.text = text
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override(&"font_size", size)
	words.add_theme_color_override(&"font_color", color)
	words.add_theme_font_override(&"font", TITLE if size >= TITLE_FROM else BODY)
	return words


## Left aligned, and as many lines as it takes.
static func text(words: String, size: int, color: Color) -> Label:
	var lines := label(words, size, color)
	lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lines


## A slab with words on it.
static func button(words: String, action: Callable) -> Button:
	var slab := Button.new()
	slab.text = words
	slab.custom_minimum_size = Vector2(170, 54)
	style(slab)
	slab.pressed.connect(action)
	return slab


static func style(slab: Button, chosen := false) -> void:
	var states := {&"normal": "button", &"hover": "button_hover", &"pressed": "button_chosen", &"disabled": "button_off"}
	for state: StringName in states:
		var look: String = "button_chosen" if chosen and state != &"disabled" else states[state]
		slab.add_theme_stylebox_override(state, frame(look, 5.0, 12.0))
	slab.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	slab.add_theme_font_override(&"font", TITLE)
	slab.add_theme_font_size_override(&"font_size", 24)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		slab.add_theme_color_override(state, GLOW if chosen or state in [&"font_pressed_color", &"font_focus_color"] else BONE)
	slab.add_theme_color_override(&"font_disabled_color", Color(SOFT, 0.55))


## Only words, for a list. A brass mark stands in front of the one the mouse or the keys
## are on.
static func line(words: String, size: int, action: Callable) -> Button:
	var item := Button.new()
	item.text = words
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.add_theme_font_override(&"font", TITLE)
	item.add_theme_font_size_override(&"font_size", size)
	item.add_theme_constant_override(&"outline_size", 8)
	item.add_theme_color_override(&"font_outline_color", Color(INK, 0.55))
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var room := StyleBoxEmpty.new()
		room.content_margin_left = 38.0
		room.content_margin_top = size * 0.08
		room.content_margin_bottom = size * 0.08
		item.add_theme_stylebox_override(state, room)
	mark_line(item, false)
	if action.is_valid():
		item.pressed.connect(action)
	item.mouse_entered.connect(item.grab_focus)
	item.draw.connect(func() -> void:
		if item.has_focus():
			item.draw_texture(MARK, Vector2(4, (item.size.y - MARK.get_height()) / 2.0).round()))
	return item


static func mark_line(item: Button, chosen: bool) -> void:
	for state: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		item.add_theme_color_override(state, GLOW)
	item.add_theme_color_override(&"font_color", GLOW if chosen else BONE)


## Things in the pack are called "iron scrap", for use in the middle of a sentence.
static func start_of_line(words: String) -> String:
	return words.left(1).to_upper() + words.substr(1)


static func rule() -> TextureRect:
	var drawn := TextureRect.new()
	drawn.texture = RULE
	drawn.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return drawn


## `changed` gets the new value, and `written` turns a value into words.
static func slider(value: float, from: float, to: float, changed: Callable, written: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	var groove := HSlider.new()
	groove.min_value = from
	groove.max_value = to
	groove.step = 0.05
	groove.value = value
	groove.custom_minimum_size = Vector2(320, 30)
	groove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	groove.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	groove.add_theme_stylebox_override(&"slider", _bar("groove"))
	groove.add_theme_stylebox_override(&"grabber_area", _bar("fill_grip"))
	groove.add_theme_stylebox_override(&"grabber_area_highlight", _bar("fill_grip"))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		groove.add_theme_icon_override(state, MARK)
	row.add_child(groove)
	var number := label(written.call(value), 20, BONE)
	number.custom_minimum_size.x = 64
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	groove.value_changed.connect(func(now: float) -> void:
		number.text = written.call(now)
		changed.call(now))
	return row


static func _bar(title: String) -> StyleBoxTexture:
	var box := frame(title, 2.0).duplicate() as StyleBoxTexture
	box.content_margin_top = 9.0
	box.content_margin_bottom = 9.0
	return box


static func dress_bar(bar: ProgressBar, fill: String) -> void:
	bar.custom_minimum_size.y = 18
	bar.add_theme_stylebox_override(&"background", frame("groove", 2.0, 0.0))
	bar.add_theme_stylebox_override(&"fill", frame(fill, 2.0, 0.0))


## A soft dark patch behind words, so they can be read over sand and snow.
static func shade(strength := 0.62) -> TextureRect:
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = [Color(INK, strength), Color(INK, strength * 0.7), Color(INK, 0.0)]
	fade.gradient.offsets = [0.0, 0.45, 1.0]
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	var patch := TextureRect.new()
	patch.texture = fade
	patch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return patch
