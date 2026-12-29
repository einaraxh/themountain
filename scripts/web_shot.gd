class_name WebShot
extends Node3D
## A lump of web in flight. Slow enough to step out of its way.

const SPEED := 13.0
const DROP := 7.0
const WHITE := Color(0.93, 0.95, 0.97)

var prey: Player
var webbing: Webbing
var velocity := Vector3.ZERO
var _age := 0.0


static func paint() -> StandardMaterial3D:
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = WHITE
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	return white


func _ready() -> void:
	for i in 4:
		var box := BoxMesh.new()
		box.size = Vector3(0.09, 0.09, 0.75) if i > 0 else Vector3.ONE * 0.3
		var part := MeshInstance3D.new()
		part.mesh = box
		part.material_override = paint()
		part.set_meta(&"no_look", true)
		part.rotation = Vector3(i * 0.9, i * 1.3, i * 0.6)
		add_child(part)


## Aimed at where he will be if he goes on, but only partly.
func throw_from(at: Vector3) -> void:
	global_position = at
	reset_physics_interpolation()
	var time := at.distance_to(prey.global_position) / SPEED
	var goal := prey.global_position + prey.velocity * Vector3(1, 0, 1) * time * 0.55
	velocity = (goal - at) / time + Vector3.UP * DROP * time / 2.0


func _physics_process(delta: float) -> void:
	_age += delta
	velocity.y -= DROP * delta
	var to := global_position + velocity * delta
	rotation += Vector3(5, 7, 3) * delta
	if to.distance_to(prey.global_position) < 0.8:
		webbing.add()
		queue_free()
		return
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to, 5, [prey.get_rid()]))
	if hit or _age > 5.0:
		Effects.burst(get_parent() as Node3D, global_position, hit.normal if hit else Vector3.UP, 8, 2.0, 0.05, WHITE, 0.6)
		Effects.play(get_parent() as Node3D, global_position, Effects.splat(), 1.8, -8.0)
		queue_free()
		return
	global_position = to
