class_name BasketBridge
extends Node3D
## A drawbridge that lies level only while something heavy hangs in one of its baskets, or
## once its chain has been hooked on. It has a basket on this side, and maybe one beyond.

signal levelled

const HIGH := 1.9
const LOW := 0.25

var bridge := Drawbridge.new()
var seats: Array[LoadSeat] = []
var chained := false

var _speed := 0.0
var _ropes: Array[MeshInstance3D] = []
var _was_level := false


## `spots` are the feet of the cranes, as seen from the hinge: X to the side and -Z across.
func build(long: float, open_angle: float, spots: Array[Vector3]) -> void:
	bridge.length = long
	bridge.width = 3.4
	bridge.open_angle = open_angle
	bridge.rails = false
	add_child(bridge)
	for spot in spots:
		_add_basket(spot)
	_show()


func _add_basket(spot: Vector3) -> void:
	var side := signf(spot.x)
	var wood := BasinBuilder.new(6).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	wood.beam(spot + Vector3(side * 1.5, -1.0, 0), spot + Vector3(side * 1.5, 5.6, 0), 0.42)
	wood.beam(spot + Vector3(side * 1.9, 5.3, 0), spot + Vector3(-side * 0.5, 5.3, 0), 0.34)
	wood.beam(spot + Vector3(side * 1.5, 3.6, 0), spot + Vector3(side * 0.3, 5.2, 0), 0.24)
	wood.use(BasinPaint.PALE, BasinBuildings.IRON)
	wood.block(spot + Vector3(0, 5.1, 0), Vector3(0.34, 0.5, 0.2))
	wood.finish(self, "Crane", 4)
	var seat := LoadSeat.new()
	seat.position = spot
	add_child(seat)
	var basket := Node3D.new()
	seat.add_child(basket)
	seat.holder = basket
	var weave := BasinBuilder.new(7).use(BasinPaint.WOOD, Color(0.72, 0.50, 0.28))
	weave.block(Vector3(0, 0.06, 0), Vector3(1.5, 0.12, 1.5))
	for s: float in [-1.0, 1.0]:
		weave.block(Vector3(s * 0.74, 0.32, 0), Vector3(0.1, 0.5, 1.5))
		weave.block(Vector3(0, 0.32, s * 0.74), Vector3(1.5, 0.5, 0.1))
		weave.use(BasinPaint.WOOD, BasinBuildings.TIMBER)
		weave.beam(Vector3(s * 0.72, 0.5, -0.72), Vector3(0, 2.2, 0), 0.05)
		weave.beam(Vector3(s * 0.72, 0.5, 0.72), Vector3(0, 2.2, 0), 0.05)
		weave.use(BasinPaint.WOOD, Color(0.72, 0.50, 0.28))
	# A red rag, so that it is seen from across the gorge.
	weave.use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	weave.block(Vector3(0.0, 0.32, 0.81), Vector3(0.5, 0.42, 0.04))
	weave.block(Vector3(0.0, 0.32, -0.81), Vector3(0.5, 0.42, 0.04))
	weave.part(basket)
	basket.position.y = HIGH
	seats.append(seat)
	_ropes.append(Drawbridge.link(self))
	_ropes.append(Drawbridge.link(self))


func is_held() -> bool:
	return chained or seats.any(func(seat: LoadSeat) -> bool: return seat.is_taken())


func _physics_process(delta: float) -> void:
	for seat in seats:
		var goal := LOW if seat.is_taken() else HIGH
		seat.holder.position.y = lerpf(seat.holder.position.y, goal, 1.0 - exp(-3.0 * delta))
	if not bridge.posing:
		_swing((1.0 if is_held() else 0.0), delta)
	_show()


## Swings to where the weight holds it, and rocks a little.
func _swing(goal: float, delta: float) -> void:
	if absf(goal - bridge.share) < 0.001 and absf(_speed) < 0.01:
		return
	_speed += ((goal - bridge.share) * 9.0 - _speed * 3.4) * delta
	var next := bridge.share + _speed * delta
	if next >= 1.0 or next <= 0.0:
		if absf(_speed) > 0.12:
			Effects.play(get_parent(), bridge.global_position, Effects.boom(), 1.4, -5.0)
		_speed = 0.0
	bridge.set_share(next)
	if bridge.is_level() != _was_level:
		_was_level = bridge.is_level()
		if _was_level:
			levelled.emit()


func _show() -> void:
	for i in seats.size():
		var arm := seats[i].to_global(Vector3(0, 4.9, 0))
		Drawbridge.stretch(_ropes[i * 2], arm, seats[i].holder.to_global(Vector3(0, 2.2, 0)))
		var side := signf(seats[i].position.x)
		var end := bridge.top(side)
		if absf(seats[i].position.z) > bridge.length * 0.7: # On the far side it pulls at the tip.
			end = bridge.leaf_point(side)
		Drawbridge.stretch(_ropes[i * 2 + 1], arm, end)
