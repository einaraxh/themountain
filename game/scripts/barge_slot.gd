class_name BargeSlot
extends Node3D
## The cradle on the foredeck: room for one heavy thing.

var barge: CloudBarge
var cargo: Cargo


func _ready() -> void:
	add_to_group(&"usable")


func put(thing: Cargo) -> void:
	cargo = thing
	thing.settle_in(barge, position + Vector3.UP * 0.42)
	Effects.play(barge.get_parent(), global_position, Effects.bonk(), 0.7)


func offer(hands: Hands) -> String:
	if hands.cargo:
		return "" if cargo else "E: load it here"
	return "E: pick up the %s" % Cargo.NAMES[cargo.kind] if cargo else ""


func use(hands: Hands) -> void:
	if hands.cargo:
		put(hands.give())
	else:
		var thing := cargo
		cargo = null
		hands.pick_up(thing)


func spot() -> Vector3:
	return global_position + Vector3.UP * 0.6
