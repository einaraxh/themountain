extends RefCounted
## Everything edible, and what boars leave behind. Change the numbers here, or add a line
## and a model. No class_name: use preload.
##
## heal:       how much health it gives in all. He has 60.
## time:       seconds the slow part of that takes.
## saturation: how full it makes him, of 100. He can't eat what there is no room for.
## at_once:    the share he gets the moment he eats: 0, 0.25, 0.5, 0.75 or 1.

const APPLE := "apple"
const MEAT := "boar meat"
const ROAST := "roast boar"
const LARD := "lard"

const FOODS := {
	APPLE: {"heal": 10.0, "time": 8.0, "saturation": 15.0, "at_once": 0.25},
	MEAT: {"heal": 12.0, "time": 16.0, "saturation": 35.0, "at_once": 0.0},
	ROAST: {"heal": 40.0, "time": 10.0, "saturation": 50.0, "at_once": 0.5},
}
## How many of each he can carry.
const MOST := {APPLE: 10, MEAT: 6, ROAST: 6, LARD: 10}

const Lumps := preload("res://scripts/lump_mesh.gd")


static func has(title: String) -> bool:
	return MOST.has(title)


static func is_food(title: String) -> bool:
	return FOODS.has(title)


static func give(player: Player, title: String, amount: int) -> int:
	return player.pack.store(title, amount, MOST[title])


## Its four numbers in words, one line each.
static func about(title: String) -> PackedStringArray:
	var food: Dictionary = FOODS[title]
	return [
		"Health: %s" % _number(food.heal),
		"Over: %d s" % food.time,
		"At once: %d %%" % roundi(food.at_once * 100.0),
		"Saturation: %d" % food.saturation,
	]


static func _number(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0")


static func model(title: String) -> Node3D:
	var node := Node3D.new()
	var made := Lumps.new(3)
	match title:
		APPLE:
			made.lump(Transform3D.IDENTITY, Vector3(0.13, 0.12, 0.13), Color(0.80, 0.16, 0.12), 0.03)
			made.bar(Vector3(0, 0.10, 0), Vector3(0.02, 0.18, 0), 0.012, 0.01, Color(0.34, 0.22, 0.13), 4)
			made.lump(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.07, 0.16, 0)), Vector3(0.06, 0.012, 0.03), Color(0.40, 0.56, 0.20), 0.0, 5, 3)
		LARD:
			# A lump of white fat in a leaf.
			made.lump(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), Vector3(0.20, 0.05, 0.17), Color(0.42, 0.53, 0.25), 0.05, 7, 3)
			made.lump(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(0.14, 0.10, 0.12), Color(0.97, 0.93, 0.82), 0.06)
		_:
			var flesh := Color(0.80, 0.33, 0.30) if title == MEAT else Color(0.52, 0.27, 0.12)
			made.lump(Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0, 0.05, 0)), Vector3(0.13, 0.17, 0.12), flesh, 0.05)
			made.lump(Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0.05, 0.12, 0)), Vector3(0.10, 0.11, 0.125), flesh.lightened(0.16), 0.03)
			made.bar(Vector3(0.02, -0.08, 0), Vector3(0.07, -0.27, 0), 0.03, 0.025, Color(0.93, 0.89, 0.78), 5)
			made.lump(Transform3D(Basis.IDENTITY, Vector3(0.075, -0.28, 0)), Vector3(0.045, 0.035, 0.045), Color(0.93, 0.89, 0.78), 0.0, 6, 4)
	made.add_to(node)
	return node


static func crunch() -> AudioStream:
	return Effects._sound(&"crunch", 0.42, func(t: float) -> float:
		var bites := exp(-t * 38.0) + 0.7 * exp(-absf(t - 0.15) * 45.0) + 0.45 * exp(-absf(t - 0.29) * 45.0)
		return randf_range(-1.0, 1.0) * bites * (0.6 + 0.4 * sin(TAU * 110.0 * t)))
