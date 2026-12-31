class_name BroodBody
extends RefCounted
## What the four spiders look like. Three are tarantulas, matte black and dark gray, with
## thick legs in three joints: the hatchling is little and round, the medium one low with a
## heavy rear, and the soldier wide with a shield and tusks. The silk spider is a little gray
## body on stilts.
##
## A leg is a hip with its joints as children. bend() lays them at other angles than usual.

enum Kind { SMALL, MEDIUM, SOLDIER, SILK }

const BLACK := Color(0.085, 0.083, 0.088)
const DARK := Color(0.135, 0.132, 0.138)
const ASH := Color(0.215, 0.21, 0.215)
const PLATE := Color(0.30, 0.295, 0.29)
const HORN := Color(0.46, 0.44, 0.41)
const GRAY := Color(0.52, 0.55, 0.60)
const EYES := Color(1.0, 0.25, 0.1)

## How far each leg points forwards from straight out to the side, front to back, in degrees.
const FAN: Array[float] = [50.0, 16.0, -18.0, -52.0]
const MEDIUM_WIDE_FAN: Array[float] = [55.0, 18.0, -20.0, -57.0]
## The same when it is nailed flat to something.
const WIDE_FAN: Array[float] = [66.0, 22.0, -22.0, -66.0]
## Joints, as angles up from level: flat out, given way, curled up in death, and up round a
## bolt.
const FLAT: Array[float] = [-0.12, -0.10, -0.06]
const LIMP: Array[float] = [0.55, -0.3, -0.75]
const CURLED: Array[float] = [0.75, -1.25, -2.5]
const RAISED: Array[float] = [0.45, 1.15, 1.7]
const REACHING: Array[float] = [0.25, 0.0, -0.35]

## The parts the spider has to know about. The eyes are the children of the head with a
## mark on them.
var body: Node3D
var head: Node3D
var legs: Array[Node3D] = []

var _on: Node3D


## Facing -Z, feet at 0, in the size of an ordinary spider.
func _init(kind: Kind, visual: Node3D, round_medium := false) -> void:
	_on = visual
	match kind:
		Kind.SMALL:
			_trunk(Vector3(0, 0.34, 0.30), Vector3(0, 0.29, -0.17))
			_ball(body, Vector3.ZERO, Vector3(0.25, 0.23, 0.29), ASH)
			_ball(visual, Vector3(0, 0.29, 0.0), Vector3(0.16, 0.13, 0.18), DARK)
			_ball(head, Vector3.ZERO, Vector3(0.15, 0.13, 0.13), DARK)
			_fangs(0.055, 0.13, 0.04)
			_eyes(0.05, Vector3(0.07, 0.06, -0.09))
			_legs(0.10, 0.29, -0.12, [0.85, -0.5, -1.25], [0.21, 0.24, 0.348], 0.055, 0.022, DARK, ASH)
		Kind.MEDIUM:
			_trunk(Vector3(0, 0.47, 0.60), Vector3(0, 0.40, -0.32))
			body.rotation.x = 0.12
			var abdomen := Vector3(0.40, 0.35, 0.45) if round_medium else Vector3(0.37, 0.32, 0.47)
			_ball(body, Vector3.ZERO, abdomen, BLACK)
			_ball(body, Vector3(0, 0.12, 0.06), Vector3(0.24, 0.225, 0.33), DARK)
			_ball(visual, Vector3(0, 0.43, -0.02), Vector3(0.27, 0.19, 0.31), DARK)
			_ball(head, Vector3.ZERO, Vector3(0.18, 0.15, 0.16), BLACK)
			_fangs(0.075, 0.2, 0.065)
			_eyes(0.05, Vector3(0.075, 0.075, -0.115))
			_legs(0.18, 0.42, -0.21, [0.87, -0.42, -1.27], [0.38, 0.43, 0.562],
					0.09, 0.034, BLACK, ASH, MEDIUM_WIDE_FAN if round_medium else FAN)
		Kind.SOLDIER:
			_trunk(Vector3(0, 0.44, 0.14), Vector3(0, 0.48, -0.42))
			_ball(body, Vector3.ZERO, Vector3(0.52, 0.28, 0.46), BLACK)
			_ball(body, Vector3(0, -0.02, 0.48), Vector3(0.34, 0.23, 0.32), DARK)
			for i in 5:
				var at := Vector3((i % 2) * 0.44 - 0.22 if i < 4 else 0.0, 0.17, 0.0)
				at.z = [-0.1, -0.1, 0.22, 0.22, 0.5][i]
				_spike(body, at, at + Vector3(at.x * 0.35, 0.24, 0.12), 0.08, PLATE)
			var shield := _ball(head, Vector3.ZERO, Vector3(0.44, 0.34, 0.13), PLATE)
			shield.rotate_x(-0.3)
			for side: float in [-1.0, 1.0]:
				_spike(head, Vector3(side * 0.24, -0.12, -0.08), Vector3(side * 0.34, -0.16, -0.42), 0.09, HORN.darkened(0.2), 0.06)
				_spike(head, Vector3(side * 0.34, -0.16, -0.42), Vector3(side * 0.14, -0.06, -0.74), 0.06, HORN)
			_eyes(0.055, Vector3(0.12, -0.04, -0.13))
			_legs(0.34, 0.42, -0.24, [0.6, -0.4, -1.25], [0.36, 0.34, 0.517], 0.125, 0.055, BLACK, ASH)
		Kind.SILK:
			_trunk(Vector3(0, 0.90, 0.30), Vector3(0, 0.76, -0.18))
			body.rotation.x = 0.7
			_ball(body, Vector3.ZERO, Vector3(0.19, 0.19, 0.42), GRAY)
			_spike(body, Vector3(0, 0, 0.30), Vector3(0, 0.02, 0.56), 0.07, GRAY.darkened(0.3))
			_ball(visual, Vector3(0, 0.76, 0.0), Vector3(0.11, 0.09, 0.15), GRAY.darkened(0.12))
			_ball(head, Vector3.ZERO, Vector3(0.12, 0.11, 0.12), GRAY.darkened(0.2))
			_eyes(0.042, Vector3(0.06, 0.04, -0.10))
			_legs(0.07, 0.76, -0.09, [0.808, -1.22], [0.608, 1.278], 0.038, 0.013, GRAY.darkened(0.25), GRAY.darkened(0.25))


## The eyes flare, and nothing else on the head.
static func stare(at: Node3D, size: float) -> void:
	for eye: Node3D in at.get_children():
		if eye.has_meta(&"eye"):
			eye.scale = Vector3.ONE * size


func _trunk(body_at: Vector3, head_at: Vector3) -> void:
	body = Node3D.new()
	body.position = body_at
	_on.add_child(body)
	head = Node3D.new()
	head.position = head_at
	_on.add_child(head)


func _eyes(radius: float, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var eye := _ball(head, Vector3(at.x * side, at.y, at.z), Vector3.ONE, EYES, radius)
		eye.set_meta(&"eye", true)
		var glow := eye.material_override as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission = EYES
		glow.emission_energy_multiplier = 2.0
		glow.disable_fog = true


## Two thick jaws with a fang under each, and the feelers beside them.
func _fangs(apart: float, long: float, thick: float) -> void:
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * apart, -0.02, -0.08)
		var end := root + Vector3(0, -long * 0.35, -long * 0.75)
		_spike(head, root, end, thick, ASH, thick * 0.85)
		_spike(head, end, end + Vector3(-side * 0.02, -long * 0.75, long * 0.1), thick * 0.55, HORN)
		var elbow := root + Vector3(side * apart * 1.6, long * 0.25, -long * 0.9)
		_spike(head, root + Vector3(side * apart, 0, 0.04), elbow, thick * 0.6, DARK, thick * 0.6)
		_spike(head, elbow, elbow + Vector3(0, -long * 1.2, -long * 0.4), thick * 0.6, DARK, thick * 0.4)


## Four on each side. Each joint has an angle up from level and a length, from the hip out to
## the foot. The knees are a little lighter.
func _legs(wide: float, high: float, front: float, angles: Array[float], lengths: Array[float], thick: float, thin: float, color: Color, knees: Color, fan: Array[float] = FAN) -> void:
	for i in 8:
		var side := -1.0 if i < 4 else 1.0
		var hip := Node3D.new()
		hip.position = Vector3(side * wide, high, front + (i % 4) * absf(front) * 0.8)
		hip.rotation.y = side * deg_to_rad(fan[i % 4])
		hip.set_meta(&"side", side)
		hip.set_meta(&"fan", fan[i % 4])
		hip.set_meta(&"angles", angles)
		hip.set_meta(&"lengths", lengths)
		_on.add_child(hip)
		for k in angles.size():
			var from := lerpf(thick, thin, float(k) / angles.size())
			var to := lerpf(thick, thin, float(k + 1) / angles.size())
			var joint := Node3D.new()
			hip.add_child(joint)
			_spike(joint, Vector3.ZERO, Vector3(0, lengths[k], 0), from, color, to)
			if k > 0 and knees != color:
				_ball(joint, Vector3.ZERO, Vector3.ONE * from * 1.12, knees)
		bend(hip, angles)
		legs.append(hip)


## Lays the joints of a leg at those angles, or only `share` of the way there from how it
## usually stands. A leg with two joints takes the first and the last.
static func bend(leg: Node3D, angles: Array[float], share := 1.0) -> void:
	if not leg.has_meta(&"angles"):
		return
	var side: float = leg.get_meta(&"side")
	var usual: Array[float] = leg.get_meta(&"angles")
	var lengths: Array[float] = leg.get_meta(&"lengths")
	var at := Vector3.ZERO
	for k in usual.size():
		var angle := lerpf(usual[k], angles[k if k < usual.size() - 1 else -1], share)
		var joint := leg.get_child(k) as Node3D
		joint.position = at
		joint.rotation = Vector3(0, 0, side * (angle - PI / 2.0))
		at += Vector3(side * cos(angle), sin(angle), 0) * lengths[k]


## The forward reach of an instant bite, easing back as share goes to zero.
static func pose_nip(visual: Node3D, legs: Array[Node3D], heading: Vector3, share: float) -> void:
	visual.position += (heading * 0.42 + Vector3.UP * 0.12) * share
	visual.rotation.x += 0.3 * share
	for i in legs.size():
		if legs[i]:
			var side := -1.0 if i < 4 else 1.0
			var reach := Vector3(0.0, side * (1.15 if i % 4 == 0 else 0.75 if i % 4 == 1 else -0.9), side * (0.35 if i % 4 < 2 else -0.15))
			legs[i].rotation = legs[i].rotation.lerp(reach, share)
			bend(legs[i], REACHING, 0.8 * share)


func _ball(on: Node3D, at: Vector3, half: Vector3, color: Color, radius := 1.0) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return _part(on, mesh, Transform3D(Basis.from_scale(half), at), color)


func _spike(on: Node3D, from: Vector3, to: Vector3, thick: float, color: Color, end := 0.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = thick
	mesh.top_radius = end
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 5
	mesh.rings = 0
	var up := (to - from).normalized()
	var across := up.cross(Vector3.BACK).normalized()
	_part(on, mesh, Transform3D(Basis(across, up, across.cross(up)), (from + to) / 2.0), color)


func _part(on: Node3D, mesh: Mesh, at: Transform3D, color: Color) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.transform = at
	on.add_child(part)
	return part
