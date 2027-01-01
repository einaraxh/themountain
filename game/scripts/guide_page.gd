class_name GuidePage
extends MarginContainer
## How to play: a card for each thing the dwarf can do, one at a time, and a list of every
## key. To add a card, copy an entry in CARDS; its picture is in images/guide.
## Keys are input actions, drawn by KeyCap.

const CARDS: Array[Dictionary] = [
	{"title": "Getting around", "picture": "walk", "about": "",
		"keys": [
			[KeyCap.MOVE, "Walk"],
			[[&"run"], "Run"],
			[[&"jump"], "Jump. Towards a ledge: pull yourself up"],
			[[&"cycle_weapon"], "Equip or cycle weapons"],
			[[&"slot_1", "to", &"slot_8", "or", &"next_tool"], "Change tool"],
			[[&"inventory"], "Open the pack"]]},
	{"title": "The boy", "picture": "boy",
		"about": "He rides on your back. There is only room for one load there, so put him down before you carry something heavy. He is a weight, too: in a basket, or on a lever. Look at an apple tree or a cabin while you hold him up, and he is marked to fly there.",
		"keys": [
			[[&"boy"], "Hold: lift him up. Let go: put him down, or throw him to the mark"],
			[[&"boy"], "Beside him: pick him up"],
			[[&"aim"], "While you hold him: onto your back again"]]},
	{"title": "Food", "picture": "food",
		"about": "Food gives health, some at once and the rest over time. Only the best one works at a time, and a weaker one waits behind it with the time they share cut away. Saturation shows how full you are: you cannot eat what there is no room for. Nobody starves. Apples hang high, so throw the boy at them. Boars leave meat to roast over a fire, and lard.",
		"keys": [
			[[&"fire"], "Eat what you hold"],
			[[&"grab"], "Hang meat over the fire, and take it down"],
			[[&"inventory"], "In the pack: right-click food to eat it"]]},
	{"title": "Iron scrap", "picture": "bench",
		"about": "Everything you make costs scrap. It lies where people used to work, and up where it is hard to reach. Workbenches turn it into tools and pitons.",
		"keys": [
			[[&"grab"], "Gather scrap, use a workbench, pick up, push, turn"]]},
	{"title": "Axe", "picture": "axe",
		"about": "Goes for the marked enemy in front of you, and leaps at one just out of reach. After two hits he spins round and hits everyone in front.",
		"keys": [
			[[&"fire"], "Strike. Hold to keep going"],
			[[Execution.ACTION], "Finish the marked, weakened enemy"]]},
	{"title": "Pack and ammo", "picture": "pack",
		"about": "Shells and powder appear along the walls. Walk over them to put them in the pack. Guns reload by themselves while in hand.",
		"keys": [
			[[&"inventory"], "Open the pack. Drag things where you want them"]]},
	{"title": "Build a rope route", "picture": "nail",
		"about": "A line runs between two anchors: a plate on a wall, by the ground, or a clamp on the edge of a ledge. Point close to either and the piton becomes one. You cannot climb over an edge: the way out is an anchor you place there. You can only build while your harness is locked.",
		"keys": [
			[[&"grab"], "At an anchor: onto its rope, or the wall if it has none"],
			[[&"run", "+", &"fire"], "Hold and point, then click to place it"],
			[[&"fire"], "Hammer in a piton: strike at the right moment"],
			[[&"take_down"], "Pull out the end of a line, if something else holds you"]]},
	{"title": "Climb a route", "picture": "rope",
		"about": "Any tool will do. Look at the anchor you want to get on. To get back onto the rope from the wall, climb close to it.",
		"keys": [
			[KeyCap.MOVE, "Glide along the rope, or climb around a piton"],
			[[&"grab"], "Rope or piton. At an anchor: on and off"],
			[[&"let_go"], "Let go"],
			[[&"grab"], "Knocked off: catch the rope as the ring closes on it"]]},
	{"title": "Split the line", "picture": "ring",
		"about": "Lock the harness to a piton in the middle of a line, and the next one starts a new line from there. Point at a piton or anchor that is already there to join the lines. 30 m of rope reaches from the nearest anchor, so more anchors take you further.",
		"keys": [
			[[&"grab"], "Lock to the nearest piton"],
			[[&"run", "+", &"fire"], "Place a piton"]]},
	{"title": "Loose rock", "picture": "loose",
		"about": "Dark, cracked rock comes down if you stay too long or strike badly. The more dust falls, the closer it is. It takes ropes with it. A piton in solid rock before it, off to the side, can save you.",
		"keys": []},
	{"title": "Zipline", "picture": "zipline",
		"about": "Pick it with the hammer in hand. Point at flat ground for a frame or at a wall for a bracket. Then turn to a lower place, and point out where to throw the boy. He sits down there and waits until you pick him up.",
		"keys": [
			[[&"aim"], "Hammer: piton or zipline. Also takes a step back"],
			[[&"fire"], "Point, then click to place it or throw"],
			[[&"take_down"], "Take the zipline down"]]},
	{"title": "Blunderbuss", "picture": "blunderbuss",
		"about": "Hits everything in a short, wide cone, and kicks hard. One load of powder at a time, slow to reload.",
		"keys": [
			[[&"fire"], "Fire"]]},
	{"title": "Shotgun", "picture": "shotgun",
		"about": "Two shells. Reaches further, but each hits one enemy: the marked one, nearest the middle of the screen.",
		"keys": [
			[[&"fire"], "Fire"]]},
	{"title": "Goats", "picture": "bait",
		"about": "They leap from boulder to boulder, right through you if you hang in the way, and stare before they do. The boy can throw bait onto a boulder. While a goat eats, it leaves you alone.",
		"keys": [
			[[&"aim"], "Hold to aim. It picks a boulder in range"],
			[[&"fire"], "Throw"]]},
]

const KEYS: Array[Dictionary] = [
	{"title": "Moving", "keys": [
		[KeyCap.MOVE, "Walk and climb"],
		[[KeyCap.MOUSE], "Look around"],
		[[&"run"], "Run. Standing still or on a wall, with the hammer: hold to point"],
		[[&"jump"], "Jump. Towards a ledge, he pulls himself up"],
		[[DodgeRoll.ACTION], "Dodge roll. Up to three rolls recharge over time"],
		[[&"grab"], "Get on and off a rope, pick up, push, turn"],
		[[&"boy"], "Hold: lift the boy. Let go: put him down or throw him. Also picks him up"],
		[[&"helmet"], "Helmet on or off"],
		[[&"let_go"], "Let go of the rope or zipline"]]},
	{"title": "Tools", "keys": [
		[[&"fire"], "Use the tool"],
		[[&"aim"], "Hammer: choose what to build. Bait: hold to aim"],
		[[&"take_down"], "Take away a piton, anchor or zipline"],
		[[&"cycle_weapon"], "Equip or cycle weapons in your pack"],
		[[&"next_tool"], "Next or previous tool"],
		[[&"slot_1", "to", &"slot_8"], "The tool in that slot. An empty slot: bare hands"],
		[[&"inventory"], "Open the pack, to move things between it and the bar"]]},
	{"title": "Game", "keys": [
		[[&"ui_cancel"], "Menu"],
		[[&"toggle_help"], "How to play"],
		[[&"restart"], "Start over, ropes too"],
		[[&"shortcut"], "Between the mountain and the mine"],
		[[&"next_look"], "Next graphics style"],
		[[&"hammer_kind"], "Next way of hammering"]]},
	{"title": "For testing", "keys": [
		[[&"dev_melee"], "Tune combat for this map"],
		[[&"dev_weapon"], "Equip and tune the dev weapon"],
		[[&"dev_info"], "Box to copy: map, location, looking at"],
		[[&"dev_spawn"], "Spawn an enemy where the view points"],
		[[&"take_down"], "Look at a training dummy to remove it"],
		[[&"item_list"], "All items: click to get them"],
		[[&"toggle_god_mode"], "God mode: fly, and nothing hurts"],
		[[&"toggle_free_climbing"], "Free climbing without rope"],
		[[&"toggle_grip"], "Grip limit when climbing freely"],
		[[&"toggle_fog"], "Mountain: height fog"],
		[[&"toggle_clouds"], "Mountain: cloud sheets"],
		[[&"toggle_taper"], "Mountain: shape of the base"]]},
]

var _tabs: Array[Button] = []
var _views: Array[Control] = []
var _lines: Array[Button] = []
var _board := PanelContainer.new()
var _shown := -1


func _init(menu: Menu) -> void:
	Segment.DevInfo.listen()
	Segment.DevMelee.listen()
	Segment.DevWeapon.listen()
	Segment.DevSpawn.listen()
	Hud.AllItems.listen()
	DodgeRoll.listen_for(DodgeRoll.ACTION, DodgeRoll.KEY)
	DodgeRoll.listen_for(Execution.ACTION, Execution.KEY)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		add_theme_constant_override(side, 28)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	add_child(column)
	var top := menu.header("How to play")
	column.add_child(top)
	_tabs = add_tabs(top, ["Cards", "All keys"], _show_tab)
	_views = [_cards(), _all_keys()]
	for view in _views:
		view.size_flags_vertical = SIZE_EXPAND_FILL
		column.add_child(view)
	_show_card(0)
	_show_tab(0)


## Two or more slabs on the right of a page's header. `show` gets the number of the one
## pressed.
static func add_tabs(top: Control, titles: Array[String], show: Callable) -> Array[Button]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.add_child(row)
	var tabs: Array[Button] = []
	for title in titles:
		var tab := Ui.button(title, show.bind(tabs.size()))
		tabs.append(tab)
		row.add_child(tab)
	return tabs


func _show_tab(index: int) -> void:
	for i in _views.size():
		_views[i].visible = i == index
		Ui.style(_tabs[i], i == index)


# --- One card at a time -----------------------------------------------------------------

func _cards() -> Control:
	var middle := CenterContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 40)
	middle.add_child(row)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 330
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override(&"separation", 2)
	row.add_child(list)
	for i in CARDS.size():
		var item := Ui.line(CARDS[i].title, 27, _show_card.bind(i))
		item.focus_entered.connect(_show_card.bind(i))
		_lines.append(item)
		list.add_child(item)
	_board.custom_minimum_size = Vector2(960, 700)
	_board.add_theme_stylebox_override(&"panel", Ui.panel(36.0))
	row.add_child(_board)
	return middle


func _show_card(index: int) -> void:
	if index == _shown:
		return
	_shown = index
	for i in _lines.size():
		Ui.mark_line(_lines[i], i == index)
	for old in _board.get_children():
		_board.remove_child(old)
		old.queue_free()
	var entry := CARDS[index]
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override(&"separation", 14)
	_board.add_child(inside)
	var picture := TextureRect.new()
	var path := "res://images/guide/%s.jpg" % entry.picture
	if ResourceLoader.exists(path):
		picture.texture = load(path)
	picture.size_flags_vertical = SIZE_EXPAND_FILL
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	inside.add_child(picture)
	inside.add_child(Ui.text(entry.title, 40, Ui.BONE))
	if entry.get("about", ""):
		inside.add_child(Ui.text(entry.about, 22, Ui.BONE))
	_add_keys(inside, entry.keys, 21)


# --- Every key ----------------------------------------------------------------------------

func _all_keys() -> Control:
	var middle := CenterContainer.new()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 20)
	middle.add_child(grid)
	for entry in KEYS:
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 640
		card.add_theme_stylebox_override(&"panel", Ui.panel(32.0))
		grid.add_child(card)
		var inside := VBoxContainer.new()
		inside.add_theme_constant_override(&"separation", 7)
		card.add_child(inside)
		inside.add_child(Ui.text(entry.title, 30, Ui.BONE))
		_add_keys(inside, entry.keys, 20)
	return middle


func _add_keys(into: VBoxContainer, lines: Array, letters: int) -> void:
	for line: Array in lines:
		var row := KeyCap.row(line[0])
		row.add_child(Menu.gap(0))
		var what := Ui.text(line[1], letters, Ui.SOFT)
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(what)
		into.add_child(row)
