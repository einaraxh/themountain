class_name Winch
extends Node3D
## A drum with a crank that raises and lowers a drawbridge. The ratchet holds it
## wherever you stop.

@export var bridge: Drawbridge
@export var cart: Cart
## Seconds of cranking from up to down.
@export var turn_time := 5.0

var turned := 0.0
var stand := Marker3D.new()

var _drum := Node3D.new()
var _clicks := 0
var _chain: MeshInstance3D


func _ready() -> void:
	add_to_group(&"usable")
	stand.position = Vector3(0, 0, 1.0)
	add_child(stand)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = MineHall.WOOD
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Drawbridge.IRON
	for x: float in [-0.65, 0.65]:
		_box(self, Vector3(x, 0.5, 0), Vector3(0.2, 1.1, 0.5), wood)
	_drum.position.y = 0.85
	add_child(_drum)
	_box(_drum, Vector3.ZERO, Vector3(1.1, 0.36, 0.36), wood)
	_box(_drum, Vector3.ZERO, Vector3(1.8, 0.1, 0.1), iron)
	for x: float in [-0.9, 0.9]:
		_box(_drum, Vector3(x, 0.2 * signf(x), 0), Vector3(0.09, 0.5, 0.09), iron)
		_box(_drum, Vector3(x * 1.12, 0.42 * signf(x), 0), Vector3(0.32, 0.1, 0.1), wood)
	var body := StaticBody3D.new()
	body.collision_layer = Cargo.SOLID
	body.add_to_group(&"no_climb")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1.6, 1.8, 0.6)
	shape.position.y = 0.6
	body.add_child(shape)
	add_child(body)
	_chain = Drawbridge.link(self)
	var near := 1.0 if bridge.to_local(global_position).x > 0.0 else -1.0
	Drawbridge.stretch(_chain, global_position + Vector3.UP * 0.9, bridge.top(near))


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var part := MeshInstance3D.new()
	part.mesh = box
	part.position = at
	part.material_override = material
	parent.add_child(part)


## 1 lowers and -1 raises. True once it can go no further.
func turn(way: float, delta: float) -> bool:
	if cart.is_on(bridge):
		return false
	var before := bridge.share
	bridge.set_share(before + way * delta / turn_time)
	if bridge.share == before:
		return true
	turned += delta * 5.0
	_drum.rotation.x = -way * turned
	if int(turned / 0.8) != _clicks:
		_clicks = int(turned / 0.8)
		Effects.play(get_parent(), global_position, Effects.click(), 0.6, 2.0)
	if bridge.share == 1.0:
		Effects.play(get_parent(), bridge.tip_when_level(), Effects.boom(), 1.3, -4.0)
	return bridge.share == 0.0 or bridge.share == 1.0


func offer(hands: Hands) -> String:
	if hands.cargo:
		return ""
	return "The cart is on the drawbridge" if cart.is_on(bridge) else "E: turn the winch"


func use(hands: Hands) -> void:
	if not cart.is_on(bridge):
		hands.take_crank(self)


func spot() -> Vector3:
	return global_position + global_basis.z * 0.7 + Vector3.UP * 0.6
