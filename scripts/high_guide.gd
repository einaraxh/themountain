class_name HighGuide
extends BasinGuide
## Where the boy points when his father has been at a loss for a while, in the new act 1.


func goal() -> Dictionary:
	var act := basin as HighAct
	var player := act.player
	var iron := player.pack.count(BasinGoods.SCRAP)
	var land := act.land
	if not player.axe in player.tools:
		return {"what": "bench", "at": act.bench + Vector3.UP, "text": "The boy points at the workbench."} if iron >= 2 else _to_iron()
	if not act.lift.opened:
		if not player.hammer in player.tools and player.global_position.z > -40.0:
			return {"what": "gear", "at": act.gear + Vector3.UP, "text": "The boy has seen something by the path."}
		return {"what": "lift", "at": act.lift.low_place() + Vector3.UP * 5.0, "text": "The boy points at the old lift on its rock."}
	var load := act.cog_at_hand()
	if act.step == HighAct.GATHER_COG or act.step == HighAct.SECOND_COG:
		if load:
			return {"what": "carry", "at": load.global_position, "text": "The boy points at the cog."}
		if not act.cluster.is_cleared():
			return {"what": "nests", "at": SawmillLand.HEART + Vector3.UP * 2.0, "text": "The boy points at the sawmill. He does not like it."}
		if not act.saw.water:
			return {"what": "river", "at": HighAct.KEY_LOG, "text": "The boy points at the river, up on the bluff."}
		if iron < SawBench.IRON:
			return _to_iron()
		return {"what": "saw", "at": SawBench.MIDDLE + Vector3.UP * 1.5, "text": "The boy points at the saw."}
	if act.step == HighAct.FIT_FIRST:
		return {"what": "fit", "at": act.lift.low_axle.global_position + Vector3.UP * 1.3, "text": "The boy points at the lift. The axle is bare."}
	if act.step == HighAct.UP_THE_WALL:
		if player.global_position.y < 50.0:
			return {"what": "arch", "at": Vector3(84, 24, -46) if player.global_position.x < 84.0 else Vector3(112, 24, -48), "text": "The boy points up. A long way up."}
		return {"what": "top", "at": act.lift.top_axle.global_position + Vector3.UP * 1.3, "text": "The boy points at the other lift."}
	if act.step == HighAct.RIDE:
		return {"what": "ride", "at": act.lift.lift.global_position + Vector3.UP, "text": "The boy wants to ride."}
	return {}


func _to_iron() -> Dictionary:
	var here := basin.player.global_position
	var spots: Array[Vector3] = [(basin as HighAct).boat + Vector3.UP * 0.6]
	for pile in basin.find_children("*", "ScrapPile", false, false):
		if absf(pile.position.y - here.y) < 5.0 and not HighActLand.in_yard(pile.position):
			spots.append(pile.position + Vector3.UP * 0.4)
	return {"what": "iron", "at": _closest(spots), "text": "The boy has seen something that glints."}
