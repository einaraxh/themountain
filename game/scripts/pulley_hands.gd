class_name PulleyHands
extends WallHands
## E sets the winch on an edge if there is nothing else to use, and C beside it packs it up.


func _unhandled_input(event: InputEvent) -> void:
	var winch_ := _winch()
	if winch_ and event.is_action_pressed(&"boy") and not player.busy and winch_.can_pack():
		winch_.pack_up()
	else:
		super(event)


func _nearest() -> Node3D:
	var winch_ := _winch()
	var best := super()
	if best == null and winch_ and winch_.offer(self) != "":
		return winch_
	return best


func _winch() -> PulleyRig:
	return get_tree().get_first_node_in_group(&"pulley_rig") as PulleyRig
