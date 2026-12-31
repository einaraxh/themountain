class_name SpentShell
extends Node3D
## An empty shell from the pump shotgun. It tumbles out, bounces off rock and timber,
## and lies there for a while before it shrinks away.

const RED := Color(0.72, 0.13, 0.1)
const BRASS := Color(0.86, 0.66, 0.26)
const LENGTH := 0.12
const RADIUS := 0.027
const GRAVITY := 14.0
const LIES_FOR := 12.0
## The oldest one goes first.
const MOST := 24

static var _lying: Array[SpentShell] = []

var _speed := Vector3.ZERO
var _spin := Vector3.ZERO
var _age := 0.0
var _resting := false


static func eject(stage: Node3D, from: Transform3D, speed: Vector3) -> SpentShell:
	var shell := SpentShell.new()
	shell._speed = speed
	shell._spin = from.basis * Vector3(randf_range(-6.0, 6.0), randf_range(8.0, 14.0), randf_range(-16.0, -10.0))
	shell._add_part(RED, RADIUS, LENGTH * 0.72, -LENGTH * 0.14)
	shell._add_part(BRASS, RADIUS * 1.12, LENGTH * 0.28, LENGTH * 0.36)
	stage.add_child(shell)
	shell.global_transform = from.orthonormalized()
	shell.reset_physics_interpolation()
	_lying.append(shell)
	if _lying.size() > MOST:
		_lying[0].queue_free()
		_lying.remove_at(0)
	return shell


func _exit_tree() -> void:
	_lying.erase(self)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIES_FOR:
		scale = Vector3.ONE * maxf(1.0 - (_age - LIES_FOR) * 2.0, 0.01)
		if _age > LIES_FOR + 0.5:
			queue_free()
	if _resting:
		return
	_speed.y -= GRAVITY * delta
	var step := _speed * delta
	var ray := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * RADIUS,
			Gun.ROCK | Gun.TIMBER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		global_position += step
		if _spin.length() > 0.01:
			global_basis = Basis(_spin.normalized(), _spin.length() * delta) * global_basis
		return
	var normal: Vector3 = hit.normal
	global_position = hit.position + normal * RADIUS
	var hard := -_speed.dot(normal)
	if hard > 0.8:
		Effects.play(get_parent(), global_position, Effects.click(), 2.2, -16.0 + minf(hard, 5.0))
	_speed = _speed.bounce(normal) * 0.42
	_spin *= -0.5
	if _speed.length() < 0.7 and normal.y > 0.5:
		_lie_down(normal)


## Flat on its side, however it came down.
func _lie_down(normal: Vector3) -> void:
	_resting = true
	var along := global_basis.z.slide(normal)
	if along.length() < 0.1:
		along = global_basis.x.slide(normal)
	global_basis = Basis.looking_at(-along.normalized(), normal)


func _add_part(color: Color, radius: float, length: float, at: float) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = length
	tube.radial_segments = 7
	tube.rings = 0
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	var part := MeshInstance3D.new()
	part.mesh = tube
	part.material_override = paint
	part.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, at))
	add_child(part)
