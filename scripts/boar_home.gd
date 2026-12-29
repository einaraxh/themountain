extends Node3D
## Where boars live. Put one on the ground: they roam round it, and new ones come some time
## after the old ones are gone, but never while he is near.

const Boar := preload("res://scripts/boar.gd")

@export var boars := 2
## How far from here they go, in metres.
@export var roam := 12.0
@export var back_after := 180.0
## New ones only come when he is at least this far away.
@export var out_of_sight := 45.0

var _waiting: Array[float] = []


func _ready() -> void:
	# The ground is there when the physics have seen it.
	for i in 3:
		await get_tree().physics_frame
	for i in boars:
		_come()


func _physics_process(delta: float) -> void:
	for i in _waiting.size():
		_waiting[i] -= delta
	if _waiting.is_empty() or _waiting[0] > 0.0:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player and player.global_position.distance_to(global_position) > out_of_sight:
		_waiting.pop_front()
		_come()


func _come() -> void:
	var space := get_world_3d().direct_space_state
	for attempt in 12:
		var at := global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * roam * 0.7 * sqrt(randf())
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.5, at + Vector3.DOWN * 2.5, 1))
		if hit.is_empty() or hit.normal.y < 0.8:
			continue
		var boar := Boar.new()
		boar.home = global_position
		boar.roam = roam
		boar.died.connect(func() -> void: _waiting.append(back_after))
		boar.position = hit.position + Vector3.UP * 0.1
		get_parent().add_child(boar)
		return
	push_warning("%s: no room for a boar here" % name)
