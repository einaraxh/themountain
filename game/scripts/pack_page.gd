class_name PackPage
extends CanvasLayer
## The open pack, right above the bar. Drag things between slots, or click one and then
## another. A number key puts what the mouse points at in that slot on the bar. The game
## waits meanwhile.

const Food := preload("res://scripts/food.gd")
const AllItems := preload("res://scripts/all_items.gd")

var _player: Player
var _hud: Hud
var _board := Control.new()
var _slots: Array[ItemSlot] = []
var _label := Label.new()
var _floating := TextureRect.new()
## The slot whose thing is on its way somewhere else, or -1.
var _from := -1
## Whether the button has been let go since: then the next click puts it down.
var _clicked := false
var _pressed_at := Vector2.ZERO
var _clicked_at := Vector2.ZERO
var _list: Control
## The numbers of the food the mouse is on.
var _card := PanelContainer.new()
var _facts := Label.new()


func _init(player: Player, hud: Hud) -> void:
	_player = player
	_hud = hud


func _ready() -> void:
	layer = 5
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud.toolbar.hide()

	var dark := ColorRect.new()
	dark.color = Color(Ui.NIGHT, 0.55)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.gui_input.connect(_on_gui_input)
	add_child(dark)

	# Its lowest row is the bar.
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	add_child(_board)
	var step := ItemSlot.SIDE + ItemSlot.GAP
	var rows := Pack.SLOTS / Pack.BAR
	# Its frame needs room below, so everything stands a little higher than the bar.
	var corner := Vector2(-Toolbar.width() / 2.0, _hud.toolbar.offset_top - 24.0)
	var top := corner.y - 20.0 - (rows - 1) * step

	var back := Panel.new()
	back.add_theme_stylebox_override(&"panel", Ui.panel())
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.position = Vector2(corner.x - 33, top - 81)
	back.size = Vector2(Toolbar.width() + 66, corner.y + ItemSlot.SIDE + 33 - back.position.y)
	_board.add_child(back)

	var title := Ui.label("Pack", 36, Ui.BONE)
	title.position = Vector2(corner.x + 2, top - 56)
	_board.add_child(title)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_font_override(&"font", Ui.BODY)
	_label.add_theme_font_size_override(&"font_size", 22)
	_label.position = Vector2(corner.x - 2, top - 44)
	_label.size.x = Toolbar.width()
	_board.add_child(_label)

	for i in Pack.SLOTS:
		var slot := ItemSlot.new(i + 1 if i < Pack.BAR else 0)
		slot.position = corner + Toolbar.place_of(i)
		if i >= Pack.BAR:
			slot.position.y = top + (i / Pack.BAR - 1) * step
		_slots.append(slot)
		_board.add_child(slot)

	var list_button := Ui.button("All items (F7)", _toggle_list)
	list_button.focus_mode = Control.FOCUS_NONE
	list_button.position = Vector2(back.position.x + back.size.x + 14, back.position.y + back.size.y - 58)
	_board.add_child(list_button)
	_card.add_theme_stylebox_override(&"panel", Ui.panel(24.0))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_facts = Ui.text("", 20, Ui.BONE)
	_facts.autowrap_mode = TextServer.AUTOWRAP_OFF
	_card.add_child(_facts)
	_card.hide()
	add_child(_card)
	if AllItems.open:
		_show_list()

	_floating.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floating.size = Vector2.ONE * ItemSlot.SIDE * 1.1
	_floating.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_floating.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floating)


func _process(_delta: float) -> void:
	var mouse := _board.get_global_mouse_position()
	var under := _slot_at(mouse)
	for i in _slots.size():
		_slots[i].item = _player.pack.at(i)
		_slots[i].chosen = _player.pack.at(i) == _player.pack.weapon if _player.weapon_active() else i == _player.slot
		_slots[i].pointed_at = i == under
		_slots[i].lifted = i == _from
	_floating.visible = _from >= 0
	if _from >= 0:
		_floating.texture = _player.pack.at(_from).icon()
		_floating.position = mouse - _floating.size / 2.0
	var shown := _player.pack.at(_from if _from >= 0 else under) if maxi(_from, under) >= 0 else null
	_label.text = _describe(shown) if shown else "Drag things where you want them"
	_label.modulate = Ui.BONE if shown else Ui.SOFT
	_card.visible = shown != null and _from < 0 and Food.is_food(shown.title)
	if _card.visible:
		_facts.text = "\n".join(Food.about(shown.title)) + "\nRight click: eat"
		_card.reset_size()
		_card.position = _slots[under].get_global_rect().position + Vector2(ItemSlot.SIDE / 2.0 - _card.size.x / 2.0, -_card.size.y - 6.0)


func _describe(item: PackItem) -> String:
	return Ui.start_of_line(item.title) if item.tool else "%s, %d of %d" % [Ui.start_of_line(item.title), item.count, item.most]


func _slot_at(point: Vector2) -> int:
	return _slots.find_custom(func(slot: ItemSlot) -> bool:
		return slot.get_global_rect().grow(ItemSlot.GAP / 2.0).has_point(point))


func _on_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null:
		return
	_clicked_at = click.global_position
	var slot := _slot_at(_clicked_at)
	var on_list: bool = _list != null and _list.covers(click.global_position)
	if click.pressed and _from < 0 and on_list and click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_list.click(click.global_position, click.button_index == MOUSE_BUTTON_LEFT)
		return
	if click.pressed and click.button_index == MOUSE_BUTTON_RIGHT and _from < 0 and slot >= 0:
		var item := _player.pack.at(slot)
		if item and Food.is_food(item.title):
			_player.eat(item.title)
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		if _from >= 0:
			_put(slot)
		elif slot >= 0 and _player.pack.at(slot):
			_from = slot
			_clicked = false
			_pressed_at = click.global_position
	elif _from >= 0 and not _clicked:
		if slot == _from and click.global_position.distance_to(_pressed_at) < 12.0:
			_clicked = true # A click, not a drag. It follows the mouse until the next one.
		else:
			_put(slot)


## Outside the slots it goes back to where it was.
func _put(slot: int) -> void:
	if slot >= 0 and slot != _from:
		_player.pack.swap(_from, slot)
	elif slot < 0 and _list and _list.covers(_clicked_at):
		_player.pack.discard(_from)
	_from = -1


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"inventory") or event.is_action_pressed(&"ui_cancel"):
		_close()
	elif event.is_action_pressed(AllItems.ACTION):
		_toggle_list()
	else:
		for i in Pack.BAR:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				var from := _from if _from >= 0 else _slot_at(_board.get_global_mouse_position())
				if from >= 0 and from != i:
					_player.pack.swap(from, i)
				_from = -1
	get_viewport().set_input_as_handled()


func _toggle_list() -> void:
	AllItems.open = not AllItems.open
	if AllItems.open:
		_show_list()
	elif _list:
		_list.queue_free()
		_list = null


func _show_list() -> void:
	_list = AllItems.new(_player)
	add_child(_list)
	move_child(_list, _card.get_index())
	_list.position.x = 24.0


func _close() -> void:
	_hud.toolbar.show()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
