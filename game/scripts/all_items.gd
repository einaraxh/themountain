extends PanelContainer
## For testing: everything there is, beside the open pack. Click for a full stack, right-click
## for one. Letting go of a stack on it throws the stack away. F7 opens and closes it.

const Food := preload("res://scripts/food.gd")

const ACTION := &"item_list"
const COLUMNS := 4
## Tools he may not have with him: made when they are asked for.
const MORE_TOOLS: Array[String] = [
	"res://scripts/crossbow.gd",
	"res://scripts/torch_tool.gd",
	"res://scripts/rusty_shortsword.gd",
	"res://scripts/rusty_axe.gd",
	"res://scripts/rusty_mace.gd",
]

## Stays open or shut until the game is quit.
static var open := false

## Title, how many go in a stack (0 for a tool), and the tool or its script.
var _things: Array[Dictionary] = []
var _slots: Array[ItemSlot] = []
var _words := Label.new()
var _player: Player


static func listen() -> void:
	DodgeRoll.listen_for(ACTION, KEY_F7)


func _init(player: Player) -> void:
	_player = player
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", Ui.panel(26.0))
	_find_things()
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	column.add_child(Ui.text("All items", 30, Ui.BONE))
	var grid := GridContainer.new()
	grid.mouse_filter = MOUSE_FILTER_IGNORE
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", int(ItemSlot.GAP))
	grid.add_theme_constant_override(&"v_separation", int(ItemSlot.GAP))
	column.add_child(grid)
	for thing in _things:
		var slot := ItemSlot.new()
		slot.custom_minimum_size = Vector2.ONE * ItemSlot.SIDE
		slot.item = PackItem.new()
		slot.item.title = thing.title
		slot.item.tool = thing.tool if not thing.tool is Gun else null
		if thing.most == 0:
			slot.item.model = thing.model
		grid.add_child(slot)
		_slots.append(slot)
	var hint := Ui.text("", 18, Ui.SOFT)
	_words = hint
	hint.custom_minimum_size = Vector2(COLUMNS * (ItemSlot.SIDE + ItemSlot.GAP) - ItemSlot.GAP, 50)
	column.add_child(hint)


func _find_things() -> void:
	for title: String in Food.MOST:
		_things.append({"title": title, "most": Food.MOST[title], "tool": null})
	for title: String in BasinGoods.MOST:
		_things.append({"title": title, "most": BasinGoods.MOST[title], "tool": null})
	var known: Array[String] = []
	var tools: Array[Tool] = []
	for child in _player.visual.get_children():
		if child is Tool and not child in _player.nothing_in_hand():
			tools.append(child)
	for tool in tools:
		var gun := tool as Gun
		if gun and gun.max_ammo > 0 and not BasinGoods.has(gun.ammo_name) and not known.has(gun.ammo_name):
			known.append(gun.ammo_name)
			_things.append({"title": gun.ammo_name, "most": gun.max_ammo, "tool": null})
	for tool in tools:
		known.append(tool.title)
		_things.append({"title": tool.title, "most": 0, "tool": tool, "model": tool.icon_model})
	for path in MORE_TOOLS:
		var made: Tool = (load(path) as GDScript).new()
		if known.has(made.title):
			made.free()
			continue
		# Only for its picture and its name, until he gets one.
		made.visible = false
		_things.append({"title": made.title, "most": 0, "tool": null, "script": path, "model": func() -> Node3D:
			if path.ends_with("crossbow.gd"):
				return Crossbow.model()
			var copy: Tool = (load(path) as GDScript).new()
			var shown := copy.icon_model()
			if shown != copy:
				copy.free()
			return shown})
		made.free()


func _process(_delta: float) -> void:
	size = get_combined_minimum_size() # Lines of words know their height only once they have a width.
	position.y = maxf((get_viewport_rect().size.y - size.y) / 2.0, 12.0)
	var under := _slot_at(get_global_mouse_position())
	for i in _slots.size():
		_slots[i].pointed_at = i == under
	_words.text = Ui.start_of_line(_things[under].title) if under >= 0 else "Click: a full stack. Right click: one. Drop a stack here to throw it away"


func _slot_at(point: Vector2) -> int:
	return _slots.find_custom(func(slot: ItemSlot) -> bool: return slot.get_global_rect().has_point(point))


func covers(point: Vector2) -> bool:
	return get_global_rect().has_point(point)


## Gives him what the mouse points at.
func click(point: Vector2, all: bool) -> void:
	var under := _slot_at(point)
	if under < 0:
		return
	var thing := _things[under]
	if thing.most > 0:
		_player.pack.store(thing.title, thing.most if all else 1, thing.most)
	elif _player.pack.has_room():
		var tool: Tool = thing.tool
		if tool == null:
			tool = (load(thing.script) as GDScript).new()
			thing.tool = tool
		_player.learn(tool)
