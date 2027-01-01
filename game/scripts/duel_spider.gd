class_name DuelSpider
extends Spider
## A dangerous spider, a fight of its own. Near him it bites. From further off it charges,
## and a charge always ends an arm's length behind him, where it is stuck for a moment with
## its back to him. Hitting it doesn't stop an attack.
##
## Its legs are its health, and fewer make it slower. A blow from the front takes one leg.
## One from behind takes two and sends it rolling. When it has so few left that he may
## finish it, it staggers.
##
## In the duel it comes for him at once. Out in a map, set `waits` and it stays where it is
## until he is within `notice_range` or hits it. `home` and `leash` hold it to a place, and
## `finds_paths` sends it round walls and up stairs, as with the other spiders. `leg_worth`
## is the damage that takes one leg: what one stroke of the axe does on that map.

enum Mode { ASLEEP, HOMEWARD, STALK, CLOSE_IN, WIND_UP, BITE, CHARGE, RECOVER, LEAP_UP, POUNCE, TUMBLE, STAGGER, FLIPPED, PINNED, RETREAT }

@export_group("Duel")
## A big one bites harder and has more legs to lose.
@export var big := false
## A big one bites for 12 more.
@export var bite_damage := 24.0
@export var waits := false
@export var leg_worth := 1
## When set, damage depletes HP directly instead of counting severed legs.
@export var fixed_health := 0
@export_subgroup("Bite")
## How near he must be, and the seconds it draws back first.
@export var snap_range := 2.3
@export var bite_wind_up := 0.12
@export var snap_speed := 9.0
@export var snap_time := 0.14
## Seconds it stands still afterwards.
@export var bite_rest := 0.6
@export_subgroup("Charge")
## How near he must be, and the seconds it rears up first.
@export var charge_range := 5.2
@export var charge_wind_up := 0.5
@export var charge_speed := 15.0
## How far behind him it ends up, for one of ordinary size.
@export var past_him := 1.0
## Seconds it is stuck there.
@export var charge_rest := 1.1
## How often it charges rather than goes up to him and bites, as a share.
@export var charges := 0.6
@export_subgroup("Thrown and dazed")
## How fast it is thrown by a blow from behind, and seconds it rolls and then lies dazed.
@export var throw_speed := 5.5
@export var tumble_time := 0.45
@export var dazed_time := 0.7
## Seconds it staggers when it has become weak enough to finish. Zero skips the stagger.
@export var stagger_time := 1.4
## Seconds on its back, for one that is shot down.
@export var flipped_time := 3.0
@export_subgroup("Bolts")
## How far behind it the wall may be, and seconds it hangs there before it tears loose.
@export var pin_reach := 5.0
## How far from straight on the bolt may meet it, in degrees. Beyond that it doesn't hold.
@export var pin_slant := 50.0
@export var pinned_time := 3.0
@export var bolt_throw := 9.0
@export_subgroup("")
## In the last seconds before an attack it doesn't turn any more.
@export var set_time := 0.13
@export var pounce_range := 8.5
## Blows it takes from the front, besides the last one, before it bites back. -1 disables this.
@export var patience := 1

## With this many legs it can still jump.
const JUMPS_WITH := 5
## How fast it is, by the number of legs it has.
const PACE: Array[float] = [0.4, 0.4, 0.5, 0.6, 0.7, 0.8, 0.88, 0.95, 1.0]
const PULL := 20.0
## This many may attack at the same time.
const AT_ONCE := 2
const FIXED_HEALTH_BOLT_DAMAGE := 15

## How much heavier than usual a blow against it feels. The axe asks.
var heft := 1.6
## He may finish it when it has no more legs than this, and it dies by itself with this many.
var weak_with := 5
var dies_with := 3
## Whether its attacks throw him back and stop what he is doing.
var heavy := false
## It aims at where he is going. A careful one is not fooled when he storms at it.
var careful := false
## One of the new kinds: legs that bend and fan out (BroodBody), and cut down instead of
## blown apart by an axe.
var brood := false

var mode := Mode.STALK
var _left := 1.0
var _blows := 0
## Which way the attack goes, once it has made up its mind, and how far.
var _aim := Vector3.ZERO
var _length := 0.0
var _hurt_him := false
var _charging := false
var _weakened := false
var _called := false
var _stuck := 0.0
## How it stands, and what a blow does to that: springs back to level.
var _pitch := 0.0
var _roll := 0.0
var _roll_speed := 0.0
var _over := 0.0
var _over_way := Vector3.FORWARD
## How far to the side of him it aims, in radians, because it can't see.
var _aim_off := 0.0
## The bolts that sit in it, and where it hangs if it is nailed to a wall.
var _bolts: Array[Rebar] = []
var _hangs := Transform3D.IDENTITY
var _hung_from := Transform3D.IDENTITY
var _hanging := 0.0
## It died there, and stays.
var _hangs_dead := false
var _interrupt_ready_at := 0.0


func mob_state_name() -> String:
	if mode == Mode.WIND_UP:
		return "Charge Windup" if _charging else "Bite Windup"
	return Mode.find_key(mode).capitalize()


func _ready() -> void:
	toughness = 4
	if big:
		weak_with = 4
		dies_with = 1
		heft = 2.0
		bite_damage += 12.0
	hit_points = fixed_health if fixed_health > 0 else 8 - dies_with
	super()
	_size = _own_size()
	extra_height = 0.95 * (_size - 1.0)
	visual.scale = Vector3.ONE * _size
	var shape: CollisionShape3D = $Shape
	(shape.shape as SphereShape3D).radius = 0.3 * _size
	shape.position.y = 0.3 * _size
	_stalk(randf_range(0.5, 1.1))
	if waits:
		_go(Mode.ASLEEP, randf_range(1.0, 3.0))


func _own_size() -> float:
	return 2.0 if big else 1.3


func legs_left() -> int:
	return _legs.filter(func(leg: Node3D) -> bool: return leg != null).size()


func can_jump() -> bool:
	return legs_left() >= JUMPS_WITH


## Weak enough for an execution.
func can_be_finished() -> bool:
	var wounded := health * 2 <= full_health if fixed_health > 0 else legs_left() <= weak_with
	return (is_pinned() or wounded) and is_in_group(&"enemies") and not is_queued_for_deletion()


func is_attacking() -> bool:
	return mode in [Mode.CLOSE_IN, Mode.WIND_UP, Mode.BITE, Mode.CHARGE, Mode.LEAP_UP, Mode.POUNCE]


func is_pressuring_melee(target: Player) -> bool:
	return prey == target and health > 0 and is_attacking()


func interrupt_windup() -> void:
	if mode == Mode.WIND_UP and _age >= _interrupt_ready_at:
		_interrupt_ready_at = _age + 3.0
		_go(Mode.RECOVER, bite_rest)


## Whether `from` is behind it, or as good as.
func is_behind(from: Vector3) -> bool:
	return _flat_to(from).normalized().dot(_heading) < 0.2


# --- What it does ---------------------------------------------------------------

func alert() -> void:
	if mode == Mode.ASLEEP:
		_stalk(randf_range(0.2, 0.6))


func _is_too_far_off() -> bool:
	return leash > 0.0 and _flat_between(prey.global_position, home) > leash


func startle(_from: Vector3) -> void:
	pass


func _physics_process(delta: float) -> void:
	_left -= delta
	_age += delta
	var to := _flat_to(prey.global_position)
	var distance := to.length()
	var above := prey.global_position.y - Player.HALF_HEIGHT - global_position.y
	var way := to.normalized() if distance > 0.05 else _heading
	var wanted := Vector3.ZERO
	var grip := 26.0
	var pace := PACE[legs_left()]
	match mode:
		Mode.PINNED:
			_hang(delta)
			return
		Mode.POUNCE:
			_fly(delta)
			return
		Mode.ASLEEP, Mode.HOMEWARD, Mode.STALK, Mode.CLOSE_IN:
			wanted = _roam_velocity(way, distance, above, pace, delta)
		Mode.WIND_UP:
			wanted = _windup_velocity(to, distance, delta)
		Mode.BITE:
			grip = 160.0
			wanted = _aim * snap_speed
			_bite(distance, above)
			if _left <= 0.0:
				velocity = Vector3.ZERO
				_finish_bite()
		Mode.CHARGE:
			# Straight through, whether it gets him or not.
			grip = 400.0
			wanted = _aim * charge_speed
			_bite(distance, above)
			if _left <= 0.0:
				velocity = _aim * 2.0
				_go(Mode.RECOVER, charge_rest)
		Mode.RETREAT:
			_turn(way, delta, 10.0)
			wanted = _retreat_velocity(way) * pace
			if _left <= 0.0:
				_stalk(0.3)
		Mode.TUMBLE:
			grip = 5.0
			if _left <= 0.0:
				_go(Mode.RECOVER, dazed_time)
		Mode.RECOVER, Mode.STAGGER, Mode.FLIPPED:
			grip = 9.0 if mode == Mode.FLIPPED else 30.0
			if _left <= 0.0:
				_stalk(randf_range(0.25, 0.7))
		Mode.LEAP_UP:
			_turn(way, delta, 10.0)
			if _left <= 0.0:
				_pounce()
	if not is_on_floor():
		grip = minf(grip, 2.0) # Thrown, it flies on.
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wanted, grip * delta)
	velocity = Vector3(flat.x, velocity.y - PULL * delta, flat.z)
	if mode in [Mode.STALK, Mode.CLOSE_IN] and is_on_wall() and is_on_floor():
		_stuck += delta
		if _stuck > 0.25:
			_stuck = 0.0
			_side = -_side
			velocity.y = 6.5 if can_jump() else 4.5
	move_and_slide()
	if global_position.y < LOWEST:
		finish(global_position, Vector3.FORWARD)
		return
	_pose_body(delta, flat.length())


func _roam_velocity(way: Vector3, distance: float, above: float, pace: float, delta: float) -> Vector3:
	var wanted := Vector3.ZERO
	match mode:
		Mode.ASLEEP:
			# It shifts about a little where it is.
			if _left <= 0.0:
				_left = randf_range(1.5, 4.0)
				_side = -_side
			_turn(_heading.rotated(Vector3.UP, 0.5 * _side), delta, 0.5)
			if distance < notice_range and absf(above) < 5.0 and prey.health > 0.0 and not _is_too_far_off():
				alert()
		Mode.HOMEWARD:
			var back := _way_to(home, delta)
			if back.length() > 0.1:
				_turn(back.normalized(), delta, 10.0)
			wanted = _heading * 4.5 * pace
			if _flat_between(global_position, home) < 2.0 or _left <= 0.0:
				_go(Mode.ASLEEP, 1.0)
			elif distance < notice_range * 0.6 and not _is_too_far_off():
				_stalk(0.2)
		Mode.STALK:
			if _is_too_far_off():
				_go(Mode.HOMEWARD, 15.0)
			_turn(way, delta, 8.0)
			var far := finds_paths and (distance > 7.0 or absf(above) > 1.2)
			if far:
				var on := _way_to_prey(delta)
				way = on.normalized() if on.length() > 0.1 else way
				_turn(way, delta, 10.0)
				wanted = _apart(way) * 5.5 * pace
			else:
				wanted = _stalk_round(way, distance, pace)
			if _left <= 0.0 and prey.health > 0.0 and _may_attack():
				_attack(distance, above)
		Mode.CLOSE_IN:
			if finds_paths and (distance > 5.0 or absf(above) > 1.0):
				var on := _way_to_prey(delta)
				way = on.normalized() if on.length() > 0.1 else way
			_turn(way, delta, 10.0)
			wanted = _apart(way) * 7.2 * pace
			if distance < (charge_range if _charging else snap_range) and above < 1.0:
				_wind_up()
			elif _left <= 0.0:
				_stalk(0.3)
	return wanted


func _windup_velocity(to: Vector3, distance: float, delta: float) -> Vector3:
	var wanted := Vector3.ZERO
	# Long wind-ups track him. The quick bite commits as soon as its eyes flare.
	if _left > set_time:
		var lead := prey.velocity * Vector3(1, 0, 1) * 0.22
		if careful:
			lead = lead.limit_length(minf(distance * 0.5, 1.3))
		_turn((to + lead).normalized().rotated(Vector3.UP, _aim_off), delta, 12.0)
		wanted = -_heading * (1.6 if _charging else 0.8)
	else:
		_call()
		if _aim == Vector3.ZERO:
			_aim = _heading
			_length = distance + past_him + 0.35 * (_size - 1.0)
	if _left <= 0.0:
		if _charging:
			_go(Mode.CHARGE, _length / charge_speed)
		else:
			_go(Mode.BITE, snap_time)
		Effects.play(get_parent() as Node3D, global_position, Effects.swish(), 0.6 if _charging else 1.0, 2.0 if _charging else -2.0)
	return wanted


## Flat direction to the next bend on the way to a place.
func _way_to(place: Vector3, delta: float) -> Vector3:
	var map := get_world_3d().navigation_map
	if not finds_paths or NavigationServer3D.map_get_iteration_id(map) == 0:
		return _flat_to(place)
	_way_age += delta
	if _way_age > 0.5 or _way.is_empty():
		_way_age = 0.0
		_way = NavigationServer3D.map_get_path(map, global_position, place, true)
	while _way.size() > 1 and _flat_to(_way[0]).length() < 0.4:
		_way.remove_at(0)
	return _flat_to(_way[0]) if not _way.is_empty() else _flat_to(place)


func _go(next: Mode, time: float) -> void:
	# In a charge it goes right through him.
	if next == Mode.CHARGE:
		add_collision_exception_with(prey)
	elif mode == Mode.CHARGE:
		remove_collision_exception_with(prey)
	mode = next
	_left = time
	_hurt_him = false
	if _called:
		_called = false
		_stare(1.0)


func _stalk(time: float) -> void:
	_blows = 0
	_go(Mode.STALK, time)


func _turn(way: Vector3, delta: float, speed: float) -> void:
	if _heading.length() < 0.1 or _heading.dot(way) < -0.98:
		_heading = way.rotated(Vector3.UP, 0.2)
	_heading = _heading.slerp(way, 1.0 - exp(-speed * delta)).normalized()


## Sideways round him, always facing him, in short scuttles.
func _stalk_round(way: Vector3, distance: float, pace: float) -> Vector3:
	var side := way.rotated(Vector3.UP, _side * PI / 2.0)
	if randf() < 0.004:
		_side = -_side
	var scuttle := 0.4 if sin(_age * 4.2) < -0.35 else 1.0
	return _apart((side + way * clampf(distance - 4.4, -1.0, 1.0)).normalized()) * 4.2 * pace * scuttle


func _retreat_velocity(_way: Vector3) -> Vector3:
	return Vector3.ZERO


## Not into the others.
func _apart(way: Vector3) -> Vector3:
	for other: Node in get_tree().get_nodes_in_group(&"enemies"):
		if other != self and other is Node3D:
			var gap := ((other as Node3D).global_position - global_position) * Vector3(1, 0, 1)
			if gap.length() < 2.4 and gap.length() > 0.01:
				way -= gap.normalized() * (2.4 - gap.length())
	return way.limit_length(1.0)


func _may_attack() -> bool:
	var busy := get_tree().get_nodes_in_group(&"enemies").filter(func(other: Node) -> bool:
		return other != self and other is DuelSpider and (other as DuelSpider).is_attacking())
	return busy.size() < AT_ONCE


func _attack(distance: float, above: float) -> void:
	if above > 1.0:
		if can_jump() and distance < pounce_range:
			_go(Mode.LEAP_UP, 0.5)
			Effects.play(get_parent() as Node3D, global_position, DuelSounds.hiss(), 1.2, -2.0)
		else:
			_stalk(0.5)
	else:
		_charging = randf() < charges and distance > snap_range
		_go(Mode.CLOSE_IN, 2.0)


func _wind_up() -> void:
	_aim = Vector3.ZERO
	_go(Mode.WIND_UP, charge_wind_up if _charging else bite_wind_up)
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.hiss(), 1.25 if _charging else 1.7, 0.0 if _charging else -5.0)


## Its eyes flare and there is a tick, once per attack.
func _call() -> void:
	if not _called:
		_called = true
		_stare(1.9)
		Effects.play(get_parent() as Node3D, global_position, DuelSounds.tick(), 0.8 if mode == Mode.WIND_UP else 1.1, 1.0)


func _stare(size: float) -> void:
	for eye: Node3D in _head.get_children():
		eye.scale = Vector3.ONE * size


func _bite(distance: float, above: float) -> void:
	if _hurt_him or distance > 0.62 + 0.34 * _size or above > 1.0 or above < -1.2:
		return
	_hurt_him = true
	var from := global_position
	if mode == Mode.CHARGE:
		# It shoves him aside, not along with it.
		var side := _aim.cross(Vector3.UP)
		from = prey.global_position - side * (1.0 if _flat_to(prey.global_position).dot(side) >= 0.0 else -1.0)
	prey.take_bite(from, bite_damage, Player.Hit.HEAVY if heavy else Player.Hit.PLAIN)


func _finish_bite() -> void:
	_go(Mode.RECOVER, bite_rest)


func _pounce() -> void:
	var goal := prey.global_position + (prey.velocity * Vector3(1, 0, 1)).limit_length(4.0) * 0.3 + Vector3.DOWN * Player.HALF_HEIGHT
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(goal + Vector3.UP, goal + Vector3.DOWN * 6.0, 5, [prey.get_rid()]))
	if hit:
		goal = hit.position
	var to := goal - global_position
	var time := 0.6 + maxf(to.y, 0.0) * 0.06
	_go(Mode.POUNCE, time)
	velocity = to / time + Vector3.UP * PULL * time / 2.0
	Effects.play(get_parent() as Node3D, global_position, Effects.swish(), 0.5, 3.0)


func _fly(delta: float) -> void:
	velocity.y -= PULL * delta
	move_and_slide()
	_pose_body(delta, 5.0)
	if (is_on_floor() and _left < 0.35) or _left < -1.2:
		var stage := get_parent() as Node3D
		_bite(_flat_to(prey.global_position).length(), prey.global_position.y - Player.HALF_HEIGHT - global_position.y)
		Effects.dust(stage, global_position + Vector3.UP * 0.1, Vector3.UP, 0.7, Color(0.62, 0.6, 0.5))
		Effects.play(stage, global_position, DuelSounds.thud(), 1.0, 2.0)
		velocity = Vector3.ZERO
		_go(Mode.RECOVER, charge_rest)


# --- Harm -----------------------------------------------------------------------

func take_hit(from: Vector3, damage: int, _knockback: float, swing := 0.0, kind := Splatter.Kind.CHOP) -> void:
	if is_queued_for_deletion() or not is_in_group(&"enemies"):
		return
	var before := health
	_hit_at = _age
	var stage := get_parent() as Node3D
	var away := -_flat_to(from).normalized()
	var hard := is_behind(from) or mode in [Mode.FLIPPED, Mode.PINNED]
	var struck_side := away.cross(Vector3.UP) * swing - away * 0.6
	var leg_damage := 1 if fixed_health > 0 else legs_worth(damage)
	for i in (leg_damage if fixed_health > 0 else legs_for(leg_damage, hard)):
		_cut_leg(stage, struck_side, away, kind)
	health = health - damage if fixed_health > 0 else legs_left() - dies_with
	if health <= 0:
		_die(from, away, true)
		return
	_roll_speed += -swing * (9.0 if hard else 5.0) * signf(away.cross(Vector3.UP).dot(visual.global_basis.x))
	_flash_white()
	Effects.play(stage, global_position, DuelSounds.chop(), randf_range(0.76, 0.86) if hard else randf_range(1.0, 1.15), 5.0 if hard else 0.0)
	Effects.play(stage, global_position, Effects.splat(), 0.9, -3.0)
	if hard:
		Effects.star(stage, global_position + Vector3.UP * 0.5 * _size, 0.95)
	visual.scale = Vector3(1.18, 0.8, 1.18) * _size
	create_tween().tween_property(visual, "scale", Vector3.ONE * _size, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_pinned():
		return
	_react_to_hit(away, hard, leg_damage, before - health)


func _react_to_hit(away: Vector3, hard: bool, leg_damage: int, _damage_taken: int) -> void:
	if stagger_time > 0.0 and can_be_finished() and not _weakened and (fixed_health <= 0 or mode != Mode.WIND_UP):
		_weakened = true
		_stagger(away)
	elif leg_damage == 1 and hard and mode in [Mode.STALK, Mode.CLOSE_IN, Mode.RECOVER, Mode.STAGGER]:
		_tumble(away)
	elif mode in [Mode.RECOVER, Mode.STAGGER, Mode.FLIPPED]:
		velocity = away * 1.5
	elif mode in [Mode.STALK, Mode.ASLEEP, Mode.HOMEWARD, Mode.RETREAT]:
		if mode != Mode.STALK:
			_stalk(0.3)
		# It gives way a little, and then it has had enough.
		velocity = away * 3.0
		_blows += 1
		if patience >= 0 and _blows > patience and _may_attack():
			_charging = false
			_wind_up()


# --- Bolts ----------------------------------------------------------------------

func is_pinned() -> bool:
	return mode == Mode.PINNED


## A heavy bolt that flew that way. With a wall or the ground behind it, met close enough to
## straight on, it is nailed to that for a while. Otherwise it is thrown back with the bolt
## in its eye.
func take_bolt(bolt: Rebar, way: Vector3) -> void:
	_hit_at = _age
	var stage := get_parent() as Node3D
	var level := _level(way)
	var legs := legs_for(2, false)
	var behind := _surface_behind(way)
	Effects.play(stage, global_position, DuelSounds.crush(), 0.9, 4.0)
	Effects.play(stage, global_position, DuelSounds.screech(), 1.5, 0.0)
	Effects.freeze(get_tree(), 0.05)
	if fixed_health > 0:
		health = maxi(health - FIXED_HEALTH_BOLT_DAMAGE, 0)
	var dies := health == 0 if fixed_health > 0 else legs_left() - legs <= dies_with
	if behind and way.dot(-behind.out) >= cos(deg_to_rad(pin_slant)):
		if dies:
			_drop_bolts()
		_pin_to(behind.at, behind.out)
		bolt.stick(_hangs.origin - behind.out * 0.05, way, self)
		if dies:
			_hang_dead()
		return
	level = _knocked_off(level)
	if dies:
		bolt.fall(global_position + level * 0.5)
		_die(global_position - level, level, true)
	else:
		_bolt_in(bolt, _head, way)
		_shed_legs(legs, level)
		if is_in_group(&"enemies"):
			_thrown_by_bolt(level)


## Which way it is thrown when nothing holds the bolt.
func _knocked_off(level: Vector3) -> Vector3:
	return level


func _level(way: Vector3) -> Vector3:
	var flat := way * Vector3(1, 0, 1)
	return flat.normalized() if flat.length() > 0.05 else -_heading


## No longer anybody's enemy, but still there.
func _hang_dead() -> void:
	health = 0
	_hangs_dead = true
	_left = 14.0
	collision_layer = 0
	remove_from_group(&"enemies")
	died.emit()


func _thrown_by_bolt(level: Vector3) -> void:
	_tumble(level)
	velocity = level * bolt_throw + Vector3.UP * 4.0


## What the bolt meets if it goes on through it: where, and which way is out from that.
func _surface_behind(way: Vector3) -> Dictionary:
	var from := global_position + Vector3.UP * 0.45 * _size
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * pin_reach, 5, [prey.get_rid(), get_rid()]))
	return {"at": hit.position, "out": hit.normal} if hit else {}


func _pin_to(at: Vector3, out: Vector3) -> void:
	_go(Mode.PINNED, pinned_time)
	velocity = Vector3.ZERO
	_hanging = 0.0
	# Its back faces out, with the head up, or away from him on the ground.
	var up := Vector3.UP.slide(out)
	if up.length() < 0.5:
		up = _heading.slide(out)
	else:
		# On a wall there has to be room for its legs over the ground.
		var over := at + out * 0.3
		var low := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * _size, 5, [prey.get_rid(), get_rid()]))
		if low:
			at += up.normalized() * (_size - over.distance_to(low.position))
	var flat := Basis.looking_at(up, out).orthonormalized().rotated(out, randf_range(-0.7, 0.7))
	_hangs = Transform3D(flat, at + out * 0.05)
	_hung_from = Transform3D(Basis(Vector3.UP, visual.rotation.y), global_position)
	visual.transform = Transform3D(Basis.from_scale(Vector3.ONE * _size), Vector3.ZERO)
	_body.scale = Vector3.ONE


## Nailed through the middle, all legs flat against the wall and twitching.
func _hang(delta: float) -> void:
	var there := _hanging >= 1.0
	_hanging = minf(_hanging + delta * 45.0 / maxf(_hung_from.origin.distance_to(_hangs.origin), 0.5), 1.0)
	global_transform = _hung_from.interpolate_with(_hangs, _hanging)
	# Pressed against it, belly first.
	visual.position = Vector3.DOWN * (_hip_height() - 0.13) * _size * _hanging
	if not there and _hanging >= 1.0:
		var stage := get_parent() as Node3D
		Effects.play(stage, global_position, DuelSounds.thud(), 0.8, 4.0)
		Effects.play(stage, global_position, Effects.clang(), 0.6, -4.0)
		Effects.dust(stage, global_position, _hangs.basis.y, 0.6, Color(0.62, 0.6, 0.55))
		Splatter.start(stage, global_position, _hangs.basis.y, Splatter.Kind.CHOP, 0.5 * _size)
	var fights := 0.0 if _hangs_dead else smoothstep(0.7, 0.0, _left)
	var life := clampf(1.5 - _age + _hit_at, 0.0, 1.0) if _hangs_dead else 1.0
	for i in _legs.size():
		if _legs[i]:
			var side := -1.0 if i < 4 else 1.0
			var jerk := (pow(maxf(sin(_age * (4.0 + 0.7 * i) + i * 2.1), 0.0), 5.0) + fights) * life
			BroodBody.bend(_legs[i], BroodBody.FLAT, _hanging)
			_legs[i].rotation = Vector3(0.0, side * (deg_to_rad(BroodBody.WIDE_FAN[i % 4]) + 0.14 * sin(_age * 31.0 + i) * jerk), side * 0.13 * jerk * absf(sin(_age * 38.0 + i * 1.7)))
	_head.rotation.z = 0.25 * sin(_age * 9.0) * life
	visual.rotation.y = (0.02 + 0.13 * fights) * sin(_age * 27.0) * life
	if _hangs_dead:
		if _left <= 0.0:
			queue_free()
	elif _left <= 0.0:
		_tear_loose()


func _hip_height() -> float:
	for leg in _legs:
		if leg:
			return leg.position.y
	return 0.4


## Two legs stay behind, and so does the bolt.
func _tear_loose() -> void:
	var out := _hangs.basis.y
	var level := _level(out)
	global_transform = Transform3D(Basis.IDENTITY, _hangs.origin + out * 0.3 * _size)
	for leg in _legs:
		if leg:
			BroodBody.bend(leg, BroodBody.FLAT, 0.0)
	_heading = level
	_head.rotation = Vector3.ZERO
	visual.transform = Transform3D(Basis(Vector3.UP, atan2(-level.x, -level.z)).scaled(Vector3.ONE * _size), Vector3.ZERO)
	_tumble(level)
	velocity = level * 3.0 + Vector3.UP * 2.0
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.screech(), 1.2, 2.0)
	_shed_legs(legs_for(2, false), level)


func _shed_legs(count: int, away: Vector3) -> void:
	for i in count:
		_cut_leg(get_parent() as Node3D, away.cross(Vector3.UP) * (1.0 if i % 2 else -1.0), away, Splatter.Kind.CHOP)
	if fixed_health <= 0:
		health = legs_left() - dies_with
	_weakened = _weakened or can_be_finished()
	if health <= 0:
		_die(global_position - away, away, true)


## The bolt goes in there and stays.
func _bolt_in(bolt: Rebar, part: Node3D, way: Vector3) -> void:
	for eye: Node3D in part.get_children():
		if eye.has_meta(&"eye") and eye.visible:
			eye.visible = false
			bolt.sit(part, eye.global_position, way)
			_bolts.append(bolt)
			return
	bolt.sit(part, part.global_position, way)
	_bolts.append(bolt)


func _drop_bolts() -> void:
	for bolt in _bolts:
		if is_instance_valid(bolt):
			bolt.fall(bolt.global_position)
	_bolts.clear()


## Where he stands to finish it off when it hangs on a wall.
func stand_at() -> Vector3:
	var out := _hangs.basis.y * Vector3(1, 0, 1)
	if out.length() < 0.5:
		out = _flat_to(prey.global_position)
	var at := global_position + Vector3.UP * 0.3 + out.normalized() * 0.8
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 1.8, 5, [prey.get_rid(), get_rid()]))
	return (hit.position if hit else at) + Vector3.UP * (Player.HALF_HEIGHT + 0.05)


# --- Harm, the numbers ----------------------------------------------------------

## How many legs a blow of that much damage takes off, from the front.
func legs_worth(damage: int) -> int:
	return maxi(roundi(float(damage) / leg_worth), 1)


func legs_for(damage: int, hard: bool) -> int:
	return damage + 1 if hard else damage


## Thrown away from him, rolling over on the way.
func _tumble(away: Vector3) -> void:
	_go(Mode.TUMBLE, tumble_time)
	_over_way = away
	velocity = away * throw_speed + Vector3.UP * 3.0
	Effects.dust(get_parent() as Node3D, global_position + Vector3.UP * 0.1, -away, 0.6, Color(0.62, 0.6, 0.5))


## Its legs give way under it. This stops whatever it was doing.
func _stagger(away: Vector3) -> void:
	_go(Mode.STAGGER, stagger_time)
	velocity = away * 3.0
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.screech(), 1.3, 0.0)


## The one furthest to the side the blow came from goes flying, and leaves a stump.
func _cut_leg(stage: Node3D, struck_side: Vector3, away: Vector3, kind: Splatter.Kind) -> void:
	var best := -1
	var most := -INF
	for i in _legs.size():
		if _legs[i]:
			var points := _legs[i].global_basis.x.normalized() * float(_legs[i].get_meta(&"side"))
			var rank := points.dot(struck_side) + (_legs[i].global_position - global_position).dot(struck_side) * 0.3
			if rank > most:
				most = rank
				best = i
	if best < 0:
		return
	var leg := _legs[best]
	_legs[best] = null
	var out := leg.global_basis.x.normalized() * float(leg.get_meta(&"side"))
	var splatter := Splatter.start(stage, leg.global_position, (away + out).normalized(), kind, 0.3 if brood else 0.55)
	splatter.wound(visual, leg.global_position + out * 0.08 * _size, out, 0.11 * _size)
	splatter.throw(leg, 2, 0.05, 0.1 * _size, not brood)


## The end of it, by an execution.
func finish(from: Vector3, away: Vector3) -> void:
	_die(from, away, false)


func _die(from: Vector3, away: Vector3, chopped: bool) -> void:
	if is_queued_for_deletion() or not is_in_group(&"enemies"):
		return
	_drop_bolts()
	var stage := get_parent() as Node3D
	var at := global_position + Vector3.UP * 0.35 * _size
	if away.length() < 0.1:
		away = -_flat_to(from).normalized()
	_end_flash()
	health = 0
	if brood and chopped:
		_cut_down(stage, away)
	else:
		_burst(stage, at, away)
	remove_from_group(&"enemies")
	died.emit()
	queue_free()


func _cut_down(stage: Node3D, away: Vector3) -> void:
	if is_pinned():
		global_position += _hangs.basis.y * 0.3 * _size
	Carcass.start(stage, visual, _body, _head, _legs, _size, away)
	Effects.play(stage, global_position, DuelSounds.chop(), 0.8, 4.0)
	Effects.play(stage, global_position, Effects.splat(), 0.75, 0.0)
	Effects.freeze(get_tree(), 0.05)


func _burst(stage: Node3D, at: Vector3, away: Vector3) -> void:
	var splatter := Splatter.start(stage, at, away, Splatter.Kind.BLAST, 0.65 * _size, 1.4)
	splatter.lumps(at, 0.34 * _size, 6 if big else 4, 1.1)
	splatter.shatter(at, 0.34 * _size, 9 if big else 6)
	splatter.throw(_head, 0, 0.16 * _size, 0.12 * _size)
	for leg in _legs:
		if leg:
			splatter.throw(leg, 2, 0.05, 0.1 * _size, true)
	Effects.play(stage, at, DuelSounds.crush(), 1.0 if big else 1.25, 5.0)
	Effects.play(stage, at, Effects.splat(), 0.55, 3.0)
	Effects.freeze(get_tree(), 0.05)


## Guns that kill outright.
func take_blast(from: Vector3, _how := Splatter.Kind.SHOT, _swing := 0.0) -> void:
	finish(from, -_flat_to(from).normalized())


# --- Looks ----------------------------------------------------------------------

func _pose_body(delta: float, speed: float) -> void:
	_gait += delta * (2.0 + speed * 3.6)
	var goal := 0.0
	var quick := 18.0
	var low := 0.0
	match mode:
		Mode.WIND_UP:
			goal = 0.8
			quick = 11.0
			if not _charging:
				goal = 0.35 # Only drawn back a little.
				quick = 14.0
		Mode.BITE:
			goal = -0.35
			quick = 45.0
		Mode.CHARGE:
			goal = -0.25
			quick = 45.0
		Mode.RECOVER:
			# Head down, stuck.
			goal = -0.3
			low = 0.1
		Mode.STAGGER:
			goal = -0.2 + 0.12 * sin(_age * 9.0)
			low = 0.2
		Mode.LEAP_UP:
			low = 0.2
		Mode.POUNCE:
			goal = clampf(velocity.y * 0.06, -0.4, 0.5)
	_pitch = lerpf(_pitch, goal, 1.0 - exp(-quick * delta))
	# It hangs towards the side with fewer legs, and a weak one sags.
	var lean := 0.0
	for leg in _legs:
		if leg:
			lean -= float(leg.get_meta(&"side"))
	if can_be_finished():
		low = maxf(low, 0.12)
	_roll_speed += ((clampf(lean * -0.07, -0.3, 0.3) - _roll) * 150.0 - _roll_speed * 13.0) * delta
	_roll += _roll_speed * delta
	_over = move_toward(_over, 1.0 if mode == Mode.FLIPPED and _left > 0.25 else 0.0, delta / 0.22)
	var yaw := atan2(-_heading.x, -_heading.z)
	visual.rotation = Vector3(_pitch, lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-22.0 * delta)), _roll + PI * _over)
	if mode == Mode.STAGGER:
		visual.rotation.z += 0.22 * sin(_age * 13.0) * clampf(_left / 0.4, 0.0, 1.0)
	elif mode == Mode.TUMBLE:
		# Once over, the way it was thrown.
		var turned := TAU * (1.0 - maxf(_left, 0.0) / tumble_time)
		visual.basis = Basis(Vector3.UP.cross(_over_way).normalized(), turned) * Basis.from_euler(Vector3(0.0, yaw, 0.0)) * Basis.from_scale(visual.scale)
	visual.position = Vector3(0.0, (maxf(_pitch, 0.0) * 0.35 - low) * _size * (1.0 - _over) + 0.72 * _size * _over, 0.0)
	if mode == Mode.TUMBLE:
		visual.position.y = 0.35 * _size * (1.0 - cos(TAU * _left / tumble_time)) / 2.0
	for i in _legs.size():
		var leg := _legs[i]
		if leg == null:
			continue
		var side := -1.0 if i < 4 else 1.0
		var phase := _gait + (i % 2) * PI + (PI if i >= 4 else 0.0)
		var swing := minf(speed, 3.0) * 0.12
		var up := side * maxf(cos(phase), 0.0) * swing
		if mode == Mode.WIND_UP:
			# The front legs spread wide, and it stands on the others.
			up += side * (0.65 if i % 4 < 2 else -0.4) * clampf(_pitch / 0.8, 0.0, 1.0)
		elif _over > 0.5 or mode == Mode.TUMBLE:
			up += side * 0.45 * sin(_age * 24.0 + i * 1.7)
		else:
			up += side * low * 1.3
		var out := side * deg_to_rad(float(leg.get_meta(&"fan", BroodBody.FAN[i % 4]))) if brood else -side * deg_to_rad(38.0 - (i % 4) * 26.0)
		leg.rotation = Vector3(0.0, out + sin(phase) * swing, up)
