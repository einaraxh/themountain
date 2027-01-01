extends Spiderling
## A small ground spider that rushes, nips, and pulls back.

const TINY_SPIDERS := &"act_one_tiny_spiders"
const SPACING := 0.95
const WORLD := 1 | 4 | 8


func _ready() -> void:
	if not is_instance_valid(prey):
		prey = get_tree().get_first_node_in_group(&"player") as Player
	super()
	add_to_group(TINY_SPIDERS)
	if not is_instance_valid(prey):
		set_physics_process(false)


func mob_state_name() -> String:
	if mode == Mode.STALK:
		return "Rush"
	if mode == Mode.RECOVER and _snap > 0.0:
		return "Nip"
	return super()


func _make_up_its_mind() -> void:
	_go(Mode.STALK, 0.0)


func _run(to: Vector3, way: Vector3, delta: float) -> Vector3:
	if not is_instance_valid(prey) or prey.health <= 0.0:
		return Vector3.ZERO
	var distance := to.length()
	var above := prey.global_position.y - Player.HALF_HEIGHT - global_position.y
	var clear := _clear_to_prey()
	if distance <= nip_range and absf(above) < 0.8 and is_on_floor() and clear:
		_turn(way, delta, 20.0)
		if prey.can_be_hit(Player.Hit.LIGHT) and _heading.dot(way) > 0.55:
			_nip()
			velocity *= 0.65
			return Vector3.ZERO
		# Give the spider at the front a little room to finish its nip.
		var step := _make_room(way.rotated(Vector3.UP, _side * PI / 2.0))
		return step.limit_length(1.0) * run_speed * 0.45

	var path := to if clear and absf(above) < 1.0 else _way_to(
			prey.global_position - Vector3.UP * Player.HALF_HEIGHT, delta)
	if absf(above) > 1.0 and path.length_squared() < 0.4:
		return Vector3.ZERO
	var direction := path.normalized() if path.length_squared() > 0.04 else way
	var movement := _make_room(direction)
	_turn(movement.normalized() if movement.length_squared() > 0.04 else way, delta, 14.0)
	return movement * run_speed


func _make_room(way: Vector3) -> Vector3:
	var step := way
	var sideways := way.rotated(Vector3.UP, PI / 2.0)
	for other: Spiderling in get_tree().get_nodes_in_group(TINY_SPIDERS):
		if other == self or other.prey != prey or other.health <= 0 or other.is_queued_for_deletion():
			continue
		var gap := _flat_to(other.global_position)
		var distance := gap.length()
		if distance > 0.01 and distance < SPACING and absf(other.global_position.y - global_position.y) < 0.75:
			var toward := gap / distance
			var overlap := 1.0 - distance / SPACING
			step -= toward * overlap * 1.25
			if toward.dot(way) > 0.55:
				var lane := gap.dot(sideways)
				var pass_side := -signf(lane) if absf(lane) > 0.08 else _side
				step += sideways * pass_side * overlap * 0.7
	return step.limit_length(1.0)


func _clear_to_prey() -> bool:
	var from := global_position + Vector3.UP * 0.25
	var query := PhysicsRayQueryParameters3D.create(from, prey.global_position, WORLD, [get_rid(), prey.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
