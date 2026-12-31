@tool
extends Node3D
## A fire with a spit over it. E hangs up boar meat, and E takes it down when it is brown. It
## never burns.

const Food := preload("res://scripts/food.gd")
const Lumps := preload("res://scripts/lump_mesh.gd")
const Shape := preload("res://scripts/torch_shape.gd")

const ROOM := 3
const WOOD := Color(0.38, 0.26, 0.17)

## Seconds until a piece is done.
@export var cook_time := 8.0

## The pieces on the spit: how long each has hung there, and its two models.
var _pieces: Array[Dictionary] = []


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		set_process(false)
		return
	add_to_group(&"usable")
	var body := StaticBody3D.new()
	body.add_to_group(&"no_climb")
	var shape := CollisionShape3D.new()
	var pole := CylinderShape3D.new()
	pole.radius = 0.55
	pole.height = 0.9
	shape.shape = pole
	shape.position.y = 0.45
	body.add_child(shape)
	add_child(body)


func _build() -> void:
	var made := Lumps.new(12)
	for i in 9:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9.0)
		made.lump(Transform3D(Basis(Vector3.UP, i), out * 0.62 + Vector3.UP * 0.06), Vector3(0.17, 0.14, 0.14), Color(0.50, 0.49, 0.48).darkened(0.04 * (i % 3)), 0.12, 6, 4)
	for i in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0 + 0.3)
		made.bar(out * 0.42 + Vector3.UP * 0.06, -out * 0.1 + Vector3.UP * 0.3, 0.07, 0.06, WOOD.darkened(0.25), 6)
	for side: float in [-1.0, 1.0]:
		made.bar(Vector3(side * 0.95, -0.1, 0), Vector3(side * 0.95, 1.15, 0), 0.045, 0.035, WOOD, 5)
		made.bar(Vector3(side * 0.95, 1.02, 0), Vector3(side * 0.95, 1.22, 0.12), 0.03, 0.02, WOOD, 5)
	made.bar(Vector3(-1.12, 1.16, 0.03), Vector3(1.12, 1.16, 0.03), 0.026, 0.026, WOOD.lightened(0.1), 5)
	made.add_to(self)
	var flames := Node3D.new()
	flames.scale = Vector3(2.6, 1.7, 2.6)
	flames.position.y = 0.12 - (Shape.LENGTH + 0.02) * 1.7
	Shape.fire(flames)
	add_child(flames)


func _process(delta: float) -> void:
	for piece in _pieces:
		var before: float = piece.time
		piece.time += delta
		piece.node.rotation.x += delta * 0.9
		if before < cook_time and piece.time >= cook_time:
			piece.raw.hide()
			piece.done.show()
			Effects.play(self, global_position, Effects.clang(), 2.1, -14.0)
			Effects.burst(get_parent() as Node3D, piece.node.global_position, Vector3.UP, 8, 1.2, 0.04, Color(0.9, 0.9, 0.9), 0.7)


func spot() -> Vector3:
	return global_position + Vector3.UP * Player.HALF_HEIGHT


func _ready_one() -> int:
	return _pieces.find_custom(func(piece: Dictionary) -> bool: return piece.time >= cook_time)


func offer(hands: Hands) -> String:
	if hands.are_full():
		return ""
	if _ready_one() >= 0:
		return "E: take the roast boar"
	var raw := hands.player.pack.count(Food.MEAT)
	if raw > 0 and _pieces.size() < ROOM:
		return "E: roast boar meat (%d)" % raw
	if _pieces:
		return "Roasting, %d s" % ceili(cook_time - _pieces[0].time)
	return "Hang boar meat over the fire to roast it"


func use(hands: Hands) -> void:
	var player := hands.player
	var ready_one := _ready_one()
	if ready_one >= 0:
		if Food.give(player, Food.ROAST, 1) == 0:
			player.notice.emit("No room for more %s" % Food.ROAST)
			return
		_pieces[ready_one].node.queue_free()
		_pieces.remove_at(ready_one)
		player.notice.emit("+1 %s" % Food.ROAST)
		Effects.play(self, global_position, Effects.click(), 0.8, 2.0)
	elif player.pack.count(Food.MEAT) > 0 and _pieces.size() < ROOM:
		player.pack.take(Food.MEAT, 1)
		_hang()


func _hang() -> void:
	var taken := _pieces.map(func(piece: Dictionary) -> int: return piece.place)
	var place := 0
	while place in taken:
		place += 1
	var node := Node3D.new()
	node.position = Vector3((place - 1) * 0.42, 1.14, 0.03)
	add_child(node)
	var raw := Food.model(Food.MEAT)
	var done := Food.model(Food.ROAST)
	done.hide()
	for one: Node3D in [raw, done]:
		one.scale = Vector3.ONE * 1.15
		node.add_child(one)
	_pieces.append({"time": 0.0, "place": place, "node": node, "raw": raw, "done": done})
	Effects.play(self, global_position, Effects.swish(), 0.4, 2.0)
