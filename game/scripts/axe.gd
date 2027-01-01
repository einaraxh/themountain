class_name Axe
extends Tool
## Melee, light but with some weight behind it. A strike hits the moment the button goes
## down if the target is already within reach. He steps in over a short gap or charges further
## after a lull. The marker and the strike both use _pick(). Two strikes that hit
## build up to a wide slash that hits everyone in front. Hold the button to keep going.

signal struck(slash: bool)
## Any swing of his own, also a charged one.
signal swung
## Just before a blow lands on somebody.
signal landing(enemy: Node3D)
## A charged swing met nobody.
signal swept_air

enum Attack { NONE, MELEE, CLOSEUP, CHARGE }

@export_group("Strikes")
@export var cuts_wood := true
## Extra reach beyond the map's melee distance.
@export_range(0.0, 20.0, 0.01, "or_greater") var range_bonus := 0.0
@export var charge_speed := 17.0
## Full width of the arc he locks on within, round the way the camera looks, in degrees.
@export_range(10.0, 360.0) var lock_angle := 60.0
@export var strike_time := 0.45
@export var strike_damage := 1
## Negative endpoints use the existing fixed strike damage, including map overrides.
@export var strike_damage_min := -1
@export var strike_damage_max := -1
@export var interrupts_windups := false
@export var keeps_recovery_on_roll := false
## How hard an enemy is thrown back, in metres per second.
@export var strike_knockback := 7.0
@export_group("Slash (after two hits)")
@export var slash_bonus := 0.70
## Full width of the slash in degrees.
@export_range(30.0, 360.0) var slash_angle := 120.0
@export var slash_time := 0.75
@export var slash_damage := 1
@export var slash_knockback := 12.0
## Without it every strike is a plain one.
@export var slashes := true
@export_group("Charged swing (right button)")
## He winds up while the button is held, with his feet where they are, and is ready when the
## meter is full. When it is let go he hits everything in a half circle, a step forwards.
## Letting go too early or rolling calls it off. On maps without it the right button does
## nothing.
@export var sweeps := false
@export var charge_time := 1.0
@export var sweep_dash := 1.0
## Seconds he runs, and seconds until he can do something else, counted from the start.
@export var dash_time := 0.08
@export var sweep_time := 0.5
@export var sweep_reach := 2.28
@export_range(30.0, 360.0) var sweep_angle := 180.0
@export var sweep_damage := 2
@export_group("Feel")
## The combo starts over after this long without a hit. A miss does not add to it.
@export var combo_pause := 1.4
## How much of his body he puts into a swing. 0 moves only his arms.
@export_range(0.0, 1.5) var body := 1.0
## Everything stops for this many seconds when the blade hits home.
@export var bite_time := 0.05

const SINK_TIME := 0.25
const MeleeDistance := preload("res://scripts/melee_distance.gd")
const APPROACH_TIME_SLACK := 0.10
## Allow for rounding when the lunge arrives at exactly the edge of melee reach.
const CONTACT_SLOP := 0.01
const ROCK := 1
const TIMBER := 4

## The enemy the next strike goes for, for the marker.
var target: Node3D = null
var target_attack := Attack.NONE
## Hits so far in this combo: 0, 1 or 2.
var combo := 0

var _wait := 0.0
var _wait_length := 0.45
var _since := 100.0
var _since_hit := 100.0
## The enemy struck last. He stays on it when several are about as close.
var _target_id := 0
var _asked := false
## Swings since the last pause, so that every one follows from the one before.
var _swings := 0
var _kind := AxeSwing.Kind.FOREHAND
## How he stood when this swing began, and how he stands now.
var _start: AxeSwing
var _pose: AxeSwing
## The strike under way: which kind, where to, and whether the hit is still to come.
var _slashing := false
## He is in a charged swing, whether the blade has yet to come round, and whom it has hit.
var _sweeping := false
var _sweep_to_land := false
var _asked_sweep := false
## Seconds he has been winding up for one, or -1.
var _charge := -1.0
## Seconds left of lowering the axe after one that was called off.
var _sinking := 0.0
var _swept := {}
var _forward := Vector3.FORWARD
var _approach := Attack.NONE
var _approach_travel_left := 0.0
var _approach_time_left := 0.0
var _approach_last_at := Vector3.ZERO
## The blade has yet to stop for a moment in what it hit.
var _bites := false
## How hard the last one it hit is to get through. 1 for most.
var _heft := 1.0

@onready var _rest := AxeSwing.at_rest(transform)


func _ready() -> void:
	_start = _rest
	_pose = _rest


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fire"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if _wait <= 0.0:
			strike()
		else:
			_asked = true # A click during a swing is kept for when it is done.
	elif sweeps and event.is_action_pressed(&"aim"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		_asked_sweep = true


func set_equipped(value: bool) -> void:
	super(value)
	_asked = false
	_asked_sweep = false
	_sweeping = false
	_sweep_to_land = false
	_charge = -1.0
	target = null
	target_attack = Attack.NONE
	if not value:
		_stop_approach()
		_since = 100.0
		_bites = false
		if _rest:
			_pose = _rest


func _physics_process(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	_since += delta
	_move()
	_since_hit += delta
	if _since_hit > combo_pause:
		combo = 0
	if _approach != Attack.NONE:
		_advance_attack(delta)
	if _sweeping:
		_sweep_on()
	if equipped and _approach == Attack.NONE:
		target = _pick()
	if _charge >= 0.0:
		_wind_up(delta)
		return
	if not equipped or _wait > 0.0:
		return
	if _asked_sweep:
		_asked_sweep = false
		if Input.is_action_pressed(&"aim") and _may_sweep():
			_charge = 0.0
			_start = _pose.towards(_pose, 0.0)
			return
	var holding := Input.is_action_pressed(&"fire") and _since < combo_pause
	if _asked or holding:
		_asked = false
		strike()


func ready_to_strike() -> bool:
	return target_attack != Attack.NONE and _wait <= 0.0 and _charge < 0.0


func can_strike() -> bool:
	return not player.busy and not player.is_knocked() and player.state in [Player.State.GROUND, Player.State.AIR]


func strike() -> void:
	if not equipped or not can_strike() or _wait > 0.0:
		return
	target = _pick()
	if target_attack == Attack.NONE:
		return
	_charge = -1.0
	_slashing = combo == 2
	_forward = Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	_target_id = target.get_instance_id()
	_face_target()
	player.visual.rotation.y = atan2(-_forward.x, -_forward.z)

	# Forehand, backhand, and a chop from above, or the wide one if he has earned it.
	_swings = _swings + 1 if _since < combo_pause else 0
	_kind = AxeSwing.Kind.SPIN if _slashing else (_swings % 3) as AxeSwing.Kind
	if _slashing:
		_swings = 2
	_start = _pose.towards(_pose, 0.0)
	_since = 0.0
	_bites = false
	_wait_length = slash_time if _slashing else strike_time
	_wait = _wait_length
	Effects.play(player.get_parent(), player.global_position, Effects.whip(), 0.8 if _slashing else randf_range(0.96, 1.08))
	if target_attack == Attack.MELEE:
		_land(target)
	elif target_attack == Attack.CLOSEUP:
		var step := distance_to_target(target) - _reach_now()
		player.move_and_collide(_forward * step)
		if distance_to_target(target) <= _reach_now() + CONTACT_SLOP and _clear_path(target):
			_land(target)
		else:
			ActOneMediumSpider.hear_combat(player, [])
	else:
		_approach = target_attack
		_approach_travel_left = _attack_range(_reach_now(), _approach) - _reach_now()
		_approach_time_left = _approach_travel_left / charge_speed + APPROACH_TIME_SLACK
		_approach_last_at = player.global_position
		if _approach == Attack.CHARGE:
			player.note_melee_attack()
			Effects.dust(player.get_parent() as Node3D, player.global_position + Vector3.DOWN * 0.5, -_forward, 0.4, Color(0.62, 0.6, 0.5))
	swung.emit()
	struck.emit(_slashing)


func _may_sweep() -> bool:
	return can_strike() and player.state == Player.State.GROUND and not player.hands.are_full()


func is_charging() -> bool:
	return _charge >= 0.0


## How full the meter is, from 0 to 1.
func charge_share() -> float:
	return clampf(_charge / charge_time, 0.0, 1.0)


func _wind_up(delta: float) -> void:
	if not _may_sweep():
		call_off()
		return
	var before := charge_share()
	_charge += delta
	var share := charge_share()
	if not Input.is_action_pressed(&"aim"):
		if before >= 1.0:
			sweep()
		else:
			call_off()
		return
	# He stands still, but turns with the camera.
	player.lunge(_forward, 0.0, 0.1)
	player.visual.rotation.y = lerp_angle(player.visual.rotation.y, player.camera_yaw, 1.0 - exp(-14.0 * delta))
	_pose = AxeSwing.charging(_start, share, body, _charge)
	if before < 1.0 and share >= 1.0:
		Effects.play(player.get_parent(), player.global_position, DuelSounds.tick(), 1.0, -2.0)


## Lets the axe sink again.
func call_off() -> void:
	_charge = -1.0
	_start = _pose.towards(_pose, 0.0)
	_sinking = SINK_TIME
	_since = 100.0
	_swings = 99


## The charged one goes off: a step forwards and a blow at everybody in front.
func sweep() -> void:
	if not can_strike():
		return
	_forward = Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	if _sweep_targets(sweep_reach + sweep_dash).is_empty():
		call_off()
		return
	_charge = -1.0
	player.visual.rotation.y = atan2(-_forward.x, -_forward.z)
	swing_for_show(AxeSwing.Kind.SWEEP, sweep_time)
	_swings = 99
	_sweeping = true
	_sweep_to_land = true
	_swept.clear()
	player.lunge(_forward, sweep_dash, dash_time)
	var stage := player.get_parent() as Node3D
	Effects.play(stage, player.global_position, Effects.whip_heavy(), 1.0, 4.0)
	swung.emit()
	Effects.dust(stage, player.global_position + Vector3.DOWN * 0.5, -_forward, 0.6, Color(0.62, 0.6, 0.5))


func is_sweeping() -> bool:
	return _sweeping


func _sweep_on() -> void:
	if _sweep_to_land:
		if _since >= dash_time:
			_sweep_to_land = false
			_hit_arc()
	elif _since >= sweep_time:
		_sweeping = false
		return
	if not _sweep_to_land and player._lunge_left <= 0.0 and player._since_hurt > 0.15:
		player.lunge(_forward, 0.0, sweep_time - _since) # A bite doesn't get him out of it.


func _hit_arc() -> void:
	var stage := player.get_parent() as Node3D
	var feet := player.global_position + Vector3.DOWN * 0.25
	Swoosh.arc(stage, feet, _forward, sweep_reach + MeleeDistance.DWARF_RADIUS, sweep_angle)
	var hits := _sweep_targets(sweep_reach)
	for enemy in hits:
		_sweep_up(enemy)
	ActOneMediumSpider.hear_combat(player, hits)
	if _swept.is_empty():
		swept_air.emit()
	else:
		_heft = 1.0
		_bites = true
		Effects.play(stage, player.global_position, Effects.bonk(), 0.6, 3.0)


## Enemies, and the small eggs also while the axe doesn't go for them.
func _sweepable(distance: float) -> Array[Node3D]:
	var found := _enemies_within(distance)
	for egg: Node3D in get_tree().get_nodes_in_group(SmallEgg.GROUP):
		if not egg in found and distance_to_target(egg) <= distance and absf(egg.global_position.y + 0.35 - player.global_position.y) <= 1.6:
			found.append(egg)
	return found


func _sweep_targets(distance: float) -> Array[Node3D]:
	return _sweepable(distance).filter(func(enemy: Node3D) -> bool:
		var to := _flat_to(enemy)
		return (to.length() < 0.8 or rad_to_deg(to.angle_to(_forward)) <= sweep_angle / 2.0) \
				and not (enemy.has_method(&"is_newborn") and enemy.call(&"is_newborn")))


## Once each. What hatches from an egg on the way gets off this time.
func _sweep_up(enemy: Node3D) -> void:
	var id := enemy.get_instance_id()
	if _swept.has(id) or (enemy.has_method(&"is_newborn") and enemy.call(&"is_newborn")):
		return
	_swept[id] = true
	if enemy.is_in_group(&"enemies"):
		player.note_melee_attack()
	landing.emit(enemy)
	var stage := player.get_parent() as Node3D
	Effects.star(stage, enemy.global_position + Vector3.UP * 0.6, 0.8)
	var before: Variant = enemy.get(&"health")
	var damage := _roll_damage(sweep_damage)
	if enemy.has_method(&"take_sweep"):
		enemy.call(&"take_sweep", player.global_position, damage)
	else:
		enemy.call(&"take_hit", player.global_position, damage, strike_knockback, 1.0)
	player.report_attack(enemy, before, damage)


func _reach_now() -> float:
	return _strike_distance(_slashing)


func _next_reach() -> float:
	return _strike_distance(combo == 2)


func _strike_distance(slash: bool) -> float:
	return float(player.combat.melee) + range_bonus + (slash_bonus if slash else 0.0)


func damage_range() -> Vector2i:
	var lower := strike_damage if strike_damage_min < 0 else strike_damage_min
	var upper := strike_damage if strike_damage_max < 0 else strike_damage_max
	return Vector2i(mini(lower, upper), maxi(lower, upper))


func _roll_damage(nominal: int) -> int:
	var bounds := damage_range()
	return maxi(0, randi_range(bounds.x, bounds.y) + nominal - strike_damage)


func _face_target() -> void:
	var enemy := instance_from_id(_target_id) as Node3D if _target_id else null
	if enemy and _flat_to(enemy).length() > 0.05:
		_forward = _flat_to(enemy).normalized()


## Tracks the target within the travel budget, then hits once in range.
func _advance_attack(delta: float) -> void:
	var enemy := instance_from_id(_target_id) as Node3D
	if not player.combat.charge_enabled or not _is_targetable(enemy) \
			or not _clear_path(enemy) or player.state != Player.State.GROUND or not can_strike():
		_stop_approach()
		return
	_face_target()
	player.visual.rotation.y = atan2(-_forward.x, -_forward.z)
	var gap := distance_to_target(enemy) - _reach_now()
	if gap <= CONTACT_SLOP:
		var charged := _approach == Attack.CHARGE
		_stop_approach()
		_land(enemy, charged)
		return
	var moved := (player.global_position - _approach_last_at) * Vector3(1, 0, 1)
	_approach_travel_left -= moved.length()
	_approach_last_at = player.global_position
	_approach_time_left -= delta
	var step := minf(_approach_travel_left, minf(gap, charge_speed * delta))
	if step <= 0.0 or _approach_time_left <= 0.0:
		_stop_approach()
		return
	# The player spends one tick at half speed before the lunge is renewed.
	player.lunge(_forward, step * 2.0, delta * 2.0)
	_since = minf(_since, _wait_length * AxeSwing.WOUND)
	_wait = _wait_length - _since


func _stop_approach() -> void:
	if _approach == Attack.NONE:
		return
	_approach = Attack.NONE
	if player._lunge_left > 0.0:
		player._lunge_left = 0.0
		player.velocity = Vector3(0.0, player.velocity.y, 0.0)


func _is_targetable(enemy: Node3D) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.get(&"health") != 0 \
			and (enemy.is_in_group(&"enemies") or (cuts_wood and enemy.is_in_group(&"choppable"))) \
			and absf(enemy.global_position.y + 0.35 - player.global_position.y) <= 1.6 \
			and not (enemy.has_method(&"is_riding") and enemy.call(&"is_riding"))


func is_swinging() -> bool:
	return _wait > 0.0 and _since < 10.0


## He keeps turned to whom he hits, and walks instead of running meanwhile.
func wants_aim() -> bool:
	return is_swinging()


func can_aim() -> bool:
	return is_swinging()


func zooms() -> bool:
	return false


func aim_direction() -> Vector3:
	return _forward


func _land(struck_one: Node3D, charged := false) -> void:
	var hits: Array[Node3D] = [struck_one]
	if _slashing:
		hits = _enemies_within(_reach_now()).filter(func(enemy: Node3D) -> bool:
			return enemy == struck_one or rad_to_deg(_flat_to(enemy).angle_to(_forward)) <= slash_angle / 2.0)
	var stage := player.get_parent() as Node3D
	var side := AxeSwing.side(_kind)
	_bites = true
	for enemy in hits:
		if enemy.is_in_group(&"enemies"):
			player.note_melee_attack()
		landing.emit(enemy)
		# What a shield stops doesn't look like a hit: the enemy shows that itself.
		var guarded: bool = enemy.has_method(&"is_guarded") and enemy.call(&"is_guarded", player.global_position)
		if not guarded:
			Effects.star(stage, enemy.global_position + Vector3.UP * 0.6, 0.75 if _slashing else 0.55)
			if interrupts_windups and enemy.has_method(&"interrupt_windup"):
				enemy.call(&"interrupt_windup")
		var before: Variant = enemy.get(&"health")
		var damage := _roll_damage(slash_damage if _slashing else strike_damage)
		if enemy.has_method(&"take_hit"):
			var knockback := 0.0 if charged else slash_knockback if _slashing else strike_knockback
			enemy.call(&"take_hit", player.global_position, damage, knockback, side)
		else:
			enemy.call(&"take_blast", player.global_position, Splatter.Kind.CHOP, side)
			damage = -1
		if charged and enemy == struck_one and not guarded \
				and not enemy.is_queued_for_deletion() and enemy.is_in_group(&"enemies") \
				and not (enemy.has_method(&"is_pinned") and enemy.call(&"is_pinned")):
			_charge_impact(enemy)
		player.report_attack(enemy, before, 0 if guarded else damage, guarded)
	ActOneMediumSpider.hear_combat(player, hits)
	# The bonk climbs with the combo and ends on a deep one. A heavy one has a sound of its own.
	_heft = struck_one.get(&"heft") if struck_one.get(&"heft") != null else 1.0
	if _heft == 1.0:
		Effects.play(stage, struck_one.global_position, Effects.bonk(), [1.0, 1.2, 0.75][combo], 2.0)
	combo = (combo + 1) % 3 if slashes else 0
	_since_hit = 0.0


func _charge_impact(enemy: Node3D) -> void:
	var body_to_move := enemy as CharacterBody3D
	var distance: float = player.combat.displacement
	if body_to_move == null or distance <= 0.0:
		return
	var motion := _forward * distance
	var obstruction := KinematicCollision3D.new()
	if player.test_move(player.global_transform, motion, obstruction):
		distance = clampf(obstruction.get_travel().dot(_forward), 0.0, distance)
		if is_zero_approx(distance):
			return
		motion = _forward * distance
	var before := body_to_move.global_position
	body_to_move.move_and_collide(motion)
	var travel := (body_to_move.global_position - before) * Vector3(1, 0, 1)
	if not travel.is_zero_approx():
		player.move_and_collide(travel)


## A swing that hits nothing by itself, for a blow that something else deals, such as an
## execution. `length` is how many seconds it takes.
func swing_for_show(kind: AxeSwing.Kind, length: float) -> void:
	_kind = kind
	_forward = -player.visual.global_basis.z
	_start = _pose.towards(_pose, 0.0)
	_since = 0.0
	_wait_length = length
	_wait = length
	_slashing = false
	_stop_approach()
	_bites = false
	_asked = false
	_sweeping = false
	_sweep_to_land = false
	_charge = -1.0


## Lets go of the swing under way, for instance to roll. He can't strike for `time` seconds,
## but a click meanwhile is kept.
func break_off(time: float) -> void:
	_since = 100.0
	_wait = maxf(_wait, time) if keeps_recovery_on_roll and time > 0.0 else time
	_stop_approach()
	_bites = false
	_asked = false
	_asked_sweep = false
	_sweeping = false
	_sweep_to_land = false
	_charge = -1.0


## Prefer targets he can attack. If none are in range, still mark the best visible target.
func _pick() -> Node3D:
	var way := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	var strike_reach := _next_reach()
	var may_attack := can_strike()
	var best: Node3D = null
	var best_rank := INF
	target_attack = Attack.NONE
	for enemy: Node3D in _candidates():
		if not _is_targetable(enemy):
			continue
		var to := _flat_to(enemy)
		var distance := to.length()
		var off := rad_to_deg(to.angle_to(way))
		if off > lock_angle / 2.0 and distance > 0.7:
			continue
		var rank := distance + off / 30.0
		if enemy.get_instance_id() == _target_id:
			rank -= 0.8
		if (target_attack != Attack.NONE and rank >= best_rank) or not _clear_path(enemy):
			continue
		var attack := _attack_for(enemy, distance_to_target(enemy), strike_reach) if may_attack else Attack.NONE
		if attack != Attack.NONE or (target_attack == Attack.NONE and rank < best_rank):
			best_rank = rank
			best = enemy
			target_attack = attack
	return best


func _attack_range(strike_reach: float, attack: Attack) -> float:
	return float(player.combat.charge) if attack == Attack.CHARGE else strike_reach + float(player.combat.closeup_bonus)


func _attack_for(enemy: Node3D, distance: float, strike_reach: float) -> Attack:
	var gap := distance - strike_reach
	if gap <= 0.0:
		return Attack.MELEE
	if player.state != Player.State.GROUND or player._lunge_left > 0.0 or player.walk_speed <= 0.0 or charge_speed <= 0.0:
		return Attack.NONE
	if player.combat.closeup_enabled and distance <= _attack_range(strike_reach, Attack.CLOSEUP):
		return Attack.CLOSEUP if _can_get_to(enemy, gap) else Attack.NONE
	if player.combat.charge_enabled and player.melee_charge_wait <= 0.0 and enemy.is_in_group(&"enemies") \
			and distance <= _attack_range(strike_reach, Attack.CHARGE) + CONTACT_SLOP \
			and _can_get_to(enemy, gap):
		return Attack.CHARGE
	return Attack.NONE


## Check the path up to where the lunge brings the enemy into reach.
func _can_get_to(enemy: Node3D, run: float) -> bool:
	var way := _flat_to(enemy).normalized()
	var knees := player.global_position + Vector3.DOWN * 0.3
	for side: float in [-0.25, 0.25]:
		if not player.probe(knees + way.cross(Vector3.UP) * side, way * (run + 0.4)).is_empty():
			return false
	for i in ceili(run / 0.6) + 1:
		if player.probe(player.global_position + way * minf(0.6 * i + 0.5, run + 0.5), Vector3.DOWN * 1.5).is_empty():
			return false
	return true


func _candidates() -> Array[Node]:
	var candidates := get_tree().get_nodes_in_group(&"enemies")
	if cuts_wood:
		for thing in get_tree().get_nodes_in_group(&"choppable"):
			if not thing.is_in_group(&"enemies"):
				candidates.append(thing)
	return candidates


func _enemies_within(distance: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for enemy: Node3D in _candidates():
		if _is_targetable(enemy) and distance_to_target(enemy) <= distance and _clear_path(enemy):
			found.append(enemy)
	return found


func _flat_to(enemy: Node3D) -> Vector3:
	return (enemy.global_position - player.global_position) * Vector3(1, 0, 1)


func distance_to_target(enemy: Node3D) -> float:
	return MeleeDistance.between(player, enemy)


func marker_target() -> Node3D:
	return target


func _clear_path(enemy: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.global_position,
			enemy.global_position + Vector3.UP * 0.35, ROCK | TIMBER, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider == enemy or enemy.is_ancestor_of(hit.collider)


## His whole body goes with it: dwarf_walk.gd asks for the pose and puts the axe in his hand.
func _move() -> void:
	if _charge >= 0.0:
		return # _wind_up() says how he stands.
	if _sinking > 0.0 and _since > 10.0:
		_sinking -= get_physics_process_delta_time()
		_pose = _start.towards(_rest, smoothstep(0.0, 1.0, 1.0 - _sinking / SINK_TIME))
		return
	var share := _since / _wait_length
	var rested := (_since - _wait_length * AxeSwing.times(_kind)[3]) / AxeSwing.REST_TIME
	if rested >= 1.0:
		_pose = _rest
		return
	_pose = _swing_pose(minf(share, 1.0))
	if rested > 0.0:
		_pose = _pose.towards(_rest, smoothstep(0.0, 1.0, rested))
	if _bites and share >= AxeSwing.times(_kind)[1]:
		_bites = false
		Effects.freeze(get_tree(), bite_time * _heft * (1.6 if _slashing else 1.0))


func _swing_pose(share: float) -> AxeSwing:
	return AxeSwing.at(_kind, share, _start, body)


func pose() -> AxeSwing:
	return _pose


## Between swings it is wherever his arm carries it: dwarf_walk.gd says where that is, seen
## from his torso.
func carry(hand: Vector3, hold: Quaternion) -> void:
	_rest.hand = hand
	_rest.hold = hold


## Start the next wind-up at the shoulder, without the in-hand wrist rotation.
func sheathe(mount: Vector3, turn: Basis) -> void:
	_rest.hand = mount
	_rest.hold = turn.get_rotation_quaternion()


## Goes where his torso goes, like everything else he holds.
func follow(torso: Transform3D) -> void:
	transform = torso * Transform3D(Basis(_pose.hold), _pose.hand)


## Middle of each hand, seen from his middle, like the axe itself.
func right_hand() -> Vector3:
	return transform.origin


func left_hand(torso: Transform3D) -> Vector3:
	var flung := torso * Vector3(-0.62, 0.02 + 0.1 * _pose.tip, 0.16 * signf(_pose.twist) - 0.12)
	return flung.lerp(transform * Vector3(0.0, -0.17, 0.0), _pose.both)
