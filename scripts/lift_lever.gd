class_name LiftLever
extends Node3D
## Sends the CargoLift across, or calls it back. One stands at each dock and one aboard.

const HOME := 0
const FAR := 1
const ABOARD := 2

@export var lift: CargoLift
@export_enum("Home", "Far side", "Aboard") var side := HOME

var _handle := Node3D.new()


func _ready() -> void:
	add_to_group(&"usable")
	var wood := CargoLift._plain(MineHall.WOOD)
	var iron := CargoLift._plain(Drawbridge.IRON)
	CargoLift._part(self, Vector3(0, 0.3, 0), Vector3(0.2, 0.6, 0.3), wood)
	CargoLift._part(self, Vector3(0, 0.6, 0), Vector3(0.26, 0.1, 0.36), iron)
	_handle.position.y = 0.6
	add_child(_handle)
	CargoLift._part(_handle, Vector3(0, 0.32, 0), Vector3(0.07, 0.64, 0.07), iron)
	CargoLift._part(_handle, Vector3(0, 0.66, 0), Vector3(0.16, 0.16, 0.16), CargoLift._plain(Color(0.78, 0.22, 0.14)))
	# Aboard he can walk right through it, so that it is never in the way with a load.
	if side != ABOARD:
		var body := StaticBody3D.new()
		body.collision_layer = Cargo.SOLID
		body.add_to_group(&"no_climb")
		add_child(body)
		CargoLift._solid(body, Vector3(0, 0.6, 0), Vector3(0.25, 1.2, 0.35))


## The handle points the way the lift was sent.
func _process(delta: float) -> void:
	_handle.rotation.x = lerp_angle(_handle.rotation.x, 0.5 if lift.goal == HOME else -0.5, 1.0 - exp(-14.0 * delta))


func offer(hands: Hands) -> String:
	if hands.cargo:
		return ""
	if lift.moving:
		return "E: turn back" if side == ABOARD else "The lift is on its way" if lift.goal == side else "E: call it back"
	return "E: set off" if side == ABOARD else "E: send the lift across" if lift.goal == side else "E: call the lift"


func use(_hands: Hands) -> void:
	if lift.moving and side != ABOARD and lift.goal == side:
		return
	lift.send(1 - lift.goal)
	Effects.play(get_parent(), global_position, Effects.clang(), 0.9, -6.0)


func spot() -> Vector3:
	return global_position + Vector3.UP * 0.6
