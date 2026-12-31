@tool
extends FacetFigure
## Waist-high shell, with four swept pairs of legs. Built and lit like the dwarf.

const SLATE := Color("#494951")
const SHELL := Color("#55515a")
const JOINT := Color("#302b31")
const RUST := Color("#976044")
const AMBER := Color("#d9a362")
const FANG := Color("#c4ad91")

const HIP_Z: Array[float] = [-0.29, -0.16, -0.02, 0.11]
const KNEES: Array[Vector3] = [Vector3(0.59, 0.45, -0.61), Vector3(0.75, 0.50, -0.32),
	Vector3(0.78, 0.46, 0.16), Vector3(0.62, 0.39, 0.52)]
const FEET: Array[Vector3] = [Vector3(0.77, 0.01, -0.88), Vector3(1.02, 0.01, -0.45),
	Vector3(1.06, 0.01, 0.26), Vector3(0.85, 0.01, 0.79)]

var _shell := Node3D.new()
var _head := Node3D.new()
var _femurs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _jaws: Array[Node3D] = []
var _stride := 0.0


func _ready() -> void:
	add_child(_shell)
	_shell.add_child(_head)
	_joint = _shell
	_stack(SHELL, 8, [
		[Vector3(0, 0.22, 0.37), 0.20, 0.29],
		[Vector3(0, 0.37, 0.40), 0.34, 0.47],
		[Vector3(0, 0.52, 0.37), 0.29, 0.39],
		[Vector3(0, 0.60, 0.31), 0.16, 0.24]])
	# Two coppery slashes on the flat crown of the carapace.
	for side: float in [-1.0, 1.0]:
		var builder := FacetBuilder.new(1)
		builder.quad(Vector3(side * 0.025, 0.602, 0.15), Vector3(side * 0.065, 0.602, 0.17),
				Vector3(side * 0.124, 0.602, 0.43), Vector3(side * 0.079, 0.602, 0.39), Vector3.UP)
		_add(RUST, builder)
	_joint = _head
	_stack(SLATE, 8, [
		[Vector3(0, 0.24, -0.22), 0.16, 0.18],
		[Vector3(0, 0.37, -0.23), 0.29, 0.29],
		[Vector3(0, 0.48, -0.20), 0.22, 0.21],
		[Vector3(0, 0.51, -0.20), 0.13, 0.14]])
	for side: float in [-1.0, 1.0]:
		_box(JOINT, Vector3(side * 0.11, 0.396, -0.487), Vector3(0.113, 0.072, 0.055))
		_box(AMBER, Vector3(side * 0.10, 0.403, -0.519), Vector3(0.048, 0.037, 0.019))
		_box(RUST, Vector3(side * 0.196, 0.405, -0.442), Vector3(0.034, 0.031, 0.03))
		var jaw := Node3D.new()
		jaw.position = Vector3(side * 0.11, 0.30, -0.46)
		_head.add_child(jaw)
		_jaws.append(jaw)
		_joint = jaw
		_tube(JOINT, 5, [[jaw.position, 0.073], [jaw.position + Vector3(side * 0.015, -0.04, -0.105), 0.046]])
		_tube(FANG, 5, [[jaw.position + Vector3(side * 0.015, -0.03, -0.095), 0.037],
			[jaw.position + Vector3(0, -0.10, -0.172), 0.022],
			[jaw.position + Vector3(-side * 0.037, -0.136, -0.16), 0.003]])
	for i in 8:
		_femurs.append(_limb(SLATE, 0.076, 0.051))
		_shins.append(_limb(JOINT, 0.053, 0.017))
	pose(0.0, 0.0, 0.0, 0.0, 0.0)


func _limb(color: Color, root_radius: float, tip_radius: float) -> Node3D:
	var joint := Node3D.new()
	add_child(joint)
	_joint = joint
	_tube(color, 5, [[Vector3.ZERO, root_radius], [Vector3.UP * 0.08, root_radius * 1.10],
		[Vector3.UP * 0.52, tip_radius]])
	return joint


func pose(delta: float, speed: float, coil: float, bite: float, airborne: float) -> void:
	_stride += speed * delta * 11.0
	var gait := clampf(speed, 0.0, 1.0)
	var bob := sin(_stride * 2.0) * gait * 0.017
	_shell.position = Vector3(0, bob - coil * 0.15, coil * 0.13)
	_shell.rotation.x = coil * 0.22 - airborne * 0.14
	_head.position = Vector3(0, bite * 0.03, -bite * 0.15)
	_head.rotation.x = -bite * 0.25
	for i in _jaws.size():
		_jaws[i].rotation.y = (1.0 if i == 0 else -1.0) * (coil * 0.38 + bite * 0.25)
	for i in 8:
		var pair := i % 4
		var side := -1.0 if i < 4 else 1.0
		var step := _stride + (pair % 2 + (0 if i < 4 else 1)) * PI
		var hip := _shell.transform * Vector3(side * 0.21, 0.34, HIP_Z[pair])
		var knee := KNEES[pair] * Vector3(side, 1, 1)
		var foot := FEET[pair] * Vector3(side, 1, 1)
		foot.z += cos(step) * gait * 0.19
		foot.y += maxf(sin(step), 0.0) * gait * 0.14
		knee.z += cos(step) * gait * 0.085
		knee.y -= coil * 0.09
		knee.x *= 1.0 + 0.12 * coil
		foot.x *= 1.0 - airborne * 0.23
		foot.y += airborne * 0.18
		foot.z -= (airborne * 0.20 + bite * 0.06) if pair == 0 else 0.0
		_place_limb(_femurs[i], hip, knee)
		_place_limb(_shins[i], knee, foot)


func _place_limb(joint: Node3D, from: Vector3, to: Vector3) -> void:
	var along := (to - from).normalized()
	var across := along.cross(Vector3.BACK).normalized()
	joint.transform = Transform3D(Basis(across, along * (from.distance_to(to) / 0.52), across.cross(along)), from)
