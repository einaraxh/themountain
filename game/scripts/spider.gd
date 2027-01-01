class_name Spider
extends CharacterBody3D
## Small melee enemy with a mind of its own. Far off it dithers: scuttles, stops,
## stares and drums its legs. Nearer it circles. Only a few at a time dare to come
## all the way; those rear up as a warning, then lunge. It comes in four sizes, from 1
## to 4 health. A hit it survives knocks it back and costs it two legs.

enum State { IDLE, CHASE, REAR_UP, LUNGE, RECOVER, KNOCKED, DITHER, CIRCLE, STARTLED, HOMEWARD }
enum Temper { BOLD, SHY, SCATTERBRAINED }

signal died

## Its health: an axe strike takes 1, a shot 2. Also decides how big it is.
@export_range(1, 4) var toughness := 3
## Its health if that is not just its size, for places where weapons do more damage.
@export var hit_points := 0
@export var notice_range := 10.0
@export var wander_speed := 0.9
@export var chase_speed := 5.2
@export var bite_range := 1.7
## The warning before a bite: time to back off or shoot.
@export var rear_up_time := 0.3
@export var lunge_speed := 10.0
@export var lunge_time := 0.2
@export var recover_time := 0.45
## Out of action this long after being knocked back.
@export var knocked_time := 0.42
## Follows stairs and bridges to the dwarf, where the place has a NavigationRegion3D.
@export var finds_paths := false

@export_group("Courage")
## Further away than this it dithers. Nearer, it circles.
@export var far_range := 9.0
## Seconds it dithers and circles before it has had enough, at the least and at the most.
@export var dither_time := Vector2(1.2, 3.0)
@export var circle_time := Vector2(0.4, 1.6)
@export var circle_speed := 3.4
## How many may attack at once. The others keep circling.
@export var most_attackers := 4
## When so few are left they stop hesitating.
@export var last_ones := 2
## Others this close jump when one bursts.
@export var startle_range := 4.0

const BODY := Color(0.16, 0.13, 0.19)
const LOWEST := -60.0

## What each size is like, from 1 to 4 health. `scale` is how big it is, `kick` how far a
## blow throws it and `weight` how much of the attackers' places it takes up.
## `burst` is how fast it flies apart, where 1 takes about a second.
const SIZES: Array[Dictionary] = [
	{"scale": 0.55, "burst": 6.0, "speed": 1.25, "bite": 12.0, "kick": 1.4, "warning": 0.75, "weight": 0.5, "tempers": [Temper.SHY, Temper.SCATTERBRAINED]},
	{"scale": 0.8, "burst": 3.5, "speed": 1.1, "bite": 12.0, "kick": 1.15, "warning": 0.9, "weight": 1.0, "tempers": [Temper.SHY, Temper.SCATTERBRAINED, Temper.BOLD]},
	{"scale": 1.0, "burst": 2.0, "speed": 1.0, "bite": 12.0, "kick": 1.0, "warning": 1.0, "weight": 1.0, "tempers": [Temper.SHY, Temper.SCATTERBRAINED, Temper.BOLD]},
	{"scale": 1.5, "burst": 1.0, "speed": 0.75, "bite": 24.0, "kick": 0.35, "warning": 1.4, "weight": 1.0, "tempers": [Temper.BOLD]},
]

## Seconds longer it is dazed by the blow that makes it weak enough to be executed.
const STAGGER := 0.9

var prey: Player
## It guards the ground around its home, if `leash` is above 0: when the dwarf is further
## than that from there, it turns back.
var home := Vector3.ZERO
var leash := 0.0
var state := State.IDLE
var _hit_at := -100.0
var health := 0
var full_health: int:
	get: return hit_points if hit_points > 0 else toughness

var _time := 0.0
var _heading := Vector3.FORWARD
var _bitten := false
var _gait := randf() * 10.0
var _side := 1.0 if randf() < 0.5 else -1.0
var _way := PackedVector3Array()
var _way_age := randf() * 0.4

var temper := Temper.BOLD
## How much higher than usual the health bar and the marker have to be.
var extra_height := 0.0
var _kind: Dictionary
var _size := 1.0
var _age := 0.0
## Seconds of hesitation left, far away and while circling.
var _dither_left := 0.0
var _circle_left := 0.0
var _committed := false
var _ring := randf_range(4.0, 6.0)
## Dithering and circling go in fits and starts. While it stands still it taps its legs.
var _scuttling := false
var _drift := 0.0
var _tapping := 0.0
var _head_tilt := 0.0
var _legs: Array[Node3D] = []
var _head: Node3D
var _body: Node3D
## The parts that are white for a moment after a hit, and what they looked like before.
var _true_colors := {}

@onready var visual: Node3D = $Visual


## Current behavior for the spawn menu overlay.
func mob_state_name() -> String:
	return State.find_key(state).capitalize()


func _ready() -> void:
	add_to_group(&"enemies")
	_time = randf_range(0.5, 2.5)
	_heading = -global_basis.z
	rotation = Vector3.ZERO
	health = full_health
	_kind = SIZES[clampi(toughness, 1, SIZES.size()) - 1]
	_size = _kind.scale
	extra_height = 0.8 * (_size - 1.0)
	temper = _kind.tempers.pick_random()
	chase_speed *= _kind.speed
	circle_speed *= _kind.speed
	rear_up_time *= _kind.warning
	bite_range += maxf(_size - 1.0, 0.0) * 0.6
	var ball := SphereShape3D.new()
	ball.radius = 0.34 * _size
	var shape: CollisionShape3D = $Shape
	shape.shape = ball
	shape.position.y = ball.radius
	_dither_left = randf_range(dither_time.x, dither_time.y)
	_circle_left = randf_range(circle_time.x, circle_time.y)
	match temper:
		Temper.BOLD:
			_dither_left *= 0.4
			_circle_left *= 0.4
		Temper.SHY:
			_dither_left *= 1.4
			_circle_left *= 1.5
			_ring += 1.2
	visual.scale = Vector3.ONE * _size
	_build()


func _physics_process(delta: float) -> void:
	_time -= delta
	_age += delta
	_tapping = 0.0
	var to := prey.global_position - global_position if is_instance_valid(prey) else Vector3.INF
	var height := absf(to.y)
	to.y = 0.0
	var distance := to.length()
	var wanted := Vector3.ZERO
	var roams := leash <= 0.0 or not is_instance_valid(prey) or _flat_between(prey.global_position, home) < leash
	if not roams and state in [State.CHASE, State.DITHER, State.CIRCLE, State.STARTLED]:
		_committed = false
		_enter(State.HOMEWARD, 0.0)

	match state:
		State.HOMEWARD:
			_heading = _steer(((home - global_position) * Vector3(1, 0, 1)).normalized())
			wanted = _heading * chase_speed * 0.8
			if _flat_between(global_position, home) < 3.5 or (roams and distance < notice_range * 0.6 and height < 4.0):
				_enter(State.IDLE, 0.0)
		State.IDLE:
			if _time <= 0.0:
				_time = randf_range(1.0, 3.0)
				_heading = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			wanted = _heading * wander_speed
			if roams and distance < notice_range and height < 4.0:
				alert()
		State.DITHER:
			_dither_left -= delta
			wanted = _dither(to, delta)
			if distance < far_range or _dither_left <= 0.0 or _must_come():
				_choose(distance, height)
		State.CIRCLE:
			_circle_left -= delta
			wanted = _circle(to, distance)
			if distance > far_range + 1.5 or height > 1.5 or _must_come() or (_circle_left <= 0.0 and _may_attack()):
				_choose(distance, height)
		State.STARTLED:
			_heading = to.normalized()
			if _time <= 0.0:
				_choose(distance, height)
		State.CHASE:
			if _committed and distance > far_range * 1.4:
				_committed = false
			elif not _committed and distance < far_range and height < 1.5:
				_choose(distance, height)
			var way := _way_to_prey(delta) if finds_paths else to
			_heading = _steer(way.normalized()) if way.length() > 0.1 else _heading
			wanted = _heading * chase_speed
			if height > 1.5 and (_way.size() < 2 and way.length() < 0.6 if finds_paths else distance < 2.0):
				wanted = Vector3.ZERO # The dwarf is up a wall. Wait below.
			elif distance < bite_range and height < 1.5:
				_enter(State.REAR_UP, rear_up_time)
		State.REAR_UP:
			_heading = to.normalized()
			if _time <= 0.0:
				_bitten = false
				_enter(State.LUNGE, lunge_time)
		State.LUNGE:
			wanted = _heading * lunge_speed
			if not _bitten and distance < 1.0 + maxf(_size - 1.0, 0.0) * 0.6 and height < 1.2:
				_bitten = true
				prey.take_bite(global_position, _kind.bite)
			if _time <= 0.0:
				_enter(State.RECOVER, recover_time)
		State.RECOVER:
			wanted = -_heading * wander_speed
			if _time <= 0.0:
				_committed = false
				_circle_left = randf_range(0.0, 0.5)
				_choose(distance, height)
		State.KNOCKED:
			if _time <= 0.0:
				state = State.CHASE

	var grip := 40.0 if state == State.LUNGE else 16.0
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wanted, grip * delta)
	velocity = Vector3(flat.x, velocity.y - 20.0 * delta, flat.z)
	if finds_paths and state in [State.CHASE, State.DITHER, State.CIRCLE] and is_on_floor() and is_on_wall():
		velocity.y = 3.5 # Hops over low edges, such as the side of a step.
	move_and_slide()
	if global_position.y < LOWEST: # Knocked out of the place altogether.
		take_blast(global_position)
		return
	_animate(delta, flat.length())


func alert() -> void:
	if state == State.IDLE:
		_scuttling = false
		_enter(State.DITHER if _dither_left > 0.0 else State.CHASE, 0.0)


func is_pressuring_melee(target: Player) -> bool:
	return prey == target and health > 0 and (state in [State.REAR_UP, State.LUNGE] \
			or (state == State.CHASE and _flat_to(target.global_position).length_squared() < bite_range * bite_range))


# --- Courage ------------------------------------------------------------------

func _choose(distance: float, height: float) -> void:
	if _must_come():
		_committed = true
		_enter(State.CHASE, 0.0)
	elif distance > far_range:
		_enter(State.DITHER if _dither_left > 0.0 else State.CHASE, 0.0)
	elif height > 1.5:
		_enter(State.CHASE, 0.0) # Stairs in between: no room for a dance.
	elif _circle_left <= 0.0 and _may_attack():
		_committed = true
		_enter(State.CHASE, 0.0)
	else:
		_enter(State.CIRCLE, 0.0)


## The last few never keep him waiting.
func _must_come() -> bool:
	return _age > 3.0 and get_tree().get_nodes_in_group(&"enemies").size() <= last_ones


func _may_attack() -> bool:
	var attackers := 0.0
	for other: Node in get_tree().get_nodes_in_group(&"enemies"):
		if other is Spider and other != self and (other as Spider)._committed:
			attackers += (other as Spider)._kind.weight
	return attackers < most_attackers


## Short dashes in roughly the right direction, with stops to stare in between.
func _dither(to: Vector3, delta: float) -> Vector3:
	var way := _way_to_prey(delta) if finds_paths else to
	if _time <= 0.0:
		_scuttling = not _scuttling
		_time = randf_range(0.35, 0.95) if _scuttling else randf_range(0.3, 1.1)
		_head_tilt = [-0.3, 0.0, 0.3].pick_random()
		var astray := 1.5 if temper == Temper.SCATTERBRAINED else 1.0
		_drift = deg_to_rad(randf_range(15.0, 75.0)) * astray * _elbow_room(way) * [-1.0, 1.0].pick_random()
		if randf() < 0.1 * astray:
			_drift += 0.7 * PI * signf(_drift)
	if not _scuttling:
		_heading = to.normalized()
		_tapping = 1.0
		return Vector3.ZERO
	var direction := way.normalized().rotated(Vector3.UP, _drift)
	if not _can_go(direction):
		_drift = 0.0
		direction = way.normalized()
	_heading = _steer(direction)
	return _heading * chase_speed * 1.15


## Sideways round the dwarf, always facing him, and slowly nearer.
func _circle(to: Vector3, distance: float) -> Vector3:
	_heading = to.normalized()
	if _time <= 0.0:
		_scuttling = not _scuttling or randf() < 0.4
		_time = randf_range(0.5, 1.4) if _scuttling else randf_range(0.25, 0.7)
		_head_tilt = [-0.3, 0.0, 0.3].pick_random()
		_ring = maxf(_ring - 0.35, 3.2)
		if randf() < 0.3:
			_side = -_side
	var inward := _heading * clampf(distance - _ring, -1.0, 1.0)
	if not _scuttling and absf(distance - _ring) < 1.5:
		_tapping = 1.0
		return Vector3.ZERO
	var direction := _heading.rotated(Vector3.UP, _side * PI / 2.0) + inward
	if not _can_go(direction.normalized()):
		_side = -_side
		direction = _heading.rotated(Vector3.UP, _side * PI / 2.0) + inward
		if not _can_go(direction.normalized()):
			return Vector3.ZERO
	return _steer(direction.normalized()) * circle_speed * (1.5 if distance < _ring - 1.0 else 1.0)


## 1 on an open floor, 0 in a narrow passage.
func _elbow_room(way: Vector3) -> float:
	var from := global_position + Vector3.UP * 0.3
	var room := 0.0
	for side: float in [-1.0, 1.0]:
		var reach := way.normalized().rotated(Vector3.UP, side * PI / 2.0) * 3.0
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + reach, 5))
		room += (from.distance_to(hit.position) if hit else 3.0) / 6.0
	return room


## Whether a step that way ends on ground it can walk on.
func _can_go(direction: Vector3) -> bool:
	var there := global_position + direction * 1.2
	var from := global_position + Vector3.UP * 0.3
	if not get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, there + Vector3.UP * 0.3, 5)).is_empty():
		return false
	var map := get_world_3d().navigation_map
	if not finds_paths or NavigationServer3D.map_get_iteration_id(map) == 0:
		return true
	if not NavigationServer3D.map_get_closest_point_owner(map, there).is_valid():
		return true # Some maps have no baked navigation, even after the map has synced.
	return _flat_to(there).distance_to(_flat_to(NavigationServer3D.map_get_closest_point(map, there))) < 0.3


## Another one burst close by: a hop away, and a moment to think it over.
func startle(from: Vector3) -> void:
	if temper == Temper.BOLD or state in [State.LUNGE, State.KNOCKED]:
		return
	var away := _flat_to(from).normalized() * -1.0
	velocity = (away * 4.0 if _can_go(away) else Vector3.ZERO) + Vector3.UP * randf_range(2.5, 4.0)
	_committed = false
	_circle_left = maxf(_circle_left, randf_range(0.3, 1.2))
	_enter(State.STARTLED, randf_range(0.45, 0.8))


# --- Harm ---------------------------------------------------------------------


## A blow that hurts and throws it back, `knockback` in metres per second. `swing` is 1
## for a blow from right to left and -1 for the other way.
func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, kind := Splatter.Kind.CHOP) -> void:
	if is_queued_for_deletion():
		return
	var was_weak := can_be_finished()
	health -= damage
	_hit_at = _age
	if health <= 0:
		take_blast(from, kind, swing)
		return
	var away := _flat_to(from).normalized() * -1.0
	_heading = -away
	velocity = away * knockback * _kind.kick + Vector3.UP * 3.0 * minf(_kind.kick, 1.0)
	_enter(State.KNOCKED, knocked_time * clampf(_kind.kick, 0.6, 1.0))
	if can_be_finished() and not was_weak and get_tree().get_first_node_in_group(Execution.GROUP):
		_time += STAGGER # A chance to finish it.
	var stage := get_parent() as Node3D
	var at := global_position + Vector3.UP * 0.35 * _size
	_end_flash()
	_lose_legs(stage, at, away.rotated(Vector3.UP, swing * 0.6), kind)
	_flash_white()
	Effects.play(stage, at, Effects.splat(), 1.5, -6.0)
	visual.scale = Vector3(1.3, 0.6, 1.3) * _size
	create_tween().tween_property(visual, "scale", Vector3.ONE * _size, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Half its health is gone. Then he may execute it, on the maps where he can.
func can_be_finished() -> bool:
	return health > 0 and health * 2 <= full_health and is_in_group(&"enemies") and not is_queued_for_deletion()


## Seconds since he last hit it.
func since_hit() -> float:
	return _age - _hit_at


## The end of it by an execution.
func finish(from: Vector3, _away: Vector3) -> void:
	take_blast(from, Splatter.Kind.CHOP)


## Always the end of it. `kind` is how it comes apart.
func take_blast(from: Vector3, kind := Splatter.Kind.SHOT, swing := 0.0) -> void:
	if is_queued_for_deletion():
		return
	var stage := get_parent() as Node3D
	var at := global_position + Vector3.UP * 0.35 * _size
	var away := (_flat_to(from) * -1.0).rotated(Vector3.UP, swing * 0.6)
	_end_flash()
	_come_apart(stage, at, away, kind)
	Effects.play(stage, at, Effects.splat(), 1.0 / sqrt(_size))
	Effects.freeze(get_tree(), 0.03 if kind == Splatter.Kind.CHOP else 0.045)
	for other: Node in get_tree().get_nodes_in_group(&"enemies"):
		if other is Spider and (other as Spider).global_position.distance_to(at) < 9.0:
			(other as Spider).alert()
			if other != self and (other as Spider).global_position.distance_to(at) < startle_range:
				(other as Spider).startle(at)
	remove_from_group(&"enemies")
	died.emit()
	queue_free()


## The end of it as well, but whole: nailed to a wall behind it by a bolt.
func pin(at: Vector3, out: Vector3) -> void:
	if is_queued_for_deletion() or not is_in_group(&"enemies"):
		return
	remove_from_group(&"enemies")
	died.emit()
	_end_flash()
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	Effects.play(get_parent(), at, Effects.splat(), 1.3, -4.0)
	Effects.freeze(get_tree(), 0.05)
	for i in _legs.size():
		if _legs[i]:
			var side := -1.0 if i < 4 else 1.0
			create_tween().tween_property(_legs[i], "rotation:z", side * randf_range(0.5, 1.0), 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Its belly faces out, and it hangs from the bolt.
	var flat := Basis.looking_at(Vector3.UP.slide(out), out).orthonormalized().rotated(out, randf_range(-0.9, 0.9))
	visual.rotation = Vector3.ZERO
	visual.position = Vector3.ZERO
	var goal := Transform3D(flat, at + out * 0.02)
	var fly := create_tween()
	fly.tween_property(self, "global_transform", goal, clampf(global_position.distance_to(at) / 40.0, 0.03, 0.15))
	fly.tween_interval(14.0)
	fly.tween_property(self, "global_position", at - out * 1.2, 2.5)
	fly.tween_callback(queue_free)
	for other: Node in get_tree().get_nodes_in_group(&"enemies"):
		if other is Spider and (other as Spider).global_position.distance_to(at) < startle_range:
			(other as Spider).startle(at)


func _flash_white() -> void:
	_end_flash()
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		_true_colors[part] = part.material_override
		part.material_override = white
	await get_tree().create_timer(0.08, false).timeout
	_end_flash()


func _end_flash() -> void:
	for part: MeshInstance3D in _true_colors:
		part.material_override = _true_colors[part]
	_true_colors.clear()


## One leg from each side.
func _lose_legs(stage: Node3D, at: Vector3, away: Vector3, kind: Splatter.Kind) -> void:
	var lost: Array[Node3D] = []
	for first: int in [0, 4]:
		var left := range(first, first + 4).filter(func(i: int) -> bool: return _legs[i] != null)
		if left.is_empty():
			continue
		var pick: int = left.pick_random()
		lost.append(_legs[pick])
		_legs[pick] = null
	var splatter := Splatter.start(stage, at, away, kind, 0.5 * _size)
	for leg in lost:
		splatter.throw(leg, 2, 0.04, 0.1 * _size, true)


## The bigger it is, the more of it is left. The two small sizes burst into shards, the
## third breaks into large pieces, and the largest just collapses. The axe
## leaves whole legs, the head and a few big chunks of all but the largest.
func _come_apart(stage: Node3D, at: Vector3, away: Vector3, kind: Splatter.Kind) -> void:
	var chopped := kind == Splatter.Kind.CHOP
	if toughness >= 4:
		_collapse(stage, at, away, kind)
		return
	var whole := chopped or toughness == 3
	var splatter := Splatter.start(stage, at, away, kind, 0.7 if toughness == 3 else _size, _kind.burst)
	splatter.shatter(at, 0.34 * _size, 3 if whole else 4 + toughness * 2)
	if chopped:
		splatter.lumps(at, 0.34 * _size, 2)
	elif whole:
		splatter.lumps(at, 0.34 * _size, 4, 1.35)
	else:
		splatter.lumps(at, 0.34 * _size, 3)
	if whole:
		splatter.throw(_head, 0, 0.16 * _size, 0.1 * _size)
	else:
		splatter.shatter(_head.global_position, 0.2 * _size, 2 + toughness / 2)
	for i in _legs.size():
		var leg := _legs[i]
		if leg == null:
			continue
		if whole or i % 2 == 0:
			splatter.throw(leg, 2, 0.04, 0.1 * _size, true)
		else:
			for bone in leg.get_children():
				splatter.throw(bone, 1, 0.04, 0.07 * _size, true)


## Too big to burst: a leg or two and some chunks fly, and the rest goes down.
func _collapse(stage: Node3D, at: Vector3, away: Vector3, kind: Splatter.Kind) -> void:
	var chopped := kind == Splatter.Kind.CHOP
	var splatter := Splatter.start(stage, at, away, kind, 0.8)
	splatter.lumps(at, 0.34 * _size, 1 if chopped else 3, 0.8)
	splatter.shatter(at, 0.34 * _size, 2 if chopped else 5)
	var left := _legs.filter(func(leg: Node3D) -> bool: return leg != null)
	left.shuffle()
	while left.size() > 4:
		splatter.throw(left.pop_back(), 2, 0.04, 0.1 * _size, true)
	# The holes are where it was hit.
	var hit := (Vector3.UP * 0.5 - away.normalized()).normalized()
	for i in 1 if chopped else 3:
		var out := hit.rotated(Vector3.UP, randf_range(-0.7, 0.7) if i > 0 else 0.0)
		splatter.wound(_body, _body.global_position + out * 0.31 * _size, out, 0.15 * _size)
	# The light in its eyes goes out.
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.12, 0.03, 0.03)
	for eye: MeshInstance3D in _head.get_children():
		eye.set_meta(&"no_look", true)
		eye.material_override = dark
	splatter.collapse(visual, [_body, _head] as Array[Node3D], Array(left, TYPE_OBJECT, &"Node3D", null), _size)


func _enter(next: State, time: float) -> void:
	state = next
	_time = time


## Head for the dwarf, but round posts and keep a little distance to other spiders.
func _steer(direction: Vector3) -> Vector3:
	var from := global_position + Vector3.UP * 0.3
	var ray := PhysicsRayQueryParameters3D.create(from, from + direction * 1.6, 4)
	if not finds_paths and not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		direction = direction.rotated(Vector3.UP, 1.2 * _side)
	for other: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		var gap := (global_position - other.global_position) * Vector3(1, 0, 1)
		if other != self and gap.length() < 1.2:
			direction += gap.normalized() * (1.2 - gap.length())
	return direction.normalized()


## Flat direction to the next bend on the way to the dwarf, looked up a few times a second.
func _way_to_prey(delta: float) -> Vector3:
	_way_age += delta
	var map := get_world_3d().navigation_map
	if _way_age > 0.4 and NavigationServer3D.map_get_iteration_id(map) > 0:
		_way_age = 0.0
		var feet := prey.global_position + Vector3.DOWN * Player.HALF_HEIGHT
		_way = NavigationServer3D.map_get_path(map, global_position, feet, true)
	while _way.size() > 1 and _flat_to(_way[0]).length() < 0.3:
		_way.remove_at(0)
	return _flat_to(_way[0]) if not _way.is_empty() else _flat_to(prey.global_position)


static func _flat_between(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _flat_to(point: Vector3) -> Vector3:
	return (point - global_position) * Vector3(1, 0, 1)


# --- Looks --------------------------------------------------------------------

func _build() -> void:
	_body = _blob(visual, Vector3(0, 0.38, 0.28), 0.34, BODY)
	var head := _blob(visual, Vector3(0, 0.34, -0.14), 0.22, BODY.lightened(0.08))
	_head = head
	for x: float in [-0.08, 0.08]:
		_blob(head, Vector3(x, 0.08, -0.18), 0.05, Color(1.0, 0.25, 0.1), true)
	for i in 8:
		var side := -1.0 if i < 4 else 1.0
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.12, 0.34, -0.26 + (i % 4) * 0.13)
		hip.rotation.y = -side * deg_to_rad(38.0 - (i % 4) * 26.0)
		visual.add_child(hip)
		_bone(hip, Vector3.ZERO, Vector3(side * 0.36, 0.28, 0))
		_bone(hip, Vector3(side * 0.36, 0.28, 0), Vector3(side * 0.66, -0.34, 0))
		hip.set_meta(&"side", side)
		_legs.append(hip)


func _animate(delta: float, speed: float) -> void:
	_gait += delta * (2.0 + speed * 5.0)
	for i in _legs.size():
		if _legs[i] == null:
			continue
		var side := -1.0 if i < 4 else 1.0
		var phase := _gait + (i % 2) * PI + (PI if i >= 4 else 0.0)
		var swing := minf(speed, 3.0) * 0.12
		_legs[i].rotation.y = -side * deg_to_rad(38.0 - (i % 4) * 26.0) + sin(phase) * swing
		_legs[i].rotation.z = side * maxf(cos(phase), 0.0) * swing
		if _tapping > 0.0 and i % 4 == 0:
			# The front pair drums, one foot after the other.
			_legs[i].rotation.z += side * maxf(sin(_age * 22.0 + (PI if i >= 4 else 0.0)), 0.0) * 0.45
	var yaw := atan2(-_heading.x, -_heading.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-10.0 * delta))
	var tilt := 0.75 if state in [State.REAR_UP, State.KNOCKED] else 0.0
	visual.rotation.x = lerpf(visual.rotation.x, tilt, 1.0 - exp(-14.0 * delta))
	visual.rotation.z = lerpf(visual.rotation.z, _head_tilt * _tapping, 1.0 - exp(-10.0 * delta))
	visual.position.y = visual.rotation.x * 0.35 * _size


func _blob(parent: Node3D, at: Vector3, radius: float, color: Color, glowing := false) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.8
	sphere.radial_segments = 7
	sphere.rings = 3
	return _part(parent, sphere, Transform3D(Basis.IDENTITY, at), color, glowing)


func _bone(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.055, 0.055, from.distance_to(to))
	_part(parent, box, Transform3D(Basis.looking_at(to - from, Vector3.BACK), (from + to) / 2.0), BODY.lightened(0.05))


func _part(parent: Node3D, mesh: Mesh, at: Transform3D, color: Color, glowing := false) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = glowing
	material.emission = color
	material.disable_fog = glowing # Eyes show in the dark before the rest does.
	material.emission_energy_multiplier = 2.0
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.transform = at
	parent.add_child(part)
	return part
