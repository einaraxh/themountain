extends Control
## A small mouse-first bag. The item card appears on hover.

signal close_requested

const SamplePack := preload("res://scripts/pack_prototype/sample_pack.gd")
const PackTray := preload("res://scripts/pack_prototype/pack_tray.gd")
const Finish := preload("res://scripts/pack_prototype/pack_finish.gd")

const SIDE := 50
const COLUMNS := 6
const ROWS := 4
const SLOTS := COLUMNS * ROWS
const GRID := Rect2(24, 64, COLUMNS * SIDE, ROWS * SIDE)
const EXTENT := GRID.end + Vector2(24, 40)
const CARD_WIDTH := 302
const CARD_GAP := 12

const LINEN := Color("#ede2cd")
const MUTED := Color("#bdb4a6")
const BRASS := Color("#c7a670")
const EDGE := Color("#878074")
const IRON := Color("#514b44")
const ACCENTS := [BRASS, Color("#cfb27e"), Color("#bec294"), Color("#adc1bb")]

var _pack := SamplePack.new()
var _slots: Array[Control] = []
var _icons: Array[TextureRect] = []
var _counts: Array[Label] = []
var _hovered := -1
var _card := Control.new()
var _card_color := BRASS
var _card_icon: TextureRect
var _card_kind: Label
var _card_name: Label
var _card_description: Label
var _facts: Array[Label] = []
var _values: Array[Label] = []
var _hint: Label


func _ready() -> void:
	size = EXTENT
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = TEXTURE_REPEAT_ENABLED
	_build_bag()
	_build_card()
	_reset()


func present() -> void:
	_hover(-1)


func fit_in(viewport_size: Vector2) -> void:
	# Leave enough room to show a card on either side while keeping the bag centered.
	var width_with_cards := EXTENT.x + 2.0 * (CARD_WIDTH + CARD_GAP)
	var fit := clampf(minf((viewport_size.x - 24.0) / width_with_cards,
			(viewport_size.y - 24.0) / EXTENT.y), 0.01, 1.0)
	scale = Vector2.ONE * fit
	position = ((viewport_size - EXTENT * fit) * 0.5).round()
	if _hovered >= 0:
		_place_card()


func _process(delta: float) -> void:
	if not get_parent().visible:
		return
	_pack.tick(delta)
	if _hovered >= 0:
		_update_hint(_pack.items[_hovered])


func _draw() -> void:
	_frame(self, Rect2(Vector2.ZERO, EXTENT), Finish.CHARCOAL, Finish.CHARCOAL)
	_plaque(self, Rect2(16, 16, EXTENT.x - 32, 38))
	_cut_rect(self, GRID.grow(6), 5, Color("#131210"))
	_cut_rect(self, GRID.grow(4), 4, EDGE, Finish.IRON, 0.62)
	_cut_rect(self, GRID.grow(2), 2, Color("#25211f"))
	draw_rect(GRID, Color("#23201d"))

	# Stamped mountain on the clasp.
	_cut_rect(self, Rect2(25, 22, 28, 26), 5, Color("#1b1916"))
	_cut_rect(self, Rect2(26, 22, 26, 24), 5, EDGE, Finish.STEEL, 0.55)
	_cut_rect(self, Rect2(28, 24, 22, 20), 4, Color("#3d3830"))
	draw_polyline(PackedVector2Array([Vector2(30, 40), Vector2(37, 31), Vector2(40, 36),
		Vector2(44, 28), Vector2(49, 40)]), BRASS, 1.4, true)


func _build_bag() -> void:
	_words(self, "Field Pack", Rect2(63, 15, 185, 41), 31, LINEN, Ui.TITLE)
	_button("×", Rect2(GRID.end.x - 29, 21, 29, 28), func() -> void: close_requested.emit())
	var tray := PackTray.new(COLUMNS, ROWS, Vector2i(GRID.size))
	add_child(tray)
	var tray_picture := _picture(self, GRID)
	tray_picture.texture = tray.get_texture()
	for i in SLOTS:
		var slot := Control.new()
		var cell := Vector2(i % COLUMNS, floori(float(i) / COLUMNS))
		_place(self, slot, Rect2(GRID.position + cell * SIDE, Vector2.ONE * SIDE))
		slot.mouse_filter = MOUSE_FILTER_STOP
		slot.draw.connect(_draw_slot.bind(i))
		slot.mouse_entered.connect(_hover.bind(i))
		slot.mouse_exited.connect(_leave.bind(i))
		slot.gui_input.connect(_slot_input.bind(i))
		_slots.append(slot)
		_icons.append(_picture(slot, Rect2(6, 5, 38, 38)))
		var count := _words(slot, "", Rect2(8, 34, 38, 15), 14, LINEN, Ui.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		count.add_theme_color_override(&"font_outline_color", Color("#161310"))
		count.add_theme_constant_override(&"outline_size", 4)
		_counts.append(count)

	_words(self, "DEV KIT   ·   F11", Rect2(24, GRID.end.y + 4, 170, 23), 15, MUTED, Ui.BOLD)
	_button("Reset", Rect2(GRID.end.x - 60, GRID.end.y + 4, 60, 23), _reset)


func _build_card() -> void:
	add_child(_card)
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	_card_icon = _picture(_card, Rect2(18, 16, 44, 44))
	_card_kind = _words(_card, "", Rect2(73, 13, 210, 21), 16, BRASS, Ui.BOLD)
	_card_name = _words(_card, "", Rect2(72, 32, 211, 31), 27, LINEN, Ui.TITLE)
	_card_description = _words(_card, "", Rect2(18, 69, 266, 61), 18, MUTED, Ui.BODY)
	_card_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	for i in 4:
		var y := 137 + i * 23
		_facts.append(_words(_card, "", Rect2(18, y, 184, 22), 18, MUTED, Ui.BODY))
		_values.append(_words(_card, "", Rect2(177, y, 107, 22), 18, LINEN, Ui.BOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	_hint = _words(_card, "", Rect2(18, 0, 266, 24), 17, BRASS, Ui.BOLD)
	_card.hide()


func _draw_slot(index: int) -> void:
	var slot := _slots[index]
	var item: Dictionary = _pack.items[index] if index < _pack.items.size() else {}
	var equipped: bool = item.get("id") == _pack.equipped
	if index == _hovered:
		var inset := Rect2(2, 2, SIDE - 4, SIDE - 4)
		slot.draw_rect(inset, Color(BRASS, 0.13))
		slot.draw_rect(inset, BRASS, false)
	if equipped:
		_cut_rect(slot, Rect2(4, 4, 6, 6), 2, BRASS)


func _draw_card() -> void:
	_frame(_card, Rect2(Vector2.ZERO, _card.size), Finish.HIDE)
	_plaque(_card, Rect2(14, 11, 274, 51))
	_cut_rect(_card, Rect2(19, 16, 42, 42), 4, EDGE, Finish.IRON, 0.62)
	_cut_rect(_card, Rect2(20, 17, 40, 40), 3, Color("#201d19"), Finish.HIDE, 0.17)
	_card.draw_line(Vector2(18, 129), Vector2(284, 129), Color("#675e51"), 1.0, true)
	if _hint.visible:
		_card.draw_line(Vector2(18, _hint.position.y - 4), Vector2(284, _hint.position.y - 4),
			Color("#675e51"), 1.0, true)


func _hover(index: int) -> void:
	var previous := _hovered
	_hovered = index if index < _pack.items.size() else -1
	if previous >= 0:
		_slots[previous].queue_redraw()
	_card.visible = _hovered >= 0
	if _hovered >= 0:
		_slots[_hovered].queue_redraw()
		_show_item(_pack.items[_hovered])


func _leave(index: int) -> void:
	if _hovered == index:
		_hover(-1)


func _show_item(item: Dictionary) -> void:
	_card_color = ACCENTS[item.category]
	_card_icon.texture = item.icon
	_card_kind.text = item.kind.to_upper()
	_card_kind.add_theme_color_override(&"font_color", _card_color)
	_card_name.text = Ui.start_of_line(item.id)
	_card_description.text = item.description
	var facts: Array = item.facts
	if item.category == 3:
		facts = [["In bag", "%d / %d" % [item.count, item.capacity]]]
	for i in _facts.size():
		var shown := i < facts.size()
		_facts[i].visible = shown
		_values[i].visible = shown
		if shown:
			_facts[i].text = facts[i][0]
			_values[i].text = facts[i][1]
	_update_hint(item)
	_hint.position.y = 143 + facts.size() * 23
	_card.size = Vector2(CARD_WIDTH, _hint.position.y + (35.0 if _hint.visible else 5.0))
	_place_card()
	_card.queue_redraw()


func _place_card() -> void:
	var top := _slots[_hovered].position.y
	var visible_bottom := (get_viewport_rect().size.y - position.y - 12) / scale.y
	var visible_top := (12.0 - position.y) / scale.y
	_card.position = Vector2(EXTENT.x + CARD_GAP, clampf(top, visible_top, visible_bottom - _card.size.y))


func _update_hint(item: Dictionary) -> void:
	_hint.visible = item.category != 3
	match item.category:
		1:
			_hint.text = "Equipped" if item.id == _pack.equipped else "Right-click to equip"
		2:
			var objection := _pack.food_objection(item)
			_hint.text = "Right-click to eat" if objection.is_empty() else objection


func _slot_input(event: InputEvent, index: int) -> void:
	if index >= _pack.items.size() or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	_slots[index].accept_event()
	var item: Dictionary = _pack.items[index]
	match item.category:
		1:
			_pack.equipped = item.id
		2:
			if _pack.food_objection(item).is_empty():
				_pack.eat(item)
	_refresh_bag()
	_hover(index)


func _reset() -> void:
	_pack.reset()
	_refresh_bag()


func _refresh_bag() -> void:
	for i in _slots.size():
		var item: Dictionary = _pack.items[i] if i < _pack.items.size() else {}
		_icons[i].texture = item.get("icon")
		_icons[i].modulate.a = 0.35 if item.get("count", 1) == 0 else 1.0
		_counts[i].text = str(item.count) if item.has("count") else ""
		_slots[i].queue_redraw()


func _frame(canvas: CanvasItem, rect: Rect2, lining: Texture2D, face := Finish.IRON) -> void:
	_cut_rect(canvas, Rect2(rect.position + Vector2(2, 6), rect.size), 12, Color("#141210d9"))
	_cut_rect(canvas, rect, 12, Color("#141210"))
	_cut_rect(canvas, rect.grow(-1), 11, EDGE, Finish.STEEL, 0.55)
	_cut_rect(canvas, rect.grow(-3), 9, IRON, face, 0.83 if face == Finish.CHARCOAL else 0.72)
	_cut_rect(canvas, rect.grow(-8), 6, Color("#766f63"), Finish.STEEL, 0.40)
	_cut_rect(canvas, rect.grow(-9), 5, Color("#292420"), lining, 0.66 if lining == Finish.CHARCOAL else 0.16)
	for corner: Vector2 in [Vector2(9, 9), Vector2(rect.size.x - 9, 9),
			Vector2(9, rect.size.y - 9), rect.size - Vector2(9, 9)]:
		var pin := rect.position + corner
		canvas.draw_circle(pin, 2.3, Color("#201c18"), true, -1.0, true)
		canvas.draw_circle(pin - Vector2(0.25, 0.4), 1.15, Color("#a49b88"), true, -1.0, true)


func _plaque(canvas: CanvasItem, rect: Rect2) -> void:
	_cut_rect(canvas, rect, 6, Color("#1b1815"))
	_cut_rect(canvas, rect.grow(-1), 5, EDGE, Finish.STEEL, 0.58)
	_cut_rect(canvas, rect.grow(-2), 4, Color("#39332d"), Finish.OILED_WOOD, 0.34)


func _cut_rect(canvas: CanvasItem, rect: Rect2, corner: float, color: Color, texture: Texture2D = null,
		texture_strength := 1.0) -> void:
	var a := rect.position
	var b := rect.end
	var points := PackedVector2Array([
		a + Vector2(corner, 0), Vector2(b.x - corner, a.y),
		Vector2(b.x, a.y + corner), b - Vector2(0, corner),
		b - Vector2(corner, 0), Vector2(a.x + corner, b.y),
		Vector2(a.x, b.y - corner), a + Vector2(0, corner),
	])
	canvas.draw_colored_polygon(points, color)
	if not texture:
		return

	var uv := PackedVector2Array()
	var span := EXTENT if texture == Finish.CHARCOAL else Vector2(166, 166)
	for point in points:
		uv.append(point / span)
	var tint := Color(0.93, 0.87, 0.80, texture_strength)
	canvas.draw_colored_polygon(points, tint, uv, texture)


func _place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size


func _words(parent: Control, value: String, rect: Rect2, pixels: int, color: Color,
		font: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", pixels)
	label.add_theme_color_override(&"font_color", color)
	_place(parent, label, rect)
	return label


func _picture(parent: Control, rect: Rect2) -> TextureRect:
	var picture := TextureRect.new()
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_place(parent, picture, rect)
	return picture


func _button(value: String, rect: Rect2, action: Callable) -> void:
	var button := Button.new()
	button.text = value
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override(&"font", Ui.BOLD)
	button.add_theme_font_size_override(&"font_size", 18)
	button.add_theme_color_override(&"font_color", MUTED)
	button.add_theme_color_override(&"font_hover_color", LINEN)
	button.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override(&"hover", StyleBoxEmpty.new())
	button.add_theme_stylebox_override(&"pressed", StyleBoxEmpty.new())
	_place(self, button, rect)
	button.pressed.connect(action)

