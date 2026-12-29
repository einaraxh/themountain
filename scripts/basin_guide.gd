class_name BasinGuide
extends Node
## Knows what is next in act 1, for when he does not. If he has been at a loss for a while,
## the boy points the way. Nothing is written on the screen but a few words the first time.

## Seconds without getting anywhere before the boy points, and between the times.
const PATIENCE := 45.0
const AGAIN := 30.0
const POINTING := 5.0
## Closer than this he has most likely seen it himself, and gets twice as long.
const CLOSE := 7.0
const EARSHOT := 14.0

var basin: Segment

var _what := ""
var _lost := 0.0
var _nearest := INF
var _told := {}


## Where to go now, and what the boy is on about.
func goal() -> Dictionary:
	var player := basin.player
	var pack := player.pack
	var iron := pack.count(BasinGoods.SCRAP)
	match basin.step:
		0:
			return _to_bench("The boy points at the workbench.") if iron >= 2 else _to_iron()
		1:
			return {"what": "hammer", "at": Vector3(-21, 7, -101) if player.global_position.z > -99.0 else Vector3(-21, 5, -121), "text": "The boy points at the gate in the cliff."}
		2:
			if pack.count(BasinGoods.PITONS) == 0:
				return _to_bench("Iron, a hammer and a bench. The boy looks at you.") if iron >= 1 else _to_iron()
			return _up()
		3:
			return {"what": "jam", "at": LogRun.KEY, "text": "The boy points at the river."} if player.global_position.y > 17.0 else _up()
		4, 5:
			return _at_the_mill(iron)
		6:
			if basin.bridges[0].chained:
				return {"what": "wall", "at": Vector3(105.5, 17, -48), "text": "The boy points up the pale rock."} if player.global_position.y < 18.0 else {"what": "second bridge", "at": Vector3(120, 23, -24), "text": "Two baskets. The boy counts on his fingers."}
			return {"what": "bridge", "at": Vector3(77, 13, -45), "text": "The boy points up at the terraces."} if player.global_position.y > 8.0 else {"what": "ramp", "at": Vector3(34, 5, -66), "text": "The boy points up at the terraces."}
		7:
			return {"what": "lift", "at": BasinPlan.LIFT_HIGH + Vector3.UP * 3.0, "text": "The boy points at the old lift."}
	return {}


func _at_the_mill(iron: int) -> Dictionary:
	var mill: Sawmill = basin.mill
	var saw := Vector3(BasinPlan.YARD.x, BasinPlan.YARD_LEVEL + 1.5, BasinPlan.YARD.y)
	for nest: Variant in mill.nests:
		if is_instance_valid(nest) and nest.health > 0:
			return {"what": "nests", "at": saw, "text": "The boy points at the sawmill. He does not like it."}
	if not mill.has_blade:
		if basin.player.pack.count(BasinGoods.BLADE):
			return {"what": "fit", "at": saw, "text": "The boy points at the saw."}
		return _to_bench("A saw needs a blade, and a blade needs a workbench.") if iron >= 5 else _to_iron()
	if mill.cog == null:
		if basin.river.stock == 0 and basin.river._floating.is_empty() and basin.player.pack.count(BasinGoods.PLANKS) < Sawmill.COG_PLANKS:
			return {"what": "trees", "at": Vector3(LogRun.TREES[3].x, 22, LogRun.TREES[3].y), "text": "The boy points at the trees by the river."}
		return {"what": "saw", "at": saw, "text": "The boy points at the saw."}
	return {"what": "saw", "at": mill.cog.global_position, "text": "The boy points at the cog."}


## The pale steps up to the forest, one at a time.
func _up() -> Dictionary:
	var height := basin.player.global_position.y
	var at := Vector3(15, 7, -91) if height < 8.0 else Vector3(26, 13, -95.5) if height < 14.0 else Vector3(36, 19, -99)
	return {"what": "up", "at": at, "text": "The boy points up the pale rock."}


func _to_bench(text: String) -> Dictionary:
	return {"what": "bench", "at": _closest(basin.benches), "text": text}


func _to_iron() -> Dictionary:
	var here := basin.player.global_position
	var spots: Array[Vector3] = [Vector3(5.2, 1.0, 0.3)] # The wreck never runs out.
	for pile in basin.find_children("*", "ScrapPile", false, false):
		if absf(pile.position.y - here.y) < 4.0:
			spots.append(pile.position + Vector3.UP * 0.4)
	return {"what": "iron", "at": _closest(spots), "text": "The boy has seen something that glints."}


func _closest(spots: Array[Vector3]) -> Vector3:
	var here := basin.player.global_position
	var best := spots[0]
	for spot in spots:
		if spot.distance_to(here) < best.distance_to(here):
			best = spot
	return best


func _physics_process(delta: float) -> void:
	var player := basin.player
	var next := goal()
	if next.is_empty() or basin.is_away():
		_lost = 0.0
		return
	var far: float = player.global_position.distance_to(next.at)
	if next.what != _what:
		_what = next.what
		_lost = 0.0
		_nearest = far
	elif far < _nearest - 4.0:
		# He is on his way.
		_nearest = minf(far, _nearest)
		_lost = minf(_lost, PATIENCE - AGAIN)
	_lost += delta * (0.5 if far < CLOSE else 1.0)
	var son := player.son
	var near := son.state == Son.State.CARRIED or (son.state == Son.State.WAITING and son.global_position.distance_to(player.global_position) < EARSHOT)
	if _lost < PATIENCE or not near or player.state != Player.State.GROUND or player.aiming:
		return
	_lost = PATIENCE - AGAIN
	_nearest = far
	point(next)


func point(next: Dictionary) -> void:
	var son := basin.player.son
	son.point_at(next.at, POINTING)
	Effects.play(basin, son.global_position, Effects.twang(), 1.9, -10.0)
	_send_spark(son.global_position + Vector3.UP * 0.35, next.at)
	if not _told.has(_what):
		_told[_what] = true
		basin.hud.say(next.text, 4.0)


## A warm mote that sets off the way he points, for the eye to follow.
func _send_spark(from: Vector3, to: Vector3) -> void:
	var way := to - from
	var end := from + way.limit_length(17.0) + Vector3.UP * 0.8
	var over := from.lerp(end, 0.4) + Vector3.UP * 2.4
	for i in 7:
		var mote := BasinBuildings.glow(basin, from, Vector3.ONE * (0.2 - i * 0.022), Color(1.0, 0.80 - i * 0.04, 0.36))
		mote.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
		mote.scale = Vector3.ONE * 0.001
		var fly := mote.create_tween()
		fly.tween_interval(0.25 + i * 0.075)
		fly.tween_property(mote, "scale", Vector3.ONE, 0.1)
		fly.tween_method(func(t: float) -> void:
			mote.global_position = from.bezier_interpolate(over, end, end, t)
			mote.rotation = Vector3(t * 9.0, t * 7.0, i), 0.0, 1.0, 2.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_property(mote, "scale", Vector3.ONE * 0.001, 0.35)
		fly.tween_callback(mote.queue_free)
