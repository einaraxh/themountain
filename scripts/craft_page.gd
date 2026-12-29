class_name CraftPage
extends CanvasLayer
## What can be made at a workbench. The game waits meanwhile.

signal made(recipe: Dictionary)

var _player: Player
var _recipes: Array[Dictionary]
var _rows := VBoxContainer.new()
var _has := HBoxContainer.new()


## Each recipe has `title`, `about`, `icon` (a Callable for its model), `needs` (what and
## how many) and `done`, a Callable that says why there is no use for another one, or "".
func _init(player: Player, recipes: Array[Dictionary]) -> void:
	_player = player
	_recipes = recipes


func _ready() -> void:
	layer = 5
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dark := ColorRect.new()
	dark.color = Color(Ui.NIGHT, 0.55)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var board := PanelContainer.new()
	board.add_theme_stylebox_override(&"panel", Ui.panel(40.0))
	middle.add_child(board)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	board.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var title := Ui.label("Workbench", 42, Ui.BONE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_has.add_theme_constant_override(&"separation", 18)
	top.add_child(_has)
	column.add_child(Ui.rule())
	_rows.add_theme_constant_override(&"separation", 12)
	column.add_child(_rows)
	column.add_child(Menu.gap(2))
	var close := Ui.button("Done", _close)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)
	close.grab_focus.call_deferred()
	_show()


func _show() -> void:
	for old in _rows.get_children() + _has.get_children():
		old.queue_free()
	for title: String in [BasinGoods.SCRAP, BasinGoods.PLANKS]:
		if title == BasinGoods.SCRAP or _player.pack.count(title):
			_has.add_child(_amount(title, _player.pack.count(title), Ui.BONE))
	var first: Button
	for recipe in _recipes:
		var no_use: String = recipe.done.call()
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 18)
		_rows.add_child(row)
		var niche := PanelContainer.new()
		niche.custom_minimum_size = Vector2.ONE * ItemSlot.SIDE
		niche.add_theme_stylebox_override(&"panel", Ui.frame("slot", 4.0, 7.0))
		niche.add_child(_picture(ItemIcon.of(recipe.title, recipe.icon), 0.0))
		row.add_child(niche)
		var words := VBoxContainer.new()
		words.custom_minimum_size.x = 470
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override(&"separation", 0)
		row.add_child(words)
		words.add_child(Ui.text(Ui.start_of_line(recipe.title), 27, Ui.BONE))
		words.add_child(Ui.text(recipe.about, 20, Ui.SOFT))
		var price := HBoxContainer.new()
		price.custom_minimum_size.x = 96
		price.alignment = BoxContainer.ALIGNMENT_END
		row.add_child(price)
		for title: String in recipe.needs:
			var enough: bool = _player.pack.count(title) >= recipe.needs[title]
			price.add_child(_amount(title, recipe.needs[title], Ui.BONE if enough else Ui.ALARM))
		var make := Ui.button(no_use if no_use else "Make", _make.bind(recipe))
		make.custom_minimum_size.x = 210
		make.disabled = no_use != "" or not affordable(_player, recipe)
		make.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(make)
		if no_use:
			price.modulate.a = 0.0
			niche.modulate.a = 0.5
		if first == null and not make.disabled:
			first = make
	if first:
		first.grab_focus.call_deferred()


## A picture of the thing and how many.
func _amount(title: String, count: int, color: Color) -> Control:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", 5)
	pair.add_child(_picture(ItemIcon.of(title, BasinGoods.model.bind(title)), 38.0))
	var number := Ui.label(str(count), 22, color)
	number.add_theme_font_override(&"font", Ui.BOLD)
	number.add_theme_font_size_override(&"font_size", 25)
	pair.add_child(number)
	return pair


static func _picture(icon: Texture2D, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = icon
	picture.custom_minimum_size = Vector2.ONE * side
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return picture


static func affordable(player: Player, recipe: Dictionary) -> bool:
	for title: String in recipe.needs:
		if player.pack.count(title) < recipe.needs[title]:
			return false
	return true


func _make(recipe: Dictionary) -> void:
	if not affordable(_player, recipe) or recipe.done.call() != "":
		return
	for title: String in recipe.needs:
		_player.pack.take(title, recipe.needs[title])
	Effects.play(_player.get_parent(), _player.global_position, Effects.clang(), 0.8, 0.0)
	made.emit(recipe)
	_show()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"grab") or event.is_action_pressed(&"inventory"):
		_close()
	get_viewport().set_input_as_handled()


func _close() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
