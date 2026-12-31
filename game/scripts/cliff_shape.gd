class_name CliffShape
extends Node3D
## Something pale on the far wall. It hangs still until it is looked at. Then it goes up the
## rock faster than anything should, and over the rim. Once, and never again.

## How long it lets itself be seen, in seconds.
@export var patience := 0.75
## Metres per second, straight up.
@export var speed := 27.0

const FUR := Color(0.88, 0.90, 0.95)
const SKIN := Color(0.20, 0.21, 0.26)

signal fled

var _seen := 0.0
var _going := false
var _gone := 0.0
var _stride := 0.0
var _limbs: Array[Node3D] = []
var _head := Node3D.new()
var _out := Vector3.LEFT
var _hold := Vector3.ZERO


func _ready() -> void:
	add_to_group(&"figures")
	hide()
	set_physics_process(false)
	# Belly to the wall: +Z is out of the rock and +Y up it.
	var fur := CargoLift._plain(FUR)
	var skin := CargoLift._plain(SKIN)
	_block(self, Vector3(0, 0.5, 0.85), Vector3(1.35, 1.9, 0.95), fur, 0.0)
	_block(self, Vector3(0, -0.75, 0.75), Vector3(1.0, 1.3, 0.8), fur, 0.0)
	_block(self, Vector3(0, 1.35, 1.05), Vector3(1.6, 0.7, 0.9), fur, 0.0)
	_head.position = Vector3(0, 1.75, 1.35)
	add_child(_head)
	_block(_head, Vector3(0, 0.1, 0), Vector3(0.72, 0.85, 0.7), fur, 0.0)
	_block(_head, Vector3(0, 0.02, 0.33), Vector3(0.52, 0.72, 0.12), skin, 0.0)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.95, 0.97, 1.0)
	white.disable_fog = true
	for x: float in [-0.13, 0.13]:
		_block(_head, Vector3(x, 0.2, 0.41), Vector3(0.13, 0.13, 0.05), white, 0.0)
	# Arms far too long, and legs.
	for limb: Array in [[Vector3(-0.75, 1.3, 0.8), 1.7, -0.5], [Vector3(0.75, 1.3, 0.8), 1.7, 0.5], [Vector3(-0.45, -1.2, 0.7), 1.25, -2.5], [Vector3(0.45, -1.2, 0.7), 1.25, 2.5]]:
		var joint := Node3D.new()
		joint.position = limb[0]
		joint.rotation.z = -limb[2]
		add_child(joint)
		_block(joint, Vector3(0, limb[1] * 0.45, 0.1), Vector3(0.34, limb[1], 0.34), fur, 0.0)
		_block(joint, Vector3(0, limb[1] * 1.3, -0.15), Vector3(0.22, limb[1] * 0.9, 0.22), skin, 0.12)
		_block(joint, Vector3(0, limb[1] * 1.78, -0.35), Vector3(0.42, 0.3, 0.2), skin, 0.0)
		_limbs.append(joint)
	scale = Vector3.ONE * 1.25


func _block(parent: Node3D, at: Vector3, size: Vector3, paint: Material, lean: float) -> void:
	CargoLift._part(parent, at, size, paint).rotation.x = lean


func settle(at: Vector3, out: Vector3) -> void:
	_out = Vector3(out.x, 0, out.z).normalized()
	_hold = at
	global_transform = Transform3D(Basis(Vector3.UP.cross(_out), Vector3.UP, _out).scaled(scale), at)
	reset_physics_interpolation()
	show()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# The head follows whoever is looking. Nothing else moves.
	var to := to_local(camera.global_position) - _head.position
	_head.rotation = Vector3(-clampf(to.y / to.length(), -0.6, 0.6), clampf(atan2(to.x, to.z), -1.3, 1.3), 0)
	if not _going:
		_seen = _seen + delta if _is_watched(camera) else 0.0
		_going = _seen > patience
		return
	_gone += delta
	var pace := speed * smoothstep(0.0, 0.18, _gone)
	_stride += delta * 19.0
	var up := global_position + Vector3.UP * pace * delta + Vector3.UP.cross(_out) * sin(_stride * 0.5) * 3.0 * delta
	var ray := PhysicsRayQueryParameters3D.create(up + _out * 14.0, up - _out * 14.0, PaintedBuilder.ROCK_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or _gone > 4.0:
		hide()
		set_physics_process(false)
		fled.emit()
		return
	var flat := (hit.position as Vector3) - up
	up += _out * flat.dot(_out) * (1.0 - exp(-14.0 * delta))
	global_position = up
	var climb := [-0.5, 0.5, -2.5, 2.5]
	for i in 4:
		var swing := sin(_stride + (0.0 if i in [0, 3] else PI))
		_limbs[i].rotation.z = -climb[i] * (1.0 - 0.35 * swing)
		_limbs[i].rotation.x = 0.35 * swing


func _is_watched(camera: Camera3D) -> bool:
	var to := global_position - camera.global_position
	if to.length() > 130.0 or (-camera.global_basis.z).dot(to.normalized()) < 0.88:
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, global_position + _out * 3.0)
	ray.exclude = [(get_parent() as Segment).player.get_rid()] # He is always in the way.
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
