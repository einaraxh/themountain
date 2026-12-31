class_name Goat
extends Node3D
## A mountain goat that lives on the boulders of a wall. It stands on one, or leaps to
## another that it can reach, and is never anywhere else. If the dwarf hangs in the way of
## one of its leaps, it goes at once, straight through him. It starts on the boulder
## closest to where it is placed.

enum State { STANDING, CROUCHING, LEAPING, EATING }

@export_group("Leaping")
## How far the next boulder can be, in metres.
@export var leap_reach := 6.5
## In metres per second.
@export var leap_speed := 8.5
## How high it goes above the straight line, as a share of the distance.
@export var leap_height := 0.16
## How far it keeps from the wall on the way, on top of where it stands.
@export var leap_out := 0.5

@export_group("Attitude")
## Closer than this to the line between two boulders, in metres, the dwarf is in the way.
@export var in_the_way := 0.9
## From this close to such a line it stares at him.
@export var stare := 2.4
## Seconds it always rests after a leap, whoever is in the way.
@export var rest := 2.0
## Left alone, it goes somewhere else after this many seconds.
@export var wander_from := 3.0
@export var wander_to := 8.0

@export_group("Bait")
## Seconds it eats. It leaves the dwarf alone meanwhile.
@export var eating_time := 12.0

@export_group("Hitting him")
## How close the middle of the goat has to come to his, in metres.
@export var hit_reach := 0.9
## How fast he is thrown along with the leap, and out from the wall.
@export var push_along := 2.0
@export var push_out := 1.8

## Seconds of crouching before a leap: on its own, and when he is in the way.
const CROUCH := 0.45
const QUICK_CROUCH := 0.1
## How far to the side of a boulder and below its top he is out of harm's way.
const SHELTER := Vector2(0.9, 2.0)
const MIDDLE := Vector3.UP * 0.55

var state := State.STANDING
var on: Boulder
var target: Boulder

var _player: Player
var _clock := 0.0
var _wait := 3.0
var _charging := false
var _has_hit := false
## Which way along the wall it faces: 1 or -1.
var _side := 1.0
var _turn := 0.0
var _from := Vector3.ZERO
## Where on the way he is, and how far that is from the plain leap.
var _bend_at := 0.5
var _bend := Vector3.ZERO
var _share := 0.0
var _length := 1.0
var _pose_crouch := 0.0
var _look_turn := 0.0
var _look_goal := 0.0
var _look_wait := 0.0
var _bait: ThrownBait
var _crumbs := 0.0
## Where it can go from each boulder that it has been on.
var _ways := {}

@onready var _figure: Node3D = $Figure
@onready var _neck: Node3D = $Figure/Neck
@onready var _front: Array[Node3D] = [$Figure/FrontLeft, $Figure/FrontRight]
@onready var _back: Array[Node3D] = [$Figure/BackLeft, $Figure/BackRight]


func mob_state_name() -> String:
	return State.find_key(state).capitalize()


func _ready() -> void:
	add_to_group(&"figures")
	add_to_group(&"goats")
	# Rays need a moment to find the rock.
	set_physics_process(false)
	for i in 4:
		await get_tree().physics_frame
	_player = get_tree().get_first_node_in_group(&"player")
	var nearest := INF
	for rock: Boulder in get_tree().get_nodes_in_group(&"boulders"):
		if rock.top().distance_to(global_position) < nearest:
			nearest = rock.top().distance_to(global_position)
			on = rock
	if on:
		global_position = on.top()
		reset_physics_interpolation()
		set_physics_process(true)


func _physics_process(delta: float) -> void:
	_clock += delta
	match state:
		State.STANDING: _stand()
		State.CROUCHING:
			if _clock >= (QUICK_CROUCH if _charging else CROUCH):
				_take_off()
		State.LEAPING: _leap(delta)
		State.EATING: _eat(delta)
	_move_body(delta)


# --- Deciding ------------------------------------------------------------------------

func _stand() -> void:
	var bait_here := _bait_on(on)
	if bait_here and _clock > 0.35:
		_bait = bait_here
		_side = _bait.side
		state = State.EATING
		_clock = 0.0
		return
	if _clock < rest:
		return
	# Nothing else matters once it has smelled food.
	var food := _way_to_bait()
	if food:
		_go(food, false)
		return
	var way := _way_through_him()
	if way:
		_go(way, true)
	elif _clock > _wait:
		var ways := ways_from(on)
		if not ways.is_empty():
			_go(ways.pick_random(), false)
		_wait = _clock + 1.0


func _bait_on(rock: Boulder) -> ThrownBait:
	for bait: ThrownBait in get_tree().get_nodes_in_group(&"baits"):
		if bait.on == rock and not bait.is_queued_for_deletion():
			return bait
	return null


## The next boulder on the shortest way to the closest bait. Null if it cannot get to any.
func _way_to_bait() -> Boulder:
	if get_tree().get_nodes_in_group(&"baits").is_empty():
		return null
	var first := {on: null}
	var ahead: Array[Boulder] = [on]
	while not ahead.is_empty():
		var rock: Boulder = ahead.pop_front()
		if rock != on and _bait_on(rock):
			return first[rock]
		for next in ways_from(rock):
			if not first.has(next):
				first[next] = next if rock == on else first[rock]
				ahead.append(next)
	return null


func _eat(delta: float) -> void:
	_crumbs -= delta
	if is_instance_valid(_bait) and _clock < eating_time:
		_bait.show_left(1.0 - _clock / eating_time)
		if _crumbs <= 0.0:
			_crumbs = randf_range(0.5, 1.1)
			Effects.burst(get_parent() as Node3D, _bait.global_position + Vector3.UP * 0.12, Vector3.UP, 4, 1.2, 0.025, BaitBundle.STRAW, 0.5)
			Effects.play(get_parent() as Node3D, _bait.global_position, Effects.click(), 0.35, -6.0)
		return
	if is_instance_valid(_bait):
		_bait.queue_free()
	_bait = null
	state = State.STANDING
	_clock = 0.0
	_wait = randf_range(wander_from, wander_to)


## Every boulder it can leap to from this one with nothing in between.
func ways_from(rock: Boulder) -> Array[Boulder]:
	if not _ways.has(rock):
		var found: Array[Boulder] = []
		for other: Boulder in get_tree().get_nodes_in_group(&"boulders"):
			if other != rock and other.top().distance_to(rock.top()) <= leap_reach and _is_clear(rock, other):
				found.append(other)
		_ways[rock] = found
	return _ways[rock]


func _is_clear(a: Boulder, b: Boulder) -> bool:
	var space := get_world_3d().direct_space_state
	var before := _on_the_way(a, b, 0.0) + MIDDLE
	for i in range(1, 13):
		var next := _on_the_way(a, b, i / 12.0) + MIDDLE
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(before, next, 1, [_player.get_rid()])).is_empty():
			return false
		before = next
	return true


## The plain leap from one boulder to another.
func _on_the_way(a: Boulder, b: Boulder, share: float) -> Vector3:
	var from := a.top()
	var to := b.top()
	var arc := 4.0 * share * (1.0 - share)
	var out := (a.global_basis.z + b.global_basis.z).normalized()
	return from.lerp(to, share) + (Vector3.UP * from.distance_to(to) * leap_height + out * leap_out) * arc


func _is_climbing() -> bool:
	return _player.state in [Player.State.CLIMB, Player.State.SCRIPTED] and _player.is_on_wall_side()


## Right under a boulder he is safe: the goat leaps outwards over him.
func _is_sheltered_by(rock: Boulder) -> bool:
	var to := _player.global_position - rock.top()
	return to.y < 0.0 and to.y > -SHELTER.y and absf(to.dot(rock.global_basis.x)) < SHELTER.x


## How far he is from the leap to another boulder, seen from the front of the wall, and
## where along it that is.
func _distance_to_him(way: Boulder) -> Vector2:
	var best := Vector2(INF, 0.5)
	var out := (on.global_basis.z + way.global_basis.z).normalized()
	for i in range(1, 16):
		var share := i / 16.0
		var away := (_player.global_position - _on_the_way(on, way, share) - MIDDLE).slide(out).length()
		if away < best.x:
			best = Vector2(away, share)
	return best


## The boulder on the other side of him, if he hangs in the way of a leap.
func _way_through_him() -> Boulder:
	if not _is_climbing():
		return null
	var best: Boulder = null
	var nearest := in_the_way
	if _is_sheltered_by(on):
		return null
	for way in ways_from(on):
		if _is_sheltered_by(way):
			continue
		var away := _distance_to_him(way).x
		if away < nearest:
			nearest = away
			best = way
	return best


func _go(way: Boulder, charging: bool) -> void:
	target = way
	_charging = charging
	_side = 1.0 if (way.top() - on.top()).dot(on.global_basis.x) > 0.0 else -1.0
	state = State.CROUCHING
	_clock = 0.0


# --- Leaping -------------------------------------------------------------------------

func _take_off() -> void:
	state = State.LEAPING
	_clock = 0.0
	_share = 0.0
	_has_hit = false
	_length = on.top().distance_to(target.top())
	_bend = Vector3.ZERO
	if _charging:
		# Aimed at where he hangs now, so he can still get out of the way.
		_bend_at = clampf(_distance_to_him(target).y, 0.2, 0.8)
		_bend = (_player.global_position - _on_the_way(on, target, _bend_at) - MIDDLE).limit_length(in_the_way + 0.3)
	_kick_up_stones(on)


func _leap(delta: float) -> void:
	var before := global_position
	_share = minf(_share + leap_speed * delta / _length, 1.0)
	var bump := sin(PI * pow(_share, log(0.5) / log(_bend_at))) if _bend != Vector3.ZERO and _share < 1.0 else 0.0
	global_position = _on_the_way(on, target, _share) + _bend * bump
	if not _has_hit and _is_hitting():
		_has_hit = true
		var way := (global_position - before).normalized()
		_player.knock_loose(way * push_along + on.global_basis.z * push_out)
	if _share >= 1.0:
		on = target
		target = null
		state = State.STANDING
		_clock = 0.0
		_wait = randf_range(wander_from, wander_to)
		var food := _bait_on(on)
		_side = food.side if food else _side if randf() < 0.5 else -_side
		_kick_up_stones(on)


func _is_hitting() -> bool:
	if _is_sheltered_by(on) or _is_sheltered_by(target):
		return false
	return (_is_climbing() or _player.state == Player.State.AIR) and _player.global_position.distance_to(global_position + MIDDLE) < hit_reach


func _kick_up_stones(rock: Boulder) -> void:
	var stage := get_parent() as Node3D
	Effects.play(stage, rock.top(), Effects.click(), 0.55, 2.0)
	Effects.burst(stage, rock.top(), rock.global_basis.z + Vector3.UP * 0.4, 7, 2.2, 0.03, FacetBuilder.ROCK, 0.9)


# --- Moving its body -----------------------------------------------------------------

## It always stands with its side to the wall. The leap tilts it, the legs fold and reach.
func _move_body(delta: float) -> void:
	var rock := target if state == State.LEAPING and _share > 0.5 else on
	var out := rock.global_basis.z
	var along := rock.global_basis.x * _side
	var leaping := state == State.LEAPING
	var goal_turn := atan2(-along.x, -along.z)
	_turn = lerp_angle(_turn, goal_turn, 1.0 - exp(-(25.0 if _charging or leaping else 7.0) * delta))
	var tilt := 0.0
	var crouch := 0.0
	var reach := Vector2.ZERO # Front and back legs, forwards.
	var fold := Vector2.ZERO
	var nod := 0.0
	if leaping:
		var way := _on_the_way(on, target, minf(_share + 0.05, 1.0)) - _on_the_way(on, target, minf(_share + 0.05, 1.0) - 0.05)
		tilt = clampf(atan2(way.y, way.slide(Vector3.UP).length()), -0.8, 0.9) * smoothstep(0.0, 0.15, _share) * smoothstep(1.0, 0.8, _share)
		reach = Vector2(lerpf(0.9, 1.1, _share), lerpf(-1.15, 0.7, smoothstep(0.35, 1.0, _share)))
		fold = Vector2(lerpf(-1.5, 0.0, smoothstep(0.1, 0.8, _share)), lerpf(0.1, -0.7, sin(PI * _share)))
		reach *= smoothstep(1.0, 0.85, _share)
		nod = -0.75 if _charging else 0.1
	elif state == State.CROUCHING:
		crouch = 1.0
		nod = -0.5 if _charging else -0.15
	elif state == State.EATING:
		crouch = 0.75
		nod = -1.75 + sin(_clock * 9.0) * 0.12
	elif _clock < 0.22:
		crouch = sin(PI * _clock / 0.22) * 0.9 # Taking the landing.
	_pose_crouch = lerpf(_pose_crouch, crouch, 1.0 - exp(-22.0 * delta))
	var bent := _pose_crouch * 0.85
	basis = Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, tilt)
	_figure.position = Vector3.DOWN * 0.5 * (1.0 - cos(bent))
	var ease_in := 1.0 - exp(-18.0 * delta)
	for leg in _front:
		leg.rotation.x = lerpf(leg.rotation.x, reach.x - bent, ease_in)
		(leg.get_node(^"Shin") as Node3D).rotation.x = lerpf((leg.get_node(^"Shin") as Node3D).rotation.x, fold.x + bent * 2.0, ease_in)
	for leg in _back:
		leg.rotation.x = lerpf(leg.rotation.x, reach.y + bent, ease_in)
		(leg.get_node(^"Shin") as Node3D).rotation.x = lerpf((leg.get_node(^"Shin") as Node3D).rotation.x, fold.y - bent * 2.0, ease_in)
	_move_head(delta, out, nod)


## Looks around now and then, but keeps its eyes on him once he is close to its way.
func _move_head(delta: float, out: Vector3, nod: float) -> void:
	_look_wait -= delta
	if is_staring():
		var to := _player.global_position - _neck.global_position
		if absf(to.dot(on.global_basis.x)) > 0.5:
			_side = signf(to.dot(on.global_basis.x))
		_look_goal = wrapf(atan2(-to.x, -to.z) - _turn, -PI, PI)
		_look_goal = clampf(_look_goal, -1.5, 1.5)
		nod += clampf(atan2(to.y, to.slide(Vector3.UP).length()) * 0.6, -0.7, 0.7)
	elif _look_wait <= 0.0:
		_look_wait = randf_range(0.8, 3.0)
		# Mostly out over the valley.
		var outwards := wrapf(atan2(-out.x, -out.z) - _turn, -PI, PI)
		_look_goal = clampf(outwards * randf_range(-0.2, 0.9), -1.2, 1.2)
	if state != State.STANDING:
		_look_goal = 0.0
	_look_turn = lerpf(_look_turn, _look_goal, 1.0 - exp(-9.0 * delta))
	_neck.rotation = Vector3(lerpf(_neck.rotation.x, nod, 1.0 - exp(-14.0 * delta)), _look_turn, 0.0)


func is_staring() -> bool:
	return state == State.STANDING and _is_climbing() and ways_from(on).any(func(way: Boulder) -> bool: return _distance_to_him(way).x < stare)
