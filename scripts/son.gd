class_name Son
extends Node3D
## The boy. Rides on the dwarf's back until he is put down, or thrown across with a rope to
## build the far end of a zipline. Then he sits on the ground until his father picks him up.

## WAITING is sitting on the ground, HELD is lying on his father's hand.
enum State { CARRIED, FLYING, BUILDING, WAITING, HOPPING, HELD, LOWERING, FALLING,
		CRAWLING, AWAY, TUMBLING, PERCHED, TOSSED }

## Middle of the boy above the ground when he stands.
const FEET := 0.32
const HOP_TIME := 0.45
## The same when he sits.
const SIT := 0.21
const LOWER_TIME := 0.3
## His father's palm while it holds him up, beside the dwarf's own parts.
const PALM := Vector3(-0.52, 0.72, -0.1)
## How far below his feet the ground may be before he falls.
const LOST_GROUND := 0.35
const FALL_LIMIT := 40.0

const BoyTarget := preload("res://scripts/boy_target.gd")

@export var player: Player
## Metres per second through the air.
@export var throw_speed := 16.0
## How high the throw curves, as a share of its length.
@export_range(0.0, 0.6) var throw_arc := 0.22
@export var build_time := 1.8
## Seconds to get from the back up onto the hand.
@export var lift_time := 0.25

var state := State.CARRIED

var _line: Zipline
var _target: Node3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 0.0
var _length := 1.0
var _blows := 0
## 0 on the back, 1 on the hand.
var _lift := 0.0
var _teeter := 0.0
## What he sits on if that can move, and where on it.
var _seat_below: Node3D
var _place_on_it := Transform3D.IDENTITY
var _lowered_from := Transform3D.IDENTITY
var _lowered_to := Transform3D.IDENTITY
var _fall_speed := 0.0

@onready var _seat := get_parent() as Node3D
@onready var _rest := transform
## Where he is on his father, before his father moves his torso.
@onready var _pose := _rest


func _ready() -> void:
	add_to_group(&"usable")


func throw_to(line: Zipline) -> void:
	_line = line
	_from = global_position
	_to = line.boy_spot + Vector3.UP * FEET
	_length = clampf(_from.distance_to(_to) / throw_speed, 0.6, 3.0)
	_go(State.FLYING)
	_leave_father()
	Effects.play(player.get_parent(), _from, Effects.whee())


## Through the air to a place that takes him (boy_target.gd).
func toss_to(target: Node3D) -> void:
	_target = target
	_from = global_position
	_length = clampf(_from.distance_to(target.global_position) / throw_speed, 0.45, 1.2)
	_leave_father()
	_go(State.TOSSED)
	Effects.play(player.get_parent(), _from, Effects.whee(), 1.1)


func _toss() -> void:
	var t := minf(_time / _length, 1.0)
	var to := _target.global_position
	global_position = BoyTarget.path(_from, to, t)
	global_basis = Basis(Vector3.UP, atan2(_from.x - to.x, _from.z - to.z)) * Basis(Vector3.RIGHT, -TAU * 2.0 * t)
	if t >= 1.0:
		_go(State.AWAY) # Until whoever takes him says otherwise.
		_target.arrive.call(self)


## Hangs on to something that shakes, until it lets him fall.
func hang_in(thing: Node3D, at: Vector3) -> void:
	_go(State.PERCHED)
	reparent(thing)
	transform = Transform3D(Basis.IDENTITY, at)


func fall_from(at: Vector3) -> void:
	reparent(player.get_parent())
	global_position = at
	_face(player.global_position)
	_seat_below = null
	_fall_speed = 0.0
	_from = at
	_go(State.FALLING)


## In the air or building: worth watching.
func is_busy() -> bool:
	return state == State.FLYING or state == State.BUILDING


func _go(next: State) -> void:
	state = next
	_time = 0.0


func _process(delta: float) -> void:
	pointing_left -= delta
	_time += delta
	match state:
		State.FLYING: _fly()
		State.BUILDING: _build()
		State.WAITING: _wait()
		State.HOPPING: _hop()
		State.LOWERING: _lower()
		State.FALLING: _fall(delta)
		State.CRAWLING: _crawl()
		State.TUMBLING: _tumble_out()
		State.TOSSED: _toss()


## On his father he moves in step with the physics, like everything else there.
func _physics_process(delta: float) -> void:
	if state == State.WAITING:
		_check_ground()
	if state != State.CARRIED and state != State.HELD:
		return
	var goal := 1.0 if state == State.HELD else 0.0
	if _lift == 0.0 and goal == 0.0:
		return
	_lift = move_toward(_lift, goal, delta / lift_time)
	_teeter += delta * (9.0 if player.velocity.length() > 0.5 else 2.5)
	_pose = _rest.interpolate_with(_as_plank(), smoothstep(0.0, 1.0, _lift))
	transform = _pose


## Strapped to his father's back he turns with it. On the hand he doesn't.
func follow(torso: Transform3D) -> void:
	if state == State.CARRIED or state == State.HELD:
		transform = torso.interpolate_with(Transform3D.IDENTITY, smoothstep(0.0, 1.0, _lift)) * _pose


## Flat on his back across the palm, stiff as a board, feet towards his father's head.
func _as_plank() -> Transform3D:
	var sway := sin(_teeter) * (0.09 if player.velocity.length() > 0.5 else 0.035)
	var flat := Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN)
	return Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, sway) * flat, PALM + Vector3.UP * 0.12)


## 1 while he lies on the hand.
func lift() -> float:
	return _lift


func _fly() -> void:
	var t := minf(_time / _length, 1.0)
	var way := _to - _from
	global_position = _from + way * t + Vector3.UP * way.length() * throw_arc * 4.0 * t * (1.0 - t)
	# Two somersaults, feet down at the end.
	global_basis = Basis(Vector3.UP, atan2(-way.x, -way.z)) * Basis(Vector3.RIGHT, -TAU * 2.0 * t)
	_line.pull_rope_to(global_position)
	if t >= 1.0:
		_blows = 0
		_go(State.BUILDING)
		_face(_line.end_ground)
		_line.show_end(0.0)
		Effects.burst(player.get_parent(), _to + Vector3.DOWN * FEET, Vector3.UP, 14, 2.5, 0.05, Color(0.93, 0.95, 1.0), 0.6)


func _build() -> void:
	var t := minf(_time / build_time, 1.0)
	global_position = _to + Vector3.UP * absf(sin(t * PI * 4.0)) * 0.18
	_line.show_end(t)
	if t * 4.0 >= _blows + 1:
		_blows += 1
		Effects.play(player.get_parent(), _to, Effects.clang(), 1.2 + _blows * 0.12, 4.0)
	if t >= 1.0:
		_line.finish()
		player.notice.emit("The boy has tied off the zipline!")
		_line = null
		global_position = _to + Vector3.UP * (SIT - FEET)
		_face(player.global_position)
		_sit_on(null)


# --- Into narrow places ------------------------------------------------------------------

## Hops into a hole and is gone. From far away he is simply gone: how he gets there is his
## own business.
func crawl_into(hole: Vector3) -> void:
	if state == State.CARRIED or state == State.HELD:
		_leave_father()
	elif global_position.distance_to(hole) > 8.0:
		_seat_below = null
		hide()
		_go(State.AWAY)
		return
	_seat_below = null
	_from = global_position
	_to = hole
	_go(State.CRAWLING)


func _crawl() -> void:
	var t := minf(_time / 0.7, 1.0)
	global_position = _from.lerp(_to, t) + Vector3.UP * 4.0 * t * (1.0 - t)
	var way := _to - _from
	# Head first at the end.
	global_basis = Basis(Vector3.UP, atan2(-way.x, -way.z)) * Basis(Vector3.RIGHT, -PI / 2.0 * smoothstep(0.3, 0.9, t))
	if t >= 1.0:
		hide()
		_go(State.AWAY)


## Out of somewhere, fast, and down onto the ground at `to`.
func shoot_out(from: Vector3, to: Vector3) -> void:
	show()
	_from = from
	_to = to + Vector3.UP * SIT
	_length = 1.9
	global_position = from
	_go(State.TUMBLING)
	Effects.play(player.get_parent(), from, Effects.whee(), 0.9)


func _tumble_out() -> void:
	var t := minf(_time / _length, 1.0)
	var way := _to - _from
	global_position = _from + way * t + Vector3.UP * 26.0 * t * (1.0 - t)
	global_basis = Basis(Vector3.UP, atan2(-way.x, -way.z)) * Basis(Vector3.RIGHT, -TAU * 3.0 * t)
	if t >= 1.0:
		_face(player.global_position)
		_sit_on(null)
		Effects.burst(player.get_parent(), _to, Vector3.UP, 16, 3.0, 0.05, Color(0.8, 0.8, 0.86), 0.6)
		Effects.play(player.get_parent(), global_position, Effects.bonk(), 1.1)


# --- Put down and picked up ----------------------------------------------------------

## Up onto his father's hand.
func hold_up() -> void:
	_go(State.HELD)
	_teeter = 0.0
	Effects.play(player.get_parent(), global_position, Effects.swish(), 1.2)


## From the hand onto his father's back again.
func to_back() -> void:
	_go(State.CARRIED)


## From the hand to a place on the ground, where he sits looking at his father.
func put_down(at: Vector3, on: Node3D) -> void:
	_go(State.LOWERING)
	_leave_father()
	_lowered_from = global_transform.orthonormalized()
	var to := player.global_position - at
	_lowered_to = Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), at + Vector3.UP * SIT)
	_seat_below = on


func _leave_father() -> void:
	_lift = 0.0
	reparent(player.get_parent())
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _lower() -> void:
	var t := minf(_time / LOWER_TIME, 1.0)
	global_transform = _lowered_from.interpolate_with(_lowered_to, smoothstep(0.0, 1.0, t))
	if t >= 1.0:
		_sit_on(_seat_below)
		Effects.play(player.get_parent(), global_position, Effects.bonk(), 1.5, -8.0)


func _sit_on(thing: Node3D) -> void:
	_go(State.WAITING)
	_seat_below = thing if thing is AnimatableBody3D else null
	if _seat_below:
		_place_on_it = _seat_below.global_transform.affine_inverse() * global_transform


## He just sits there, and rides along on lifts and bridges.
func _wait() -> void:
	if is_instance_valid(_seat_below):
		var at := _seat_below.get_global_transform_interpolated() * _place_on_it
		global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)


## Rock can break away under him, and a drawbridge can go up.
func _check_ground() -> void:
	if _ground_below(SIT + LOST_GROUND).is_empty():
		_go(State.FALLING)
		_seat_below = null
		_fall_speed = 0.0
		_from = global_position


func _ground_below(depth: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * depth,
			player.collision_mask & ~Cargo.LOOSE, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _fall(delta: float) -> void:
	_fall_speed += player.gravity * delta
	var hit := _ground_below(SIT + _fall_speed * delta)
	if not hit.is_empty() and hit.normal.y >= Player.WALKABLE_Y:
		global_position = hit.position + Vector3.UP * SIT
		_sit_on(hit.collider as Node3D)
		Effects.play(player.get_parent(), global_position, Effects.bonk(), 1.3)
		return
	if not hit.is_empty():
		global_position += (hit.normal as Vector3) * Vector3(1, 0, 1) * 3.0 * delta # Slides off steep rock.
	global_position += Vector3.DOWN * _fall_speed * delta
	if _from.y - global_position.y > FALL_LIMIT and player.back_load:
		sit_at(player.last_safe.origin + Vector3.DOWN * (Player.HALF_HEIGHT - 0.02))
	elif _from.y - global_position.y > FALL_LIMIT:
		_climb_on() # Nobody can pick him up down there.
		player.notice.emit("The boy has climbed back up. Best not to ask how.")


func offer(hands: Hands) -> String:
	if state != State.WAITING or hands.are_full():
		return ""
	return "Your back is full" if hands.player.back_load else "E: pick up the boy"


func use(hands: Hands) -> void:
	if hands.player.back_load:
		hands.player.notice.emit("Your back is full. Q puts it down")
		return
	hop_on()


## Onto his father's back.
func hop_on() -> void:
	_from = global_position
	_seat_below = null
	_go(State.HOPPING)


func spot() -> Vector3:
	return global_position


func _hop() -> void:
	var t := minf(_time / HOP_TIME, 1.0)
	var seat := (_seat.get_global_transform_interpolated() * _rest).origin
	global_position = _from.lerp(seat, t) + Vector3.UP * 2.0 * t * (1.0 - t)
	if t >= 1.0:
		_climb_on()
		Effects.play(player.get_parent(), player.global_position, Effects.click())


## Into a seat made for him, which may move. He stays until somebody takes him.
func perch(seat: Node3D) -> void:
	if state == State.CARRIED or state == State.HELD:
		_leave_father()
	_seat_below = null
	_go(State.PERCHED)
	reparent(seat)
	var hop := create_tween()
	hop.tween_property(self, "transform", Transform3D(Basis.IDENTITY, Vector3.UP * SIT), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Effects.play(player.get_parent(), global_position, Effects.click(), 1.3)


func leave_perch() -> void:
	reparent(player.get_parent())
	hop_on()


## Where his arm is stretched out, and for how much longer.
var pointed := Vector3.ZERO
var pointing_left := 0.0


## Shows his father where to go.
func point_at(at: Vector3, seconds: float) -> void:
	pointed = at
	pointing_left = seconds


## At once, wherever he was: sitting on the ground, with his eyes on his father.
func sit_at(ground: Vector3) -> void:
	if state == State.CARRIED or state == State.HELD:
		_leave_father()
	elif state == State.PERCHED:
		reparent(player.get_parent())
	global_position = ground + Vector3.UP * SIT
	_face(player.global_position)
	_sit_on(null)


func _climb_on() -> void:
	_go(State.CARRIED)
	_line = null
	_lift = 0.0
	reparent(_seat)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_pose = _rest
	transform = _rest
	reset_physics_interpolation()


func _face(point: Vector3) -> void:
	var to := point - global_position
	global_basis = Basis(Vector3.UP, atan2(-to.x, -to.z)) if Vector2(to.x, to.z).length() > 0.1 else Basis.IDENTITY
