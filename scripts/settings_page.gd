class_name SettingsPage
extends MarginContainer
## The graphics styles to choose from, and sound and controls. Over a paused game the
## choice of style shows in the game itself; in the start menu a large picture stands in
## for it.

var _menu: Menu
var _tabs: Array[Button] = []
var _views: Array[Control] = []
var _cards: Array[Button] = []
var _preview: TextureRect
var _about: Label


func _init(menu: Menu) -> void:
	_menu = menu
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		add_theme_constant_override(side, 28)
	add_theme_constant_override(&"margin_bottom", 10) # Covers the toolbar in the game behind.
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	add_child(column)
	var top := menu.header("Settings")
	column.add_child(top)
	_tabs = GuidePage.add_tabs(top, ["Graphics", "Sound and controls"], _show_tab)
	_views = [_graphics(), _others()]
	for view in _views:
		view.size_flags_vertical = SIZE_EXPAND_FILL
		column.add_child(view)
	_show_choice()


func _ready() -> void:
	_show_tab(0)


func _show_tab(index: int) -> void:
	for i in _views.size():
		_views[i].visible = i == index
		Ui.style(_tabs[i], i == index)
	_menu.show_behind(_menu.paused_game and index == 0)


# --- Graphics ---------------------------------------------------------------------------

func _graphics() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = MOUSE_FILTER_IGNORE
	_preview.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_preview)

	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override(&"panel", Ui.panel(28.0))
	column.add_child(tray)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override(&"separation", 10)
	tray.add_child(inside)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 12)
	inside.add_child(row)
	for i in Look.LOOKS.size():
		if not Look.LOOKS[i].get("hidden", false):
			var card := Menu.picture_card(_path(Look.LOOKS[i].picture), Look.LOOKS[i].title, 20, Vector2(278, 196))
			card.set_meta(&"look", i)
			card.pressed.connect(_choose.bind(i))
			_cards.append(card)
			row.add_child(card)
	_about = Ui.label("", 20, Ui.SOFT)
	inside.add_child(_about)
	return column


static func _path(title: String) -> String:
	return "res://images/looks/%s.jpg" % title


func _choose(index: int) -> void:
	if index == Look.current:
		return
	Look.choose(index)
	_show_choice()
	if Look.running():
		# Painting the light can take a few seconds in a large place.
		_about.text = "Lighting the lanterns…"
		await Look.running().dressed
		_show_choice()


func _show_choice() -> void:
	for card in _cards:
		Menu.frame_card(card, card.get_meta(&"look") == Look.current)
	_about.text = Look.LOOKS[Look.current].about
	if not _menu.paused_game:
		var path := _path(Look.LOOKS[Look.current].get("picture", ""))
		_preview.texture = load(path) if ResourceLoader.exists(path) else null


# --- Sound and controls -----------------------------------------------------------------

func _others() -> Control:
	var middle := CenterContainer.new()
	var board := PanelContainer.new()
	board.add_theme_stylebox_override(&"panel", Ui.panel(44.0))
	middle.add_child(board)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 48)
	grid.add_theme_constant_override(&"v_separation", 22)
	board.add_child(grid)
	var percent := func(value: float) -> String: return "%d %%" % roundi(value * 100.0)
	for entry: Array in [["Volume", "volume"], ["Music", "music"], ["Wind and water", "nature"]]:
		_add(grid, entry[0], Ui.slider(Options.read(entry[1]), 0.0, 1.0, _write.bind(entry[1]), percent))
	_add(grid, "Mouse speed", Ui.slider(Options.read("mouse"), 0.25, 2.5, _write.bind("mouse"), percent))
	_add(grid, "Helmet", _switch("helmet"))
	_add(grid, "Hammering", _choice("hammering", HammerGame.TITLES))
	_add(grid, "Toolbar dims when not in use", _switch("calm_bar"))
	if Options.can_fill_screen():
		_add(grid, "Full screen", _switch("fullscreen"))
	return middle


func _write(value: Variant, title: String) -> void:
	Options.write(title, value)


func _add(grid: GridContainer, title: String, control: Control) -> void:
	var words := Ui.label(title, 26, Ui.BONE)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	grid.add_child(words)
	grid.add_child(control)


## A slab that goes on to the next of some choices.
func _choice(title: String, names: Array[String]) -> Button:
	var slab := Ui.button(names[Options.read(title)], Callable())
	slab.pressed.connect(func() -> void:
		Options.write(title, (Options.read(title) + 1) % names.size())
		slab.text = names[Options.read(title)])
	slab.custom_minimum_size.x = 260
	slab.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return slab


func _switch(title: String) -> Button:
	var slab := Ui.button("", func() -> void: Options.write(title, not Options.read(title)))
	slab.pressed.connect(func() -> void: _show_switch(slab, title))
	slab.custom_minimum_size.x = 120
	slab.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_show_switch(slab, title)
	return slab


func _show_switch(slab: Button, title: String) -> void:
	slab.text = "On" if Options.read(title) else "Off"
	Ui.style(slab, Options.read(title))
