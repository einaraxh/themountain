class_name WallHands
extends Hands
## On small ledges everything lies close together. What he can do comes before what he
## is told that he cannot.


func _nearest() -> Node3D:
	var best: Node3D = null
	var best_rank := INF
	var ahead := -player.visual.global_basis.z
	for thing: Node3D in get_tree().get_nodes_in_group(&"usable"):
		var to: Vector3 = (thing.call(&"spot") as Vector3) - player.global_position
		if absf(to.y) > 1.8:
			continue
		to.y = 0.0
		if to.length() > reach or not (thing.call(&"offer", self) as String).begins_with("E:"):
			continue
		var rank := to.length() + ahead.angle_to(to) / PI * 1.5
		if rank < best_rank:
			best_rank = rank
			best = thing
	return best if best else super()
