class_name Shotgun
extends Gun
## One shot, one enemy. It keeps picking the enemy nearest the middle of the screen
## and always hits it. The dwarf turns to it, the camera does not.
## The dwarf holds it in both hands: dwarf_walk.gd puts them where right_hand() and
## left_hand() say.

## Full width of the arc it locks on within, round the middle of the view, in degrees.
@export_range(2.0, 180.0) var lock_angle := 60.0
## Another enemy has to be this many degrees closer before the pick changes.
@export var stickiness := 2.0
## Pellets in a shot and the full width of their cone in degrees. Only for show: the
## marked enemy takes the damage.
@export_range(1, 30) var pellets := 3
@export_range(0.0, 45.0) var pellet_cone := 3.5

@export_group("Holding it")
## Where the gun is, and how it is turned in degrees (up, to the left, tilted), while he
## carries it flat across his stomach, barrel to his left.
@export var carry_at := Vector3(0.25, -0.13, -0.47)
@export var carry_turn := Vector3(33.0, 80.0, 0.0)
## The same while he aims.
@export var aim_at := Vector3(0.29, 0.03, -0.24)
@export var aim_turn := Vector3(0.0, 10.0, 0.0)
## The same when he has pulled it back to his chest to load or pump it.
@export var chest_at := Vector3(0.25, -0.07, -0.47)
@export var chest_turn := Vector3(38.0, 78.0, 0.0)
## Seconds to snap it to his chest, and out again.
@export var snap_time := 0.13
## How far, in degrees, his body turns to bring the left shoulder forwards.
@export var carry_twist := 0.0
@export var chest_twist := 0.0
@export var aim_twist := 34.0

## Where the double barrel hinges, and how far it opens for loading.
const HINGE := Vector3(0, 0.0, -0.2)
const OPEN := 0.95

## The enemy he turns to. Unlike the target it stays while he pumps, so that he doesn't
## swing back and forth between shots.
var _watched: Node3D = null
## 0 carried, 1 aimed.
var _up := 0.0
## 0 out where he carries or aims it, 1 at his chest.
var _chest := 0.0
## How far the double barrel is open, 0 to 1.
var _open := 0.0
var _jolt := 0.0

@onready var _barrels: Array[Node] = find_children("Barrel*", "Node3D", false)
@onready var _barrel_rests: Array = _barrels.map(func(barrel: Node3D) -> Transform3D: return barrel.transform)


func set_equipped(value: bool) -> void:
	super(value)
	target = null
	_watched = null


func _physics_process(delta: float) -> void:
	super(delta)
	_watched = _pick() if equipped and can_shoot() else null
	target = _watched
	if equipped:
		_move(delta)


## Everything moves together with the hands, in _physics_process.
func _process(_delta: float) -> void:
	pass


func aim_direction() -> Vector3:
	# It may have died since the last look.
	if is_instance_valid(_watched) and not _watched.is_queued_for_deletion():
		var to := (_watched.global_position - player.global_position) * Vector3(1, 0, 1)
		if to.length() > 0.3:
			return to.normalized()
	return super()


## Whatever he was doing with the gun, it is up at once.
func _take_aim() -> void:
	target = _pick() # The one marked a moment ago may just have moved behind a post.
	_watched = target
	super()
	_up = 1.0
	_chest = 0.0
	_open = 0.0
	_hold(0.0)


func _move(delta: float) -> void:
	_raise(delta)
	var loading := _reload_left > 0.0
	# Out again just before it is ready, with the barrels snapping shut on the way.
	var at_chest := loading and loaded() < 0.92
	_chest = move_toward(_chest, 1.0 if at_chest else 0.0, delta / snap_time)
	var open := loading and loaded() > 0.1 and loaded() < 0.86
	if open and _open == 0.0:
		Effects.play(player.get_parent(), global_position, Effects.click(), 0.55, -3.0)
	var was := _open
	_open = move_toward(_open, 1.0 if open else 0.0, delta / 0.09)
	# He throws the barrels open and shut with the whole gun.
	_jolt = move_toward(_jolt, 1.0 if _open != was else 0.0, delta / 0.07)
	_hold(_jolt)
	var tilt := Transform3D(Basis.IDENTITY, HINGE) * Transform3D(Basis(Vector3.RIGHT, -OPEN * _open), -HINGE)
	for i in _barrels.size():
		(_barrels[i] as Node3D).transform = tilt * (_barrel_rests[i] as Transform3D)


## Between carrying and aiming.
func _raise(delta: float) -> void:
	_up = move_toward(_up, 1.0 if player.aiming else 0.0, delta / raise_time if raise_time > 0.0 else 1.0)


## Puts the gun where he carries, aims or loads it. `jolt` is how hard he works it, 0 to 1.
func _hold(jolt: float) -> void:
	if not in_both_hands():
		transform = _rest * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3.ZERO)
		return
	var share := smoothstep(0.0, 1.0, _up)
	var out := _turned(carry_turn).slerp(_turned(aim_turn), share)
	var chest := smoothstep(0.0, 1.0, _chest)
	transform = Transform3D(Basis(out.slerp(_turned(chest_turn), chest)), carry_at.lerp(aim_at, share).lerp(chest_at, chest))
	# Kick up when fired. When he works it, it jumps up and towards him.
	var kick := maxf(1.0 - _since_shot / 0.24, 0.0)
	transform *= Transform3D(Basis(Vector3.RIGHT, kick * 0.4 + jolt * 0.22), Vector3(0, 0, kick * 0.12))
	position += Vector3(0, 0.07, 0.03) * jolt


## Takes it along with his torso. The hands stay on it, so the arms do not move.
func follow(torso: Transform3D) -> void:
	transform = torso * transform


## 1 while he just carries it, 0 when he aims or loads it.
func at_ease() -> float:
	return (1.0 - _up) * (1.0 - _chest)


func _turned(degrees: Vector3) -> Quaternion:
	return Quaternion.from_euler(degrees * PI / 180.0)


## On the wall and at work he has no hands free for it.
func in_both_hands() -> bool:
	return visible and not player.flailing and player.state in [Player.State.GROUND, Player.State.AIR, Player.State.ZIP]


## Middle of each hand, beside the dwarf's own parts.
func right_hand() -> Vector3:
	return transform * Vector3(0, -0.06, 0.03)


func left_hand() -> Vector3:
	var hand := transform * _fore_end()
	if _open == 0.0:
		return hand
	# From the barrel to his belt for a shell, and up to the breech with it. Once for each.
	var belt := Vector3(-0.3, -0.26, -0.32)
	var breech := transform * Vector3(0.0, 0.11, -0.18)
	var done := clampf(inverse_lerp(0.1, 0.86, loaded()), 0.0, 1.0) * mini(capacity - rounds, ammo)
	var with_shell := 0.5 - 0.5 * cos(done * TAU)
	return hand.lerp(belt.lerp(breech, with_shell), _open)


## Where the left hand holds on, on the gun itself.
func _fore_end() -> Vector3:
	return Vector3(0, -0.02, -0.5)


## Degrees his body turns.
func twist() -> float:
	return lerpf(lerpf(carry_twist, aim_twist, _up), chest_twist, _chest)


func _pick() -> Node3D:
	var camera := get_viewport().get_camera_3d()
	var best: Node3D = null
	var best_angle := lock_angle / 2.0
	for enemy in _enemies_in_range():
		# Only sideways, so it doesn't matter how far up or down he looks.
		var to := (enemy.global_position - camera.global_position) * Vector3(1, 0, 1)
		var angle := rad_to_deg(to.angle_to(_view_direction()))
		# The camera also sees what is behind his back.
		if (enemy.global_position - player.global_position).dot(_view_direction()) < 0.0:
			continue
		if angle > lock_angle / 2.0:
			continue
		if enemy == _watched:
			angle -= stickiness
		if angle < best_angle and _clear_path(enemy):
			best_angle = angle
			best = enemy
	return best


func _shoot() -> void:
	var forward := aim_direction()
	_kick_back(forward)

	var stage := player.get_parent() as Node3D
	var at := muzzle.global_position
	_bang(stage, at)
	Effects.flash(stage, at, Color(1.0, 0.8, 0.45), 8.0)
	var end := target.global_position + Vector3.UP * 0.35 if target else _aimed_at()
	Effects.muzzle(stage, at, (end - at).normalized(), 3.2, 11.0, 45)
	Effects.pellets(stage, at, end, shot_range, pellet_cone, pellets)
	if target:
		_hit(target, Splatter.Kind.SHOT)
		target = null


## The sound of the shot.
func _bang(stage: Node3D, at: Vector3) -> void:
	Effects.play(stage, at, Effects.boom(), 1.5)


## Where a shot without a target ends up: straight ahead.
func _aimed_at() -> Vector3:
	var from := player.global_position + Vector3.UP * 0.2
	var to := from + _view_direction() * shot_range
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, ROCK | TIMBER, [player.get_rid()]))
	return hit.position if hit else to
