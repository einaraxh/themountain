class_name WaterWheel
extends Node3D
## Drives the lift. It turns with the cable, and a belt runs up to the wheel in the tower.

@export var lift: CargoLift
@export var radius := 3.1
## The wheel in the tower that the cable runs over.
@export var tower_wheel: Node3D

var _wheel := Node3D.new()
var _idle := 0.0


func _ready() -> void:
	add_child(_wheel)
	var wood := CargoLift._plain(MineHall.WOOD)
	var pale := CargoLift._plain(MineHall.WOOD_TOP)
	var iron := CargoLift._plain(Drawbridge.IRON)
	const SPOKES := 10
	for i in SPOKES:
		var spoke := Node3D.new()
		spoke.rotation.z = TAU * i / SPOKES
		_wheel.add_child(spoke)
		CargoLift._part(spoke, Vector3(0, radius / 2.0, 0), Vector3(0.18, radius, 0.18), wood)
		CargoLift._part(spoke, Vector3(0, radius, 0), Vector3(0.12, 0.75, 1.3), pale)
		for z: float in [-0.6, 0.6]:
			var rim := CargoLift._part(spoke, Vector3(0, radius * 0.93, z), Vector3(TAU * radius / SPOKES * 0.97, 0.22, 0.12), wood)
			rim.position = Vector3(0, radius * 0.93, z)
	CargoLift._part(_wheel, Vector3(0, 0, 2.6), Vector3(0.3, 0.3, 6.0), iron)
	CargoLift._part(_wheel, Vector3(0, 0, 4.2), Vector3(1.1, 1.1, 0.5), wood)
	CargoLift._part(_wheel, Vector3(0, 0, 4.2), Vector3(1.1, 1.1, 0.5), wood).rotation.z = PI / 4.0
	for i in 8:
		var spoke := Node3D.new()
		spoke.rotation.x = TAU * i / 8.0
		tower_wheel.add_child(spoke)
		CargoLift._part(spoke, Vector3(0, 0.36, 0), Vector3(0.14, 0.72, 0.12), wood)
		CargoLift._part(spoke, Vector3(0, 0.74, 0), Vector3(0.3, 0.14, 0.6), iron)
	var drum := global_position + Vector3(0, 0, 4.2)
	for side: float in [-0.5, 0.5]:
		Drawbridge.stretch(Drawbridge.link(self), drum + Vector3(0, side, 0), tower_wheel.global_position + Vector3(0.6, side, 0))
	var spray := CPUParticles3D.new()
	spray.mesh = BoxMesh.new()
	(spray.mesh as BoxMesh).size = Vector3.ONE * 0.12
	var foam := StandardMaterial3D.new()
	foam.albedo_color = Color(0.9, 0.96, 1.0)
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray.material_override = foam
	spray.amount = 60
	spray.lifetime = 1.3
	spray.position = Vector3(radius * 0.9, 1.4, 0)
	spray.direction = Vector3(0.2, 1, -0.3)
	spray.spread = 55.0
	spray.initial_velocity_min = 1.5
	spray.initial_velocity_max = 4.0
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(0.8, 0.2, 0.7)
	add_child(spray)


## With the lift at rest it only trickles round.
func _process(delta: float) -> void:
	_idle += delta * 0.25
	_wheel.rotation.z = -_idle - absf(lift.travelled) * 0.35
	tower_wheel.rotation.x = -lift.travelled / 0.8
