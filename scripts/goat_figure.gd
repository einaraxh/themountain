@tool
class_name GoatFigure
extends FacetFigure
## A mountain goat, built from simple faceted shapes. The nodes in goat.tscn are the
## joints: every limb turns around its own node, so it can be animated later. All measures
## are in metres from the ground between the hooves, facing -Z.

@export_group("Colours")
@export var wool := Color(0.89, 0.85, 0.76):
	set(value): wool = value; _rebuild()
@export var face := Color(0.8, 0.74, 0.64):
	set(value): face = value; _rebuild()
@export var horn := Color(0.27, 0.23, 0.22):
	set(value): horn = value; _rebuild()
@export var hoof := Color(0.2, 0.18, 0.19):
	set(value): hoof = value; _rebuild()
@export var eye := Color(0.05, 0.05, 0.06):
	set(value): eye = value; _rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	_clear()
	_build_body()
	_build_neck()
	_build_head()
	for x: float in [-1.0, 1.0]:
		var side := "Left" if x < 0.0 else "Right"
		_build_front_leg(get_node("Front" + side), x)
		_build_back_leg(get_node("Back" + side), x)


## Upright rings behind each other, from the back forwards: [middle, half width, half height].
func _barrel(color: Color, sides: int, rings: Array) -> void:
	var loops: Array[PackedVector3Array] = []
	for ring: Array in rings:
		loops.append(_loop(ring[0], Vector3.RIGHT * ring[1], Vector3.UP * ring[2], sides))
	_skin_over(color, loops)


func _build_body() -> void:
	_joint = $Body
	# A round barrel, a little higher at the shoulders.
	_barrel(wool, 10, [
		[Vector3(0, 0.58, 0.48), 0.12, 0.12], [Vector3(0, 0.57, 0.4), 0.24, 0.22],
		[Vector3(0, 0.56, 0.22), 0.32, 0.29], [Vector3(0, 0.56, 0.0), 0.35, 0.32],
		[Vector3(0, 0.59, -0.2), 0.33, 0.32], [Vector3(0, 0.62, -0.35), 0.24, 0.25], [Vector3(0, 0.63, -0.43), 0.13, 0.14]])
	# Long wool hanging down along the belly, in uneven tufts.
	for x: float in [-1.0, 1.0]:
		for k in 6:
			var z := -0.28 + 0.11 * k
			var low := 0.21 + 0.025 * (k % 2)
			_tube(wool.darkened(0.05 + 0.04 * (k % 2)), 5, [
				[Vector3(x * 0.25, 0.5, z), 0.08], [Vector3(x * 0.25, 0.35, z + 0.01), 0.08], [Vector3(x * 0.21, low, z + 0.04), 0.015]])
	_tube(wool.darkened(0.06), 6, [
		[Vector3(0, 0.67, 0.42), 0.06], [Vector3(0, 0.73, 0.5), 0.065], [Vector3(0, 0.7, 0.58), 0.012]])


func _build_neck() -> void:
	_joint = $Neck
	_tube(wool, 9, [
		[Vector3(0, 0.6, -0.24), 0.25], [Vector3(0, 0.75, -0.36), 0.225],
		[Vector3(0, 0.88, -0.44), 0.175], [Vector3(0, 0.96, -0.47), 0.11]])
	# The ruff under the throat.
	_tube(wool.darkened(0.08), 6, [
		[Vector3(0, 0.76, -0.48), 0.11], [Vector3(0, 0.62, -0.49), 0.13], [Vector3(0, 0.4, -0.42), 0.02]])


func _build_head() -> void:
	_joint = $Neck/Head
	# Short and blunt.
	_barrel(face, 9, [
		[Vector3(0, 0.95, -0.36), 0.08, 0.08], [Vector3(0, 0.96, -0.44), 0.135, 0.13],
		[Vector3(0, 0.945, -0.56), 0.135, 0.13], [Vector3(0, 0.905, -0.67), 0.1, 0.1],
		[Vector3(0, 0.885, -0.75), 0.09, 0.08], [Vector3(0, 0.885, -0.78), 0.055, 0.05]])
	_box(hoof, Vector3(0, 0.92, -0.772), Vector3(0.08, 0.04, 0.03))
	# A tuft between the horns, and the beard.
	_tube(wool, 6, [[Vector3(0, 1.05, -0.4), 0.06], [Vector3(0, 1.09, -0.47), 0.07], [Vector3(0, 1.04, -0.58), 0.012]])
	_tube(wool.darkened(0.08), 5, [
		[Vector3(0, 0.85, -0.66), 0.055], [Vector3(0, 0.76, -0.67), 0.06], [Vector3(0, 0.62, -0.63), 0.008]])
	for x: float in [-1.0, 1.0]:
		_dot(eye, Vector3(x * 0.128, 0.985, -0.6), Vector3(x * 0.85, 0.15, -0.55), 0.021)
		_tube(face.darkened(0.12), 4, [
			[Vector3(x * 0.11, 1.01, -0.44), 0.022], [Vector3(x * 0.19, 1.01, -0.43), 0.045], [Vector3(x * 0.28, 0.97, -0.41), 0.006]])
		# Up, and back over the neck in an arc.
		_arc(horn, 7, [
			[Vector3(x * 0.065, 1.03, -0.5), 0.055], [Vector3(x * 0.08, 1.15, -0.49), 0.05], [Vector3(x * 0.1, 1.24, -0.42), 0.042],
			[Vector3(x * 0.125, 1.28, -0.32), 0.033], [Vector3(x * 0.15, 1.26, -0.22), 0.022], [Vector3(x * 0.17, 1.2, -0.15), 0.004]])


## Like a tube, for one that bends up and backwards: it never twists on its way.
func _arc(color: Color, sides: int, rings: Array) -> void:
	var loops: Array[PackedVector3Array] = []
	for i in rings.size():
		var way: Vector3 = rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]
		var over := way.cross(Vector3.RIGHT).normalized()
		loops.append(_loop(rings[i][0], over.cross(way).normalized() * rings[i][1], over * rings[i][1], sides))
	_skin_over(color, loops)


## A small round dot on the skin, looking `out`.
func _dot(color: Color, middle: Vector3, out: Vector3, radius: float) -> void:
	out = out.normalized() * radius * 0.6
	_tube(color, 8, [[middle - out, radius], [middle + out * 0.4, radius], [middle + out, radius * 0.55]])


func _build_front_leg(joint: Node3D, side: float) -> void:
	var x := joint.position.x
	_joint = joint
	# Woolly breeches down to the knee.
	_tube(wool, 7, [
		[Vector3(x, 0.55, -0.23), 0.12], [Vector3(x + side * 0.01, 0.42, -0.24), 0.125],
		[Vector3(x, 0.29, -0.23), 0.1], [Vector3(x, 0.21, -0.23), 0.06]])
	_joint = joint.get_node(^"Shin")
	_shin(x, [[Vector3(x, 0.26, -0.23), 0.052], [Vector3(x, 0.2, -0.235), 0.054], [Vector3(x, 0.06, -0.23), 0.042]], -0.24)


func _build_back_leg(joint: Node3D, side: float) -> void:
	var x := joint.position.x
	_joint = joint
	_tube(wool, 7, [
		[Vector3(x, 0.62, 0.25), 0.12], [Vector3(x + side * 0.015, 0.48, 0.24), 0.165],
		[Vector3(x, 0.34, 0.25), 0.125], [Vector3(x, 0.23, 0.3), 0.065]])
	_joint = joint.get_node(^"Shin")
	_shin(x, [[Vector3(x, 0.26, 0.3), 0.052], [Vector3(x, 0.21, 0.315), 0.054], [Vector3(x, 0.06, 0.28), 0.042]], 0.27)


## The bare lower leg, and a hoof in two halves.
func _shin(x: float, rings: Array, hoof_z: float) -> void:
	_tube(face, 7, rings)
	for half: float in [-1.0, 1.0]:
		_stack(hoof, 5, [
			[Vector3(x + half * 0.032, 0.0, hoof_z - 0.015), 0.035, 0.068], [Vector3(x + half * 0.026, 0.085, hoof_z), 0.029, 0.05]])
