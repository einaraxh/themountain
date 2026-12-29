class_name WeightBasket
extends Node3D
## The counterweight of a drawbridge that hangs down. Every heavy thing put in it pulls
## the bridge a step up, and it needs a few of them to lie level.

@export var bridge: Drawbridge
@export_range(1, 6) var needed := 3
@export var high := 2.7
@export var low := 0.45

var load_carried: Array[Cargo] = []

var _speed := 0.0
var _basket := Node3D.new()
var _rope: MeshInstance3D
var _across: MeshInstance3D


func _ready() -> void:
	add_to_group(&"usable")
	var wood := FacetBuilder.new(6)
	wood.side_color = MineHall.WOOD
	wood.top_color = MineHall.WOOD_TOP
	# A crane beside the bridge, with its arm over the basket.
	wood.box(Transform3D(Basis.IDENTITY, Vector3(-1.5, 2.6, 0)), Vector3(0.36, 5.4, 0.36))
	wood.box(Transform3D(Basis.IDENTITY, Vector3(-0.7, 5.2, 0)), Vector3(2.4, 0.3, 0.3))
	var timber := Node3D.new()
	timber.name = "Timber"
	timber.add_to_group(&"no_climb")
	add_child(timber)
	wood.commit(timber, Cargo.SOLID)
	add_child(_basket)
	var slats := StandardMaterial3D.new()
	slats.albedo_color = Color(0.56, 0.40, 0.25)
	for part: Array in [[Vector3(0, 0.05, 0), Vector3(1.5, 0.1, 1.5)], [Vector3(0.72, 0.35, 0), Vector3(0.08, 0.6, 1.5)],
			[Vector3(-0.72, 0.35, 0), Vector3(0.08, 0.6, 1.5)], [Vector3(0, 0.35, 0.72), Vector3(1.5, 0.6, 0.08)],
			[Vector3(0, 0.35, -0.72), Vector3(1.5, 0.6, 0.08)], [Vector3(0, 1.5, 0), Vector3(1.5, 0.08, 0.08)],
			[Vector3(0.72, 1.05, 0), Vector3(0.05, 0.9, 0.05)], [Vector3(-0.72, 1.05, 0), Vector3(0.05, 0.9, 0.05)]]:
		var piece := MeshInstance3D.new()
		piece.mesh = BoxMesh.new()
		(piece.mesh as BoxMesh).size = part[1]
		piece.position = part[0]
		piece.material_override = slats
		_basket.add_child(piece)
	_rope = Drawbridge.link(self)
	_across = Drawbridge.link(self)
	_show()


func _show() -> void:
	_basket.position.y = lerpf(high, low, bridge.share)
	var arm := to_global(Vector3(0, 5.05, 0))
	Drawbridge.stretch(_rope, arm, _basket.to_global(Vector3(0, 1.5, 0)))
	Drawbridge.stretch(_across, arm, bridge.top(1.0 if bridge.to_local(global_position).x > 0.0 else -1.0))


## The bridge swings up or down to where the weight holds it, and rocks a little.
func _physics_process(delta: float) -> void:
	if bridge.posing:
		return
	var goal := float(load_carried.size()) / needed
	if absf(goal - bridge.share) < 0.001 and absf(_speed) < 0.01:
		return
	_speed += ((goal - bridge.share) * 9.0 - _speed * 2.6) * delta
	var next := bridge.share + _speed * delta
	if next >= 1.0 or next <= 0.0:
		if absf(_speed) > 0.12:
			Effects.play(get_parent(), bridge.global_position, Effects.boom(), 1.4, -5.0)
		_speed = 0.0
	bridge.set_share(next)
	_show()


func offer(hands: Hands) -> String:
	if hands.cargo:
		return "E: put it in the basket" if load_carried.size() < needed else ""
	return "E: take one out" if not load_carried.is_empty() else ""


func use(hands: Hands) -> void:
	if hands.cargo:
		var thing := hands.give()
		var slot := load_carried.size()
		load_carried.append(thing)
		thing.settle_in(_basket, Vector3(0.34 * (slot % 2 * 2 - 1), 0.45 + 0.28 * (slot / 2), 0.3 * (1 - slot % 3)))
		var missing := needed - load_carried.size()
		hands.player.notice.emit("The drawbridge is level" if missing == 0 else "%d more to lift it all the way" % missing)
	else:
		hands.pick_up(load_carried.pop_back())
	Effects.play(get_parent(), global_position, Effects.twang(), 0.8)


func spot() -> Vector3:
	return global_position + Vector3.UP * 0.6
