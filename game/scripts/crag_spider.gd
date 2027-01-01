class_name CragSpider
extends CharacterBody3D
## A cautious spider that walks directly on rock, including walls and ledges.
## The bite lands immediately. The leap commits to its takeoff direction.

signal died

enum State { WATCH, CREEP, WINDUP, LEAP, RECOVER }

const WORLD := 1 | 4 | 8
const BODY_HEIGHT := 0.35
const SURFACE_GAP := 0.025
const GRAVITY := 18.0
const BITE_POSE := 0.15
const MODEL := preload("res://scripts/crag_spider_model.gd")

@export var full_health := 3
@export var notice_range := 14.0
@export var creep_speed := 2.15
@export var bite_reach := 1.15
@export var bite_damage := 9.0
@export var leap_reach := 3.25
@export var leap_damage := 16.0
@export var windup_time := 0.58

var prey: Player
var health := 3

var _state := State.WATCH
var _left := 0.5
var _attached := false
var _normal := Vector3.UP
var _forward := Vector3.FORWARD
var _takeoff := Vector3.ZERO
var _bite_left := 0.0
var _since_hit := INF
var _stride_speed := 0.0
var _leap_hit := false
var _can_leap := true
var _spawn_y := 0.0

@onready var _pose: Node3D = $Pose
@onready var _model: MODEL = $Pose/Model


func mob_state_name() -> String:
	return "Bite" if _bite_left > 0.0 else State.find_key(_state).capitalize()


func is_pressuring_melee(target: Player) -> bool:
	return prey == target and health > 0 and (_state in [State.WINDUP, State.LEAP] or _bite_left > 0.0)


func _ready() -> void:
	health = full_health
	_spawn_y = global_position.y
	if not is_instance_valid(prey):
		prey = get_tree().get_first_node_in_group(&"player") as Player
	if is_instance_valid(prey):
		add_collision_exception_with(prey)
	_pose.top_level = true
	_pose.global_position = _center()
	_left = randf_range(0.35, 0.8)


## The spawn menu can place it directly on any surface the crosshair hits.
func start_on_surface(at: Vector3, normal: Vector3) -> void:
	_grip(at, normal, _forward)
	_pose.global_transform = Transform3D(global_basis, _center())
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_left -= delta
	_since_hit += delta
	_bite_left = maxf(_bite_left - delta, 0.0)
	_stride_speed = 0.0
	if _attached:
		_hunt(delta)
	else:
		_in_air(delta)
	if global_position.y < _spawn_y - 60.0:
		_die()
		return
	var face := global_basis
	var weight := 1.0 - exp(-22.0 * delta)
	_pose.global_transform = Transform3D(_pose.global_basis.slerp(face, weight).orthonormalized(), _center())
	var coil := 1.0 - clampf(_left / windup_time, 0.0, 1.0) if _state == State.WINDUP else 0.0
	var bite := _bite_left / BITE_POSE
	_model.pose(delta, _stride_speed, coil, bite, 0.9 if _state == State.LEAP else 0.0)


func _hunt(delta: float) -> void:
	if not _has_prey():
		_state = State.WATCH
		_left = 0.35
		return

	var to := prey.global_position - _center()
	var distance := to.length()
	var sees := _ray(_center(), prey.global_position).is_empty()
	var leap_clear := to.dot(_normal) > 0.6 if _normal.y < 0.6 else absf(to.y) < 0.85
	var along := (prey.global_position - global_position).slide(_normal)
	if along.length() < 0.16 and _normal.y < 0.55:
		along = Vector3.DOWN.slide(_normal)
	along = along.normalized()

	match _state:
		State.RECOVER:
			if _left <= 0.0:
				_wait(0.20, 0.48)
		State.WATCH:
			_face(along, delta)
			if distance <= bite_reach and sees and prey.can_be_hit(Player.Hit.LIGHT):
				_bite()
			elif _left <= 0.0:
				_state = State.CREEP
				_left = randf_range(0.8, 1.5)
		State.CREEP:
			_face(along, delta)
			if distance <= bite_reach and sees and prey.can_be_hit(Player.Hit.LIGHT):
				_bite()
			elif _can_leap and sees and leap_clear and distance >= bite_reach + 0.22 and distance < leap_reach:
				_takeoff = to
				_state = State.WINDUP
				_left = windup_time
			elif _left <= 0.0:
				_can_leap = true
				_wait(0.35, 0.8)
			elif along != Vector3.ZERO:
				_crawl(along, delta)
		State.WINDUP:
			if _left > windup_time * 0.45 and sees:
				_takeoff = to
				_face(along, delta)
			if _left <= 0.0:
				_leap()


func _has_prey() -> bool:
	return is_instance_valid(prey) and prey.can_process() and prey.health > 0.0 and prey.state != Player.State.FLY 		and prey.global_position.distance_squared_to(global_position) <= notice_range * notice_range


func _wait(least: float, most: float) -> void:
	_state = State.WATCH
	_left = randf_range(least, most)


func _face(along: Vector3, delta: float) -> void:
	if along == Vector3.ZERO:
		return
	var target := Basis.looking_at(along, _normal)
	global_basis = global_basis.slerp(target, 1.0 - exp(-12.0 * delta)).orthonormalized()
	_forward = -global_basis.z


func _crawl(along: Vector3, delta: float) -> void:
	var step := along * creep_speed * delta
	var at := global_position
	var ahead := at + _normal * (BODY_HEIGHT + 0.06)
	var wall := _ray(ahead, ahead + step + along * 0.37)
	if not wall.is_empty() and _normal.dot(wall.normal) < 0.7:
		_grip(wall.position, wall.normal, _normal)
		return

	var next := at + step
	var under := _ray(next + _normal * 0.36, next - _normal * 0.28)
	if not under.is_empty():
		_grip(under.position, under.normal, _forward)
		_stride_speed = creep_speed
		return

	# Reach around a convex lip before dropping. This also takes the spider from a
	# cliff face onto the top when the chase passes over an edge.
	var around := next + along * 0.34 - _normal * 0.33
	var edge := _ray(around, around - along * 0.72)
	if not edge.is_empty() and edge.normal.dot(along) > 0.55:
		_grip(edge.position, edge.normal, -_normal)
		_stride_speed = creep_speed
	elif _normal.y < 0.65:
		_leave_surface(step / delta)
		_state = State.RECOVER
		_left = 0.2


func _grip(at: Vector3, normal: Vector3, forward: Vector3) -> void:
	var along := forward.slide(normal).normalized()
	if along.length_squared() < 0.1:
		along = (Vector3.UP if absf(normal.y) < 0.9 else Vector3.FORWARD).slide(normal).normalized()
	_attached = true
	_normal = normal
	_forward = along
	global_transform = Transform3D(Basis.looking_at(along, normal), at + normal * SURFACE_GAP)
	velocity = Vector3.ZERO


func _center() -> Vector3:
	return global_position + _normal * BODY_HEIGHT


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var excluded: Array[RID] = [get_rid()]
	if is_instance_valid(prey):
		excluded.append(prey.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD, excluded))


func _bite() -> void:
	var along := (prey.global_position - _center()).slide(_normal).normalized()
	if along != Vector3.ZERO:
		_grip(global_position - _normal * SURFACE_GAP, _normal, along)
	prey.take_bite(_center(), bite_damage, Player.Hit.LIGHT)
	Effects.play(get_parent() as Node3D, _center(), Effects.crack(), 1.6, -7.0)
	_bite_left = BITE_POSE
	_state = State.RECOVER
	_left = 0.85


func _leap() -> void:
	var along := _takeoff
	if _normal.y >= 0.6:
		along.y = 0.0
		along = along.normalized() * clampf(_takeoff.length() * 2.7, 4.0, 7.8) + Vector3.UP * 4.0
	else:
		along = along.normalized() * 5.8 + _normal * 2.0 + Vector3.UP * 1.8
	_leave_surface(along)
	_state = State.LEAP
	_left = 0.54
	_leap_hit = false
	_can_leap = false
	Effects.play(get_parent() as Node3D, _center(), Effects.crack(), 0.9, -9.0)


func _leave_surface(motion: Vector3) -> void:
	var center := _center()
	var horizontal := motion * Vector3(1, 0, 1)
	if horizontal.length_squared() > 0.1:
		_forward = horizontal.normalized()
	else:
		_forward = _forward.slide(Vector3.UP).normalized()
		if _forward == Vector3.ZERO:
			_forward = Vector3.FORWARD
	_normal = Vector3.UP
	_attached = false
	global_transform = Transform3D(Basis.looking_at(_forward, _normal), center - _normal * BODY_HEIGHT)
	velocity = motion


func _in_air(delta: float) -> void:
	var before := _center()
	velocity.y -= GRAVITY * delta
	var hit := move_and_collide(velocity * delta)
	if _state == State.LEAP and not _leap_hit and _left > 0.0 and _has_prey():
		# Test the whole step so even a fast pounce can only hit once.
		var closest := Geometry3D.get_closest_point_to_segment(prey.global_position, before, _center())
		if closest.distance_to(prey.global_position) < 0.84 and _ray(closest, prey.global_position).is_empty():
			_leap_hit = true
			prey.take_bite(closest, leap_damage, Player.Hit.HEAVY)
	if hit == null:
		return
	var normal := hit.get_normal()
	if normal.y >= 0.15 or (_state == State.LEAP and normal.y >= -0.5 and _left < 0.45):
		_grip(hit.get_position(), normal, _forward)
		_state = State.RECOVER
		_left = 0.95
	else:
		velocity = velocity.slide(normal)


func take_hit(from: Vector3, damage: int, knockback: float, _swing := 0.0, _kind := Splatter.Kind.CHOP) -> void:
	if health <= 0:
		return
	health -= damage
	_since_hit = 0.0
	if health <= 0:
		_die()
		return
	var away := (_center() - from).slide(Vector3.UP).normalized()
	_leave_surface(away * minf(knockback * 0.45, 4.0) + _normal * 2.1 + Vector3.UP * 1.3)
	_state = State.RECOVER
	_left = 0.6
	Effects.burst(get_parent() as Node3D, _center(), away, 9, 2.5, 0.037, Color("#775546"), 0.4)


func take_blast(_from: Vector3, _kind := Splatter.Kind.SHOT, _swing := 0.0) -> void:
	if health > 0:
		_die()


func can_be_finished() -> bool:
	return health > 0 and health * 2 <= full_health and _attached and _normal.y > 0.7


func since_hit() -> float:
	return _since_hit


func finish(_from: Vector3, _away: Vector3) -> void:
	if health > 0:
		_die()


func _die() -> void:
	health = 0
	remove_from_group(&"enemies")
	Effects.burst(get_parent() as Node3D, _center(), _normal, 18, 3.2, 0.06, Color("#5d474a"), 0.65)
	Effects.play(get_parent() as Node3D, _center(), Effects.bonk(), 1.4, -5.0)
	died.emit()
	queue_free()
