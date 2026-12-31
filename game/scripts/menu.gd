class_name Menu
extends CanvasLayer
## The title screen, and the menu that Esc opens over a place. H opens it at the guide.
## The maps are in PLACES. To add one, add an entry; to retire one, change its group. When a
## new version of the game takes over, make it GAME and the one before it LEGACY.
## `save` is the script that keeps how far he has come there, with `read()` and `clear()`.

## GAME is what the title screen begins and continues. WORKSHOP is what is being worked on.
## LEGACY is older prototypes, and maps that something newer has replaced.
## ACT_1_DEVELOPMENT opens from the Now tab of the map picker.
enum Group { GAME, WORKSHOP, LEGACY, ACT_1_DEVELOPMENT }

const ACT_1_DEVELOPMENT := "Act 1 development"

const PLACES: Array[Dictionary] = [
	{"group": Group.GAME, "title": "Act one: the high basin", "scene": "res://scenes/high_act.tscn", "picture": "res://images/high_act.jpg",
		"save": "res://scripts/high_save.gd", "about": "The new act one: goblins, a great\nwall and two lifts. Rough so far"},
	{"group": Group.WORKSHOP, "title": "Combat tester", "scene": "res://scenes/combat_tester.tscn",
		"about": "Flat metre grid and three dummies.\nMap tuning and a dev weapon."},
	{"group": Group.WORKSHOP, "title": "Stage 1 test map", "scene": "res://scenes/stage_1_test.tscn",
		"about": "The Stage 0 test layout, playable with\nmarked ledges, a climb and a bridge."},
	{"group": Group.WORKSHOP, "title": "Act one", "scene": "res://scenes/act_one.tscn", "picture": "res://images/act_one.jpg",
		"save": "res://scripts/act_one_save.gd", "about": "Remade with the showroom's pieces:\nbeach, sawmill, gorge and the old lift"},
	{"group": Group.ACT_1_DEVELOPMENT, "title": "Act 1 stage 1", "scene": "res://scenes/act_1_stage_1.tscn", "picture": "res://images/act_cake.jpg",
		"about": "Act one in plain layers, with ramps,\nledges and climbs to test"},
	{"group": Group.ACT_1_DEVELOPMENT, "title": "Act 1 stage 2", "scene": "res://scenes/act_1_stage_2.tscn", "picture": "res://images/act_cake.jpg",
		"about": "Shaped terrain with Spider Cave\nleft of the waterfall"},
	{"group": Group.WORKSHOP, "title": "The quarry", "scene": "res://scenes/quarry_cut.tscn", "picture": "res://images/quarry_cut.jpg",
		"about": "Finished look. Flumes, a crane, a stone\nsnake, and something under a lid"},
	{"group": Group.WORKSHOP, "title": "The quarry hook", "scene": "res://scenes/quarry_hook.tscn", "picture": "res://images/quarry_hook.jpg",
		"about": "The new gorge: a flooded pit, a crane\nwith you as the hook, and a plant"},
	{"group": Group.WORKSHOP, "title": "The spider cave", "scene": "res://scenes/spider_cave.tscn", "picture": "res://images/spider_cave.jpg",
		"about": "In the bluff of act 1: loose slabs\nround a column, ledges and the blade"},
	{"group": Group.ACT_1_DEVELOPMENT, "title": "Spider cave, stage 2", "scene": "res://scenes/spider_hall.tscn", "picture": "res://images/spider_hall.jpg",
		"about": "The new layout: a well, one huge hall\nround the blade, and a way back out"},
	{"group": Group.WORKSHOP, "title": "Torches", "scene": "res://scenes/torch_cave.tscn", "picture": "res://images/torch_cave.jpg",
		"about": "A dark corridor and twelve torches\nto set on walls and floor"},
	{"group": Group.WORKSHOP, "title": "Cave engine test", "scene": "res://scenes/cave_test.tscn", "picture": "res://images/cave_test.jpg",
		"about": "One curve down through the rock, a drop\ninto a room, and a pit without a bottom"},
	{"group": Group.ACT_1_DEVELOPMENT, "title": "Coast showroom", "scene": "res://scenes/coast_showroom.tscn", "picture": "res://images/terrain_showroom.jpg",
		"about": "Compare stages 1 and 2. Cross the\narches and walk into Spider Cave"},
	{"group": Group.WORKSHOP, "title": "Terrain showroom", "scene": "res://scenes/terrain_showroom.tscn", "picture": "res://images/terrain_showroom.jpg",
		"about": "One bluff in three steps: flat\nlayers, rock, then the finished look"},
	{"group": Group.WORKSHOP, "title": "The showroom", "scene": "res://scenes/showroom.tscn", "picture": "res://images/showroom.jpg",
		"about": "The building blocks of act one,\nin their final shape and paint"},
	{"group": Group.WORKSHOP, "title": "The saw machine", "scene": "res://scenes/saw_yard.tscn", "picture": "res://images/saw_yard.jpg",
		"about": "From the stream to a finished cog,\nwith Gnorp in his booth"},
	{"group": Group.WORKSHOP, "title": "The giant tree", "scene": "res://scenes/giant_tree.tscn", "picture": "res://images/giant_tree.jpg",
		"about": "Choose where it falls, cut it down\nwith the mouse. Above the saw machine"},
	{"group": Group.WORKSHOP, "title": "The sawmill", "scene": "res://scenes/mill.tscn", "picture": "res://images/mill.jpg",
		"about": "Break every egg, cover the holes,\nand mind the green ones"},
	{"group": Group.LEGACY, "title": "The sawmill fight", "scene": "res://scenes/sawmill_fight.tscn", "picture": "res://images/sawmill_fight.jpg",
		"about": "A cluster of nests on several levels,\nand three ways in"},
	{"group": Group.WORKSHOP, "title": "The duel", "scene": "res://scenes/duel.tscn", "picture": "res://images/duel.jpg",
		"about": "A few big, dangerous spiders,\none leg at a time"},
	{"group": Group.WORKSHOP, "title": "The gorge", "scene": "res://scenes/gorge.tscn", "picture": "res://images/gorge.jpg",
		"about": "Get the cog and the boy up\nto the second lift"},
	{"group": Group.WORKSHOP, "title": "The pulley", "scene": "res://scenes/pulley.tscn", "picture": "res://images/pulley.jpg",
		"about": "Set a small winch on an edge\nand haul the cog up"},
	{"group": Group.LEGACY, "title": "Act one: the basin", "scene": "res://scenes/basin.tscn", "picture": "res://images/basin.jpg",
		"save": "res://scripts/basin_save.gd", "about": "The first act one: from an empty\nbeach to a lift that runs"},
	{"group": Group.LEGACY, "title": "The wall", "scene": "res://scenes/wall.tscn", "picture": "res://images/wall.jpg",
		"about": "Up the first wall of the mountain\nwith the boy, a cog and baskets"},
	{"group": Group.LEGACY, "title": "The mountain", "scene": "res://scenes/mountain.tscn", "picture": "res://images/mountain.jpg",
		"about": "Climbing with hammer and pitons,\nropes and the zipline"},
	{"group": Group.LEGACY, "title": "The mine", "scene": "res://scenes/mine.tscn", "picture": "res://images/mine.jpg",
		"about": "A small hall with spiders\namong the posts"},
	{"group": Group.LEGACY, "title": "The great cavern", "scene": "res://scenes/arena.tscn", "picture": "res://images/arena.jpg",
		"about": "Combat arena with stairs, bridges\nand waves of spiders"},
	{"group": Group.LEGACY, "title": "The quarry", "scene": "res://scenes/quarry.tscn", "picture": "res://images/quarry.jpg",
		"about": "Mining, heavy hauling, a cart\nand two drawbridges"},
	{"group": Group.LEGACY, "title": "The ravine", "scene": "res://scenes/ravine.tscn", "picture": "res://images/ravine.jpg",
		"about": "A cargo lift, barrels\nand the art of loading evenly"},
	{"group": Group.LEGACY, "title": "The shore", "scene": "res://scenes/shore.tscn", "picture": "res://images/shore.jpg",
		"about": "The starting zone as a rough model\nto turn around, or walk into"},
	{"group": Group.LEGACY, "title": "The cloud harbour", "scene": "res://scenes/harbour.tscn", "picture": "res://images/harbour.jpg",
		"about": "A place to stand still in,\nand three great horns"},
]

const IN_A_ROW := 5
const CARD := Vector2(292, 262)
const GAME_CARD := Vector2(500, 330)

const NIGHT := Ui.NIGHT
const LANTERN := Ui.GLOW
const SOFT := Ui.SOFT
## What the title stands in front of, and its music.
const MountainGate := preload("res://scripts/mountain_gate.gd")
const THEME := "res://sounds/menu_theme.ogg"
const TitleWords := preload("res://scripts/title_words.gd")
## How much of the camera's time is left when the menu begins to fade in, from 1 to 0.
const WORDS_AT := 0.3
## Seconds for the title to fade in, and between it and each line after it.
const FADE := 1.7
const ONE_BY_ONE := 0.2
## Seconds for the dark behind them, and until they can be pressed.
const DARK := 2.6
const PRESS := 1.0

enum Page { HOME, SETTINGS, GUIDE, PLACES, ACT_1_DEVELOPMENT }

var paused_game := false

## Whether the way down from the sky has been shown since the game was started.
static var _seen := false

var _first := Page.HOME
var _page := Page.HOME
var _back := ColorRect.new()
var _dim := ShaderMaterial.new()
var _gate: MountainGate
var _coming := false
var _words_fade: Tween
var _content: Control
var _cards: Array[Button] = []
var _tabs: Array[Button] = []
var _views: Array[Control] = []
var _leaving := false


## The menu as a layer on top of a place, which waits meanwhile.
static func over_the_game(page := Page.HOME) -> Menu:
	var menu := Menu.new()
	menu._first = page
	menu.paused_game = true
	return menu


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().paused = paused_game
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Options.apply()
	if not paused_game:
		_show_gate()
	_dim.shader = preload("res://shaders/menu_dim.gdshader")
	_back.material = _dim
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	show_page(_first)
	if _gate:
		_content.modulate.a = 0.0
		_dim.set_shader_parameter(&"shown", 0.0)
		if not _coming:
			_fade_in()


## The mountain behind the title. The first time, the camera comes down to it out of the sky, and
## the words wait until it is nearly there. A press can bring up the words early.
func _show_gate() -> void:
	_gate = MountainGate.new()
	add_child(_gate)
	if ResourceLoader.exists(THEME):
		var music := BackgroundSound.new()
		music.stream = load(THEME)
		music.bus = &"Music"
		music.volume_db = -6.0
		music.fade_in = 0.1 if not _seen else 2.0
		add_child(music)
	if _seen:
		_gate.skip(true)
	_coming = not _seen
	_seen = true


func _process(_delta: float) -> void:
	if _coming and not _words_fade and _gate.left() <= WORDS_AT:
		_fade_in()


## The title first, then the lines one by one.
func _fade_in() -> void:
	_words_fade = _content.create_tween().set_parallel()
	_content.modulate.a = 1.0
	create_tween().tween_property(_dim, ^"shader_parameter/shown", 1.0, DARK).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var wait := 0.0
	for part: Control in _content.get_child(0).get_children():
		part.modulate.a = 0.0
		_words_fade.tween_property(part, ^"modulate:a", 1.0, FADE).set_delay(wait).set_trans(Tween.TRANS_SINE)
		if part is TitleWords:
			part.gleam(FADE * 0.8)
			wait += FADE * 0.35
		wait += ONE_BY_ONE
	# From here on they can be seen well enough to be pressed.
	_words_fade.tween_callback(func() -> void: _coming = false).set_delay(PRESS)


## The first press completes the text reveal while the camera keeps moving.
func _input(event: InputEvent) -> void:
	if _page == Page.HOME and (_coming or (_words_fade and _words_fade.is_running())):
		if event.is_pressed() and not event.is_echo():
			get_viewport().set_input_as_handled()
			if not _words_fade:
				_fade_in()
			_words_fade.kill()
			for part: Control in _content.get_child(0).get_children():
				part.modulate.a = 1.0
			_coming = false
		elif _coming and not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()
	elif event.is_action_pressed(&"toggle_help"):
		get_viewport().set_input_as_handled()
		if _page == Page.GUIDE:
			go_back()
		else:
			show_page(Page.GUIDE)


## To the page the menu opened with, and from there back to the game.
func go_back() -> void:
	if _page == Page.ACT_1_DEVELOPMENT and _first != Page.ACT_1_DEVELOPMENT:
		show_page(Page.PLACES)
	elif _page != _first:
		show_page(_first)
	elif paused_game:
		_carry_on()


func show_page(page: Page) -> void:
	_page = page
	if _content:
		_content.queue_free()
	match page:
		Page.HOME:
			_content = _home()
		Page.SETTINGS:
			_content = SettingsPage.new(self)
		Page.GUIDE:
			_content = GuidePage.new(self)
		Page.PLACES, Page.ACT_1_DEVELOPMENT:
			_content = _places(page == Page.ACT_1_DEVELOPMENT)
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	if page == Page.PLACES:
		_show_maps(_maps_shown)
	if page != Page.SETTINGS:
		show_behind(false)


## While choosing a graphics style, the game behind shows what it does.
func show_behind(clear: bool) -> void:
	var home := _page == Page.HOME
	_back.visible = not clear
	if paused_game and get_parent() is Segment:
		(get_parent() as Segment).hud.visible = not clear
	_dim.set_shader_parameter(&"blur", 2.4 if paused_game or not home else 0.0)
	_dim.set_shader_parameter(&"dark_left", 0.8 if not home else 0.86 if paused_game else 0.56)
	_dim.set_shader_parameter(&"dark_right", 0.8 if not home else 0.3 if paused_game else 0.0)


# --- Pages ----------------------------------------------------------------------------

func _home() -> Control:
	var page := MarginContainer.new()
	page.add_theme_constant_override(&"margin_left", 120)
	page.add_theme_constant_override(&"margin_top", 60)
	page.add_theme_constant_override(&"margin_bottom", 60)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_theme_constant_override(&"separation", 2)
	page.add_child(column)
	var title := TitleWords.new(90 if paused_game else 141)
	column.add_child(title)
	if paused_game or _words_fade:
		title.gleam.call_deferred(1.5)
	column.add_child(gap(34))

	var game := the_game()
	var so_far := _so_far(game)
	var lines: Array[Button] = []
	if paused_game:
		lines.append(Ui.line("Carry on", 36, _carry_on))
	elif so_far:
		lines.append(Ui.line("Continue", 36, _go.bind(game.scene)))
		lines.append(_start_over(game, 36))
	else:
		lines.append(Ui.line("Begin", 36, _go.bind(game.scene)))
	lines.append(Ui.line("Other maps", 36, show_page.bind(Page.PLACES)))
	lines.append(Ui.line("How to play", 36, show_page.bind(Page.GUIDE)))
	lines.append(Ui.line("Settings", 36, show_page.bind(Page.SETTINGS)))
	if paused_game:
		lines.append(Ui.line("Title screen", 36, _to_title))
	lines.append(Ui.line("Quit", 36, get_tree().quit))
	for item in lines:
		item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(item)
	if not paused_game and so_far:
		var about := Ui.label(so_far, 22, Ui.SOFT)
		about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var inset := MarginContainer.new()
		inset.add_theme_constant_override(&"margin_left", 38)
		inset.add_theme_constant_override(&"margin_bottom", 10)
		inset.add_child(about)
		column.add_child(inset)
		column.move_child(inset, lines[0].get_index() + 1)
	lines[0].grab_focus.call_deferred()
	return page


## The place that the title screen begins and continues.
static func the_game() -> Dictionary:
	return PLACES[PLACES.find_custom(func(place: Dictionary) -> bool: return place.group == Group.GAME)]


## How far he has come in a place, in a few words. Empty if nothing is saved there.
static func _so_far(place: Dictionary) -> String:
	if not place.has("save"):
		return ""
	var saved: Dictionary = load(place.save).read()
	if saved.is_empty():
		return ""
	var minutes := maxi(roundi(float(saved.get("clock", 0.0)) / 60.0), 1)
	return "%d %s so far" % [minutes, "minute" if minutes == 1 else "minutes"]


## Throws away what is saved, so the first click only asks. Looking elsewhere takes it back.
func _start_over(place: Dictionary, size: int) -> Button:
	var item := Ui.line("Start over", size, Callable())
	item.pressed.connect(func() -> void:
		if item.text == "Start over":
			item.text = "Start over? Click again"
		else:
			load(place.save).clear()
			_go(place.scene))
	item.focus_exited.connect(func() -> void: item.text = "Start over")
	return item


## The tab that was open last, so that it is still there when Esc opens the menu again.
static var _maps_shown := 0


func _places(development: bool) -> Control:
	_cards.clear()
	_views.clear()
	var page := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		page.add_theme_constant_override(side, 28)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 18)
	page.add_child(column)
	var top := header(ACT_1_DEVELOPMENT if development else "Maps")
	column.add_child(top)
	if development:
		_add_group(_view(column), "", Group.ACT_1_DEVELOPMENT)
		if not _cards.is_empty():
			_cards[0].grab_focus.call_deferred()
		return page
	_tabs = GuidePage.add_tabs(top, ["Now", "Legacy"], _show_maps)
	var now := _view(column)
	_add_group(now, "The game", Group.GAME)
	var section := Ui.button(ACT_1_DEVELOPMENT, show_page.bind(Page.ACT_1_DEVELOPMENT))
	section.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	now.add_child(section)
	_add_group(now, "Being worked on", Group.WORKSHOP)
	_add_group(_view(column), "Older prototypes and replaced versions", Group.LEGACY)
	return page


## One tab. It scrolls when there are more maps than fit.
func _view(into: Control) -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	into.add_child(scroll)
	_views.append(scroll)
	var view := VBoxContainer.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.alignment = BoxContainer.ALIGNMENT_CENTER
	view.add_theme_constant_override(&"separation", 12)
	scroll.add_child(view)
	return view


func _show_maps(index: int) -> void:
	_maps_shown = index
	for i in _views.size():
		_views[i].visible = i == index
		Ui.style(_tabs[i], i == index)
	for card in _cards:
		if card.is_visible_in_tree():
			card.grab_focus()
			return


func _add_group(view: Control, title: String, group: Group) -> void:
	var places := PLACES.filter(func(place: Dictionary) -> bool: return place.group == group)
	if places.is_empty():
		return
	if not title.is_empty():
		view.add_child(Ui.label(title, 27, Ui.SOFT))
	var grid := GridContainer.new()
	grid.columns = IN_A_ROW
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 20)
	view.add_child(grid)
	for place: Dictionary in places:
		var card := _card(place)
		_cards.append(card)
		if group == Group.LEGACY and _so_far(place):
			# The title screen offers this only for the game.
			var both := VBoxContainer.new()
			both.add_child(card)
			both.add_child(_start_over(place, 23))
			grid.add_child(both)
		else:
			grid.add_child(card)


func _card(place: Dictionary) -> Button:
	var game: bool = place.group == Group.GAME
	var card := picture_card(place.get("picture", ""), place.title, 30 if game else 23, GAME_CARD if game else CARD)
	card.set_meta(&"scene", place.scene)
	var words := Ui.label(place.about, 19, Ui.SOFT)
	words.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	words.custom_minimum_size.y = 54
	card.get_child(0).add_child(words)
	card.pressed.connect(_go.bind(place.scene))
	return card


## A frame to press, with a picture and a title in it. The mouse and the keys light it up.
static func picture_card(path: String, title: String, letters: int, area: Vector2) -> Button:
	var card := Button.new()
	card.custom_minimum_size = area
	frame_card(card)
	card.mouse_entered.connect(card.grab_focus)
	var inside := VBoxContainer.new()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 15)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_theme_constant_override(&"separation", 6)
	card.add_child(inside)
	if path.is_empty():
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		var picture := TextureRect.new()
		if ResourceLoader.exists(path):
			picture.texture = load(path)
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(picture)
	inside.add_child(Ui.label(title, letters, Ui.BONE))
	return card


static func frame_card(card: Button, chosen := false) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		card.add_theme_stylebox_override(state, Ui.frame("button_chosen" if chosen else "button", 5.0))
	card.add_theme_stylebox_override(&"focus", Ui.frame("card_focus", 5.0))


## The top of a page: a way back on the left and the title in the middle.
func header(title: String) -> Control:
	var top := Control.new()
	top.custom_minimum_size.y = 76
	var name_label := Ui.label(title, 46, Ui.BONE)
	name_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_label.offset_top = -8
	name_label.add_theme_constant_override(&"outline_size", 10)
	name_label.add_theme_color_override(&"font_outline_color", Color(Ui.INK, 0.6))
	top.add_child(name_label)
	var under := Ui.rule()
	under.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	under.offset_top = -21
	top.add_child(under)
	var back := Ui.button("Back", go_back)
	back.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top.add_child(back)
	back.grab_focus.call_deferred()
	return top


# --- What the other pages and places use --------------------------------------------------

static func button(text: String, action: Callable) -> Button:
	return Ui.button(text, action)


static func style(slab: Button, chosen := false) -> void:
	Ui.style(slab, chosen)


static func label(text: String, size: int, color: Color) -> Label:
	return Ui.label(text, size, color)


static func gap(height: float) -> Control:
	var room := Control.new()
	room.custom_minimum_size.y = height
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return room


static func panel() -> StyleBox:
	return Ui.panel()


static var _going_to := {}


## Covers the screen while a place gets ready, with a dim picture of where he is going.
static func loading_screen() -> Control:
	var back := ColorRect.new()
	back.color = NIGHT
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var picture: String = _going_to.get("picture", "")
	if not picture.is_empty() and ResourceLoader.exists(picture):
		var view := TextureRect.new()
		view.texture = load(picture)
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		view.modulate = Color(0.24, 0.28, 0.4)
		view.set_anchors_preset(Control.PRESET_FULL_RECT)
		back.add_child(view)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	middle.add_child(column)
	if _going_to:
		column.add_child(Ui.label(_going_to.title, 68, Ui.BONE))
		column.add_child(Ui.rule())
	column.add_child(Ui.label("Lighting the lanterns…", 26, Ui.GLOW))
	return back


func _carry_on() -> void:
	show_behind(false)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _go(scene: String) -> void:
	if _leaving:
		return
	_leaving = true
	for place in PLACES:
		if place.scene == scene:
			_going_to = place
	# Loading takes a moment, so show that something is happening.
	_content.visible = false
	add_child(loading_screen())
	await get_tree().process_frame
	await get_tree().process_frame
	Segment.arrive_at = &""
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)
