class_name LiftSlot
extends Node3D
## Room for one barrel on the CargoLift.

var lift: CargoLift
var cargo: Cargo

var _solid := CollisionShape3D.new()


func _ready() -> void:
	add_to_group(&"usable")
	# Part of the platform itself, so that a loaded barrel is as solid as the deck.
	_solid.shape = CylinderShape3D.new()
	(_solid.shape as CylinderShape3D).radius = Cargo.BARREL.x
	(_solid.shape as CylinderShape3D).height = Cargo.BARREL.y
	_solid.position = position + Vector3.UP * Cargo.BARREL.y / 2.0
	_solid.disabled = true
	lift.add_child.call_deferred(_solid)


## Free, and nobody is standing in it.
func has_room() -> bool:
	if cargo:
		return false
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		var to := player.global_position - global_position
		if Vector2(to.x, to.z).length() < Cargo.BARREL.x + 0.4 and absf(to.y) < 2.0:
			return false
	return true


func put(thing: Cargo) -> void:
	cargo = thing
	thing.settle_in(lift, position + Vector3.UP * Cargo.BARREL.y / 2.0)
	_solid.set_deferred(&"disabled", false)
	Effects.play(lift.get_parent(), global_position, Effects.bonk(), 0.7)


func take() -> Cargo:
	var thing := cargo
	cargo = null
	_solid.set_deferred(&"disabled", true)
	return thing


# --- For Hands --------------------------------------------------------------------

func offer(hands: Hands) -> String:
	if hands.cargo:
		return "E: load it here" if has_room() else ""
	return "E: pick up the %s" % Cargo.NAMES[cargo.kind] if cargo else ""


func use(hands: Hands) -> void:
	if hands.cargo:
		put(hands.give())
	else:
		hands.pick_up(take())


func spot() -> Vector3:
	return global_position + Vector3.UP * 0.6
