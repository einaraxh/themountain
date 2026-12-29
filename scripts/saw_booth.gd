@tool
class_name SawBooth
extends Node3D
## Gnorp's booth above the saw machine: a tight box with two sticks on each side. His hands
## are always on two of them. How much he works them shows how the machine feels, so there is
## no other gauge. He looks along -Z.

const S := preload("res://scripts/saw_shapes.gd")
const FLOOR := 0.68
const STICK := 0.44
## His seat is made for sitting on. Here he stands on it.
const STANDS := 0.16
## How far his arms can stretch. They are too short to get all the way, and that is fine.
const STRETCH := 1.5

## 0 is calm, 1 is about to go wrong.
var worry := 0.0
var stuck := false
## Nothing to do: the sticks stand still.
var working := false
## What he keeps his eyes on, in the world.
var watched := Vector3.ZERO

var seat := Node3D.new()

## Left front, left back, right front, right back.
var _sticks: Array[Node3D] = []
var _held: Array[int] = [0, 2]
## Where his hands are, in the space of the booth.
var _hands: Array[Vector3] = [Vector3(-0.3, 0.9, -0.2), Vector3(0.3, 0.9, -0.2)]
var _until_swap: Array[float] = [1.0, 1.6]
var _clock := 0.0
var _hurry := 0.0
var _holding: SonFigure


func _ready() -> void:
	S.box(self, Vector3(0, FLOOR / 2.0, 0), Vector3(0.62, FLOOR, 0.6), S.TIMBER)
	S.box(self, Vector3(0, 0.06, 0), Vector3(1.24, 0.12, 1.1), S.TIMBER.darkened(0.15))
	S.box(self, Vector3(0, 0.42, -0.5), Vector3(1.24, 0.72, 0.1), S.PLANK)
	S.box(self, Vector3(0, 0.82, -0.52), Vector3(1.34, 0.08, 0.2), S.BRASS)
	for side: float in [-1.0, 1.0]:
		S.box(self, Vector3(side * 0.58, 0.36, 0), Vector3(0.1, 0.6, 1.0), S.PLANK)
		S.box(self, Vector3(side * 0.58, 0.7, 0), Vector3(0.16, 0.08, 1.0), S.BRASS)
		for z: float in [-0.24, 0.08]:
			var stick := Node3D.new()
			stick.position = Vector3(side * 0.42, 0.7, z)
			add_child(stick)
			S.round_bar(stick, Vector3.UP * STICK * 0.5, 0.022, STICK, S.STEEL)
			S.round_bar(stick, Vector3.UP * STICK, 0.055, 0.1, S.RED)
			_sticks.append(stick)
	seat.position.y = FLOOR + STANDS
	add_child(seat)


func boy() -> Son:
	return seat.get_child(0) as Son if seat.get_child_count() else null


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_hurry = lerpf(_hurry, 1.0 if stuck else worry, 1.0 - exp(-9.0 * delta))
	var busy := 1.0 if working else 0.0
	_clock += delta * busy * lerpf(1.5, 15.0, _hurry * _hurry)
	for i in _sticks.size():
		var swing := busy * lerpf(0.13, 0.5, _hurry) * (1.0 if i in _held else 0.35)
		var goal := Vector3(sin(_clock + i * 2.1) * swing - 0.1, 0, sin(_clock * 0.63 + i * 1.3) * swing * 0.35)
		_sticks[i].rotation = _sticks[i].rotation.lerp(goal, 1.0 - exp(-16.0 * delta))
	var son := boy()
	var figure := son.get_node(^"Figure") as SonFigure if son else null
	if _holding and figure != _holding:
		# He is let go of as he was made.
		for arm: NodePath in [^"ArmLeft", ^"ArmRight"]:
			(_holding.get_node(arm) as Node3D).basis = Basis.IDENTITY
	_holding = figure
	# He shifts from foot to foot, and hops when it is stuck.
	var fuss := _hurry * busy
	seat.position = Vector3(sin(_clock * 0.5) * 0.07 * fuss, FLOOR + STANDS + absf(sin(_clock * 0.8)) * 0.07 * fuss * fuss, -0.04 * fuss)
	seat.rotation.z = -sin(_clock * 0.5) * 0.2 * fuss
	if figure:
		_move_him(figure, delta, busy)


func _move_him(figure: SonFigure, delta: float, busy: float) -> void:
	for side in 2:
		_until_swap[side] -= delta * busy * lerpf(0.45, 7.0, _hurry)
		if _until_swap[side] <= 0.0:
			_until_swap[side] = randf_range(0.8, 1.6)
			_held[side] = side * 2 + (1 - _held[side] % 2)
			if _hurry > 0.3:
				Effects.play(self, global_position, Effects.clack(), randf_range(0.8, 1.3), lerpf(-14.0, -4.0, _hurry))
		var stick := _sticks[_held[side]]
		_hands[side] = _hands[side].lerp(stick.transform * (Vector3.UP * STICK), 1.0 - exp(-14.0 * delta))
		var arm := figure.get_node(^"ArmLeft" if side == 0 else ^"ArmRight") as Node3D
		var way := figure.global_transform.affine_inverse() * (global_transform * _hands[side]) - arm.position
		var rest := Vector3(-0.07 if side == 0 else 0.07, -0.14, 0.0)
		arm.basis = Basis(Quaternion(rest.normalized(), way.normalized())) \
				* Basis.from_scale(Vector3.ONE * clampf(way.length() / rest.length(), 1.0, STRETCH))
	if busy:
		var head := figure.get_node(^"Head") as Node3D
		var to := figure.global_transform.affine_inverse() * watched - head.position
		var nod := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.55, 0.45) + sin(_clock * 0.7) * 0.12 * _hurry
		head.basis = Basis(Vector3.UP, clampf(atan2(-to.x, -to.z), -1.2, 1.2)) * Basis(Vector3.RIGHT, nod)
