extends RefCounted
## Sample quantities and equipment live here. The real pack and player are never used.

const Food := preload("res://scripts/food.gd")
const Nourishment := preload("res://scripts/nourishment.gd")
const Sword := preload("res://scripts/rusty_shortsword.gd")
const AxeSample := preload("res://scripts/rusty_axe.gd")
const Mace := preload("res://scripts/rusty_mace.gd")

const MAX_HEALTH := 60.0

var items: Array[Dictionary] = []
var equipped := ""
var health := 0.0
var nourishment: Nourishment


func reset() -> void:
	equipped = "Rusty shortsword"
	health = 26.0
	nourishment = Nourishment.new()
	items = [
		_weapon(Sword.new(), "Edged weapon", "Two quick cuts and a thrust. Easy to draw on a ledge."),
		_weapon(AxeSample.new(), "Hafted weapon", "A chipped quarry axe. Hits hard and recovers slowly."),
		_weapon(Mace.new(), "Blunt weapon", "A short iron mace that can interrupt a winding blow."),
		_food(Food.ROAST, 2, "Fire-roasted boar. A filling meal for the climb."),
		_food(Food.APPLE, 4, "A tart apple from the lower slopes."),
		_food(Food.MEAT, 1, "Fresh from the hunt. Its healing comes slowly."),
		_supply(BasinGoods.PITONS, 4, "Climbing hardware", "Iron spikes for setting a rope in solid stone."),
		_supply(BasinGoods.SCRAP, 12, "Salvaged metal", "Rusty offcuts gathered around the old works."),
		_supply(BasinGoods.PLANKS, 5, "Lumber", "Rough-sawn boards from the mill."),
	]


func tick(delta: float) -> void:
	# Leave room for trying another ration as in the actual game.
	nourishment.idle = 0.0
	health = minf(MAX_HEALTH, health + nourishment.pass_time(delta))


func eat(item: Dictionary) -> void:
	item.count -= 1
	health = minf(MAX_HEALTH, health + nourishment.eat(item.id))


func food_objection(item: Dictionary) -> String:
	return "Stack empty" if item.count == 0 else nourishment.objection(item.id, health, MAX_HEALTH)


func _weapon(tool: Axe, kind: String, description: String) -> Dictionary:
	var bounds := tool.damage_range()
	var damage := str(bounds.x) if bounds.x == bounds.y else "%d–%d" % [bounds.x, bounds.y]
	var reach := ["Reach", "Map-tuned"]
	if not is_zero_approx(tool.range_bonus):
		reach = ["Reach bonus", "+%.2f m" % tool.range_bonus]
	var item := {
		"id": tool.title, "category": 1, "kind": kind, "description": description,
		"icon": ItemIcon.of(tool.title, tool.icon_model),
		"facts": [
			["Damage", damage],
			reach,
			["Recovery", "%.2f s" % tool.strike_time],
			["Interrupts windups", "Yes" if tool.interrupts_windups else "—"],
		],
	}
	tool.free()
	return item


func _food(id: String, count: int, description: String) -> Dictionary:
	var food: Dictionary = Food.FOODS[id]
	var instant: float = food.heal * food.at_once
	var gradual: float = food.heal - instant
	var recovery := "+%s HP / %d s" % [Food._number(gradual), food.time] if gradual > 0 else "—"
	return {
		"id": id, "category": 2, "kind": "Provision", "description": description,
		"icon": ItemIcon.of(id, Food.model.bind(id)), "count": count,
		"facts": [
			["Total healing", "+%d HP" % food.heal],
			["Instant healing", "+%s HP" % Food._number(instant)],
			["Gradual healing", recovery],
			["Saturation", "+%d" % food.saturation],
		],
	}


func _supply(id: String, count: int, kind: String, description: String) -> Dictionary:
	return {
		"id": id, "category": 3, "kind": kind, "description": description,
		"icon": ItemIcon.of(id, BasinGoods.model.bind(id)), "count": count, "capacity": BasinGoods.MOST[id],
		"facts": [],
	}
