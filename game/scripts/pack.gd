class_name Pack
extends RefCounted
## What the dwarf carries. The first slots are the bar at the bottom of the screen, the
## rest are in the pack on his back. A slot holds one tool or one stack.

signal changed

const BAR := 8
const SLOTS := 24

## Preferred slots for items that are picked up again.
var _places := {}
## The Q shortcut tracks the item even when it moves between slots.
var weapon: PackItem
var _slots: Array[PackItem] = []


func _init() -> void:
	_slots.resize(SLOTS)


func at(slot: int) -> PackItem:
	return _slots[slot]


## The tool in a slot, or null when it is empty or holds something else.
func tool_at(slot: int) -> Tool:
	return _slots[slot].tool if _slots[slot] else null


## -1 if he doesn't have it.
func slot_of_tool(tool: Tool) -> int:
	return _slots.find_custom(func(item: PackItem) -> bool: return item != null and item.tool == tool)


## Tools go on the bar while there is room.
func add_tool(tool: Tool) -> void:
	var item := PackItem.new()
	item.title = tool.title
	item.tool = tool
	item.tool_script = tool.get_script()
	if tool is Axe or tool is Gun:
		if _place(item, BAR) and weapon == null:
			weapon = item
	else:
		_place(item, 0)


func clear() -> void:
	weapon = null
	_slots.fill(null)
	changed.emit()


## How many he has of something that comes in a stack.
func count(title: String) -> int:
	var item := _find(title)
	return item.count if item else 0


## Returns how many there was room for. There is one stack of each kind.
func store(title: String, amount: int, most: int) -> int:
	var item := _find(title)
	if item == null:
		item = PackItem.new()
		item.title = title
		if amount <= 0 or not _place(item, BAR):
			return 0
	item.most = most
	var taken := clampi(most - item.count, 0, amount)
	item.count += taken
	changed.emit()
	return taken


func take(title: String, amount: int) -> void:
	var item := _find(title)
	if item == null:
		return
	item.count -= amount
	if item.count <= 0:
		_slots[_slots.find(item)] = null
	changed.emit()


func has_room() -> bool:
	return null in _slots


## Throws away the whole stack in a slot. Tools stay.
func discard(slot: int) -> void:
	if _slots[slot] and _slots[slot].tool_script == null:
		_slots[slot] = null
		changed.emit()


## Moves what is in one slot to another. They trade places if both hold something.
func swap(from: int, to: int) -> void:
	var item := _slots[from]
	_slots[from] = _slots[to]
	_slots[to] = item
	for slot in SLOTS:
		if _slots[slot]:
			_places[_slots[slot].title] = slot
	changed.emit()


func _find(title: String) -> PackItem:
	for item in _slots:
		if item and item.tool_script == null and item.title == title:
			return item
	return null


## Where it was last time, else the first free slot from `first` on, else any free slot.
func _place(item: PackItem, first: int) -> bool:
	var slot: int = _places.get(item.title, -1)
	if slot < 0 or _slots[slot]:
		slot = _slots.find(null, first)
	if slot < 0:
		slot = _slots.find(null)
	if slot < 0:
		return false
	_slots[slot] = item
	_places[item.title] = slot
	changed.emit()
	return true
