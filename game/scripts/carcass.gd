class_name Carcass
extends Node3D
## What the axe leaves of a spider: the body goes down where it stood with a wound in its
## side, its eyes go dark, and its legs give way, or curl up if it ends on its back. A leg or two and sometimes the head come off, and don't go far.

const LIES := 6.0

## Takes over `looks`, the node that holds all of it.
static func start(stage: Node3D, looks: Node3D, body: Node3D, head: Node3D, legs: Array[Node3D], size: float, away: Vector3) -> void:
	var one := Carcass.new()
	stage.add_child(one)
	one.global_position = looks.global_position
	one._fall(stage, looks, body, head, legs, size, away)


func _fall(stage: Node3D, looks: Node3D, body: Node3D, head: Node3D, legs: Array[Node3D], size: float, away: Vector3) -> void:
	var at := looks.global_position + Vector3.UP * 0.35 * size
	var splatter := Splatter.start(stage, at, away, Splatter.Kind.CHOP, 0.4 * size)
	var left: Array[Node3D] = []
	for leg in legs:
		if leg:
			left.append(leg)
	left.shuffle()
	for i in mini(randi_range(1, 2), left.size()):
		splatter.throw(left.pop_back(), 2, 0.05, 0.06 * size)
	if randf() < 0.45:
		splatter.wound(body.get_parent(), head.global_position, (head.global_position - body.global_position).normalized(), 0.13 * size)
		splatter.throw(head, 0, 0.14 * size, 0.08 * size)
	var side := away.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var hit := (Vector3.UP * 0.7 - away + side * 0.5).normalized()
	splatter.wound(body, body.global_position + hit * 0.27 * size, hit, 0.17 * size)

	for eye in head.get_children():
		if eye.has_meta(&"eye"):
			var dark := StandardMaterial3D.new()
			dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dark.albedo_color = Color(0.16, 0.05, 0.04)
			eye.set_meta(&"no_look", true)
			(eye as MeshInstance3D).material_override = dark
	looks.reparent(self)
	looks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	looks.scale = Vector3.ONE * size
	var space := get_world_3d().direct_space_state
	var end := at + away * 0.45 * size
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, end + away * 0.4 * size, 5)):
		end = at
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(end + Vector3.UP * 0.2, end + Vector3.DOWN * 12.0, 5))
	if ground.is_empty():
		queue_free()
		return
	var hip: float = legs[0].position.y if legs[0] else 0.42
	# On its back now and then. Otherwise flat on its belly, a bit to one side.
	var over := randf() < 0.45
	var lies := Vector3(0.0, looks.rotation.y + randf_range(-0.5, 0.5), PI + randf_range(-0.3, 0.3) if over else randf_range(-0.35, 0.35))
	var low: Vector3 = ground.position + Vector3.UP * size * (hip + 0.18 if over else 0.16 - hip)
	var time := clampf(0.22 + 0.09 * (at.y - low.y), 0.25, 0.8)
	var fall := create_tween().set_parallel()
	fall.tween_property(looks, "global_position", low, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(looks, "rotation", lies, time)
	for leg in left:
		var curl := randf_range(0.65, 1.0)
		var ends := BroodBody.CURLED if over else BroodBody.LIMP
		fall.tween_method(func(share: float) -> void: BroodBody.bend(leg, ends, share * curl), 0.0, 1.0, randf_range(0.35, 0.8)).set_delay(randf_range(0.0, 0.25))
		fall.tween_property(leg, "rotation:z", 0.0, 0.3)
	fall.chain().tween_callback(func() -> void: splatter._pool(ground.position, 0.42 * size))
	fall.chain().tween_interval(LIES)
	fall.chain().tween_property(self, "position:y", position.y - 0.9 * size, 1.5)
	fall.chain().tween_callback(queue_free)
