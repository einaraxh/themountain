extends RefCounted
## What food does to the dwarf: how full he is, and the health it is still giving him.
## Regeneration never stacks. Only the highest one counts, and a lower one is worth only the
## time it lasts beyond that: it waits behind it with the rest cut away. That holds whichever
## he ate first. An empty stomach does no harm.

const Food := preload("res://scripts/food.gd")

const FULL := 100.0
## Saturation he loses per second, while somebody is playing.
const DRAIN := 0.5
## Seconds without a key, a click or a move of the mouse before he counts as left alone.
const AWAY := 15.0

var saturation := 0.0
## Highest first, and each lasts longer than the one before it. `rate` is health per second
## and `left` is seconds from now, so the wait behind the others is part of it.
var regens: Array[Dictionary] = []
var idle := 0.0


## Why he can't eat it now, or "".
func objection(title: String, health: float, most: float) -> String:
	var food: Dictionary = Food.FOODS[title]
	if saturation + food.saturation > FULL:
		return "Too full for that"
	if food.at_once > 0.0 and health < most:
		return ""
	return "Better food is still at work" if food.at_once < 1.0 and _is_covered(_regen_of(title)) else ""


## Returns the health he gets at once.
func eat(title: String) -> float:
	var food: Dictionary = Food.FOODS[title]
	saturation = minf(saturation + food.saturation, FULL)
	if food.at_once < 1.0:
		_add(_regen_of(title))
	return food.heal * food.at_once


func _regen_of(title: String) -> Dictionary:
	var food: Dictionary = Food.FOODS[title]
	return {"title": title, "rate": food.heal * (1.0 - food.at_once) / food.time, "left": food.time}


func _is_covered(regen: Dictionary) -> bool:
	return regens.any(func(one: Dictionary) -> bool:
		return one.rate >= regen.rate - 0.0001 and one.left >= regen.left - 0.05)


func _add(regen: Dictionary) -> void:
	regens.append(regen)
	regens.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.left > b.left if is_equal_approx(a.rate, b.rate) else a.rate > b.rate)
	var kept: Array[Dictionary] = []
	for one in regens:
		if kept.is_empty() or one.left > kept[-1].left:
			kept.append(one)
	regens = kept


## Returns the health gained in this moment.
func pass_time(delta: float) -> float:
	idle += delta
	if idle < AWAY:
		saturation = maxf(saturation - DRAIN * delta, 0.0)
	var gained := 0.0
	var before := 0.0
	for one in regens:
		var until := minf(one.left, delta)
		gained += one.rate * maxf(until - before, 0.0)
		before = maxf(before, until)
		one.left -= delta
	regens = regens.filter(func(one: Dictionary) -> bool: return one.left > 0.0)
	return gained


## Each one in its turn: title, rate, and the seconds it has for itself.
func turns() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var before := 0.0
	for one in regens:
		found.append({"title": one.title, "rate": one.rate, "time": one.left - before})
		before = one.left
	return found


## Health that is still to come.
func coming() -> float:
	var sum := 0.0
	for turn in turns():
		sum += turn.rate * turn.time
	return sum
