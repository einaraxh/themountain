class_name ActOneMediumSpider
extends BroodSpider
## Wanders near home, then creeps around the player until there's an opening.

const MeleeFlank := preload("res://scripts/melee_flank.gd")

const LISTENERS := &"act_one_medium_spiders"
const SNAP_REACH := 1.28
const SNAP_START_REACH := 1.58
const SNAP_STEP_SPEED := 4.7
const NIPS_BEFORE_HEAVY := 2
const SNAP_DAMAGE := 8.0
const SNAP_WINDUP := 0.20
const SNAP_LOCK_TIME := 0.055
const SNAP_BRACE_TIME := 0.065
const SNAP_EASE_TIME := 0.36
const STRIKE_THREAT := 45.0
const WOUNDED_THREAT := 35.0
const MELEE_DISTANCE := 3.0
const SQUAD_CHECK_FRAMES := 18
const IMPACT_STAGGER_TIME := 0.23
const IMPACT_STAGGER_HOLD := 0.055
const STAGGER_FULL := 100.0
const COILED: Array[float] = [1.25, -0.75, -1.75]

@export_group("Territory")
@export_range(0.5, 20.0) var stray_radius := 4.5
@export_range(1.0, 40.0) var pursuit_radius := 11.0
@export var lose_sight_delay := 1.7

@export_group("Impact Stagger")
## Scales damage as a percentage of max health into points on the stagger meter.
@export_range(0.1, 10.0, 0.1) var stagger_gain_multiplier := 3.5
@export_range(0.0, 5.0, 0.05) var stagger_decay_delay := 1.25
@export_range(0.0, 100.0, 1.0) var stagger_decay_rate := 40.0
## Resistance reduces the points added by future hits.
@export_range(0.0, 1.0, 0.01) var stagger_resistance_gain := 0.25
@export_range(0.0, 1.0, 0.01) var stagger_resistance_cap := 0.50
@export_range(0.0, 5.0, 0.05) var stagger_resistance_delay := 1.0
@export_range(0.0, 1.0, 0.005) var stagger_resistance_decay := 0.05

var threat := 0.0
var _stagger_meter := 0.0
var _stagger_decay_at := 0.0
var _stagger_resistance := 0.0
var _stagger_resistance_decay_at := 0.0
var _attention := 0.0
var _visible := false
var _last_contact := Vector3.ZERO
var _wander_goal := Vector3.INF
var _next_attack_at := 0.0
var _next_snap_at := 0.0
var _nips_since_heavy := 0
var _snapping := false
var _nip_pose := 0.0
var _changed_retreat_side := false
var _crowded := false
var _flank := Vector3.ZERO
var _next_crowd_check := 0.0
var _step_phase := 0.0
var _prey_motion := Vector3.ZERO
var _flank_side := 0
var _flank_route := PackedVector3Array()
var _flank_center := Vector3.ZERO
var _flank_back := Vector3.ZERO
var _flank_blocked := 0.0


func mob_state_name() -> String:
	var label := super()
	match mode:
		Mode.ASLEEP:
			label = "Wander"
		Mode.HOMEWARD:
			label = "Returning Home"
		Mode.STALK:
			if _flank_side != 0:
				label = "Flank Left" if _flank_side > 0 else "Flank Right"
			else:
				label = "Investigate" if not _visible else "Flank" if _crowded else "Stalk"
		Mode.WIND_UP:
			if _snapping:
				label = "Nip Windup"
			else:
				label = "Heavy Bite Windup"
		Mode.RETREAT:
			if _nip_pose > 0.85:
				label = "Nip"
	return "%s · Threat %d · Stagger %d/100 · Resist %d%% · Home %.1f m" % [
			label, roundi(threat), floori(_stagger_meter), roundi(_stagger_resistance * 100.0), _flat_to(home).length()]


func _ready() -> void:
	patience = -1
	stagger_time = 0.0
	super()
	home = global_position
	leash = pursuit_radius if leash <= 0.0 else minf(leash, pursuit_radius)
	add_to_group(LISTENERS)
	_go(Mode.ASLEEP, randf_range(0.3, 0.9))


func _build() -> void:
	var looks := BroodBody.new(kind, visual, true)
	_body = looks.body
	_head = looks.head
	_legs = looks.legs


## A swing and all of its impacts are one event. Each listener reacts to the closest
## relevant part of it. A spider struck itself gets threat from the damage instead.
static func hear_combat(who: Player, struck: Array[Node3D], hear_weapon := true) -> void:
	for spider: ActOneMediumSpider in who.get_tree().get_nodes_in_group(LISTENERS):
		if spider.prey != who or spider.health <= 0 or spider.is_queued_for_deletion() or spider in struck:
			continue
		var amount := spider._heard_at(who.global_position, 3.2, 10.0) if hear_weapon else 0.0
		var at := who.global_position
		for enemy in struck:
			var impact := enemy.global_position + Vector3.UP * 0.4
			var heard := spider._heard_at(impact, 6.0, 15.0)
			if heard > amount:
				amount = heard
				at = impact
		if amount > 0.0:
			spider._notice_noise(at, amount)


func _heard_at(at: Vector3, reach: float, amount: float) -> float:
	var distance := global_position.distance_to(at)
	if distance >= reach:
		return 0.0
	var audible := 1.0 if _clear_to(at) else 0.2
	return amount * (1.0 - distance / reach) * audible


func _notice_noise(at: Vector3, amount: float) -> void:
	if _flat_between(at, home) > leash:
		return
	threat = minf(threat + amount, 100.0)
	if _visible:
		return
	_remember_contact(at)
	_attention = maxf(_attention, lose_sight_delay)
	alert()


func _remember_contact(at: Vector3) -> void:
	if _flat_between(at, _last_contact) > 0.8:
		_way.clear()
	_last_contact = at


func alert() -> void:
	if mode in [Mode.ASLEEP, Mode.HOMEWARD] and _attention > 0.0:
		_stalk(0.0)


func _go(next: Mode, time: float) -> void:
	if mode != next:
		_way.clear()
	_snapping = false
	if next in [Mode.ASLEEP, Mode.HOMEWARD, Mode.PINNED, Mode.FLIPPED, Mode.STAGGER]:
		_clear_flank()
	if next == Mode.HOMEWARD:
		_nips_since_heavy = 0
	super(next, time)


func _physics_process(delta: float) -> void:
	if _age >= _stagger_decay_at:
		_stagger_meter = move_toward(_stagger_meter, 0.0, stagger_decay_rate * delta)
	if _age >= _stagger_resistance_decay_at:
		_stagger_resistance = move_toward(_stagger_resistance, 0.0, stagger_resistance_decay * delta)
	var distance := _flat_to(prey.global_position).length()
	var above := prey.global_position.y - Player.HALF_HEIGHT - global_position.y
	var sight_range := notice_range + (1.2 if _visible else 0.0)
	_visible = prey.health > 0 and not _is_too_far_off() and distance <= sight_range \
			and absf(above) < 2.0 and _clear_to(prey.global_position)
	if _visible:
		var motion := prey.get_real_velocity() * Vector3(1, 0, 1)
		_prey_motion = _prey_motion.lerp(motion.limit_length(7.0), 1.0 - exp(-16.0 * delta))
		_remember_contact(prey.global_position)
		_attention = lose_sight_delay
		var proximity := 1.0 - clampf(distance / maxf(notice_range, 0.1), 0.0, 1.0)
		threat = minf(threat + lerpf(3.0, 35.0, pow(proximity, 1.5)) * delta, 100.0)
		alert()
		if Engine.get_physics_frames() % SQUAD_CHECK_FRAMES == 0:
			_coordinate_flanks()
	else:
		_prey_motion = Vector3.ZERO
		_crowded = false
		_next_crowd_check = 0.0
		_attention = maxf(_attention - delta, 0.0)
		if _attention <= 0.0:
			var floor_threat := WOUNDED_THREAT if health * 2 <= full_health else 0.0
			threat = maxf(floor_threat, threat - 11.0 * delta)
	super(delta)


func _roam_velocity(way: Vector3, distance: float, above: float, pace: float, delta: float) -> Vector3:
	if mode == Mode.ASLEEP:
		return _wander(pace, delta)
	if mode == Mode.HOMEWARD:
		return _return_home(pace, delta)
	if _hopping > 0.0 or not is_on_floor():
		return Vector3(velocity.x, 0, velocity.z)
	if prey.health <= 0 or _is_too_far_off() or _attention <= 0.0:
		_go(Mode.HOMEWARD, 0.0)
		return _return_home(pace, delta)
	if _flank_side != 0:
		if _visible:
			_update_crowd(way)
		var flank := _move_on_flank(way, distance, above, pace, delta)
		if flank.is_finite():
			return flank
	if not _visible:
		if mode == Mode.CLOSE_IN:
			_stalk(0.3)
		if _flat_to(_last_contact).length_squared() < 0.16:
			return _safe_velocity(_heading.rotated(Vector3.UP, _side * PI / 2.0), 0.9 * pace, leash)
		return _travel_to(_last_contact, 1.9 * pace, leash, delta)

	_update_crowd(way)
	if mode == Mode.CLOSE_IN:
		return _close_in(way, distance, above, pace, delta)
	_turn(way, delta, 8.0)
	if _try_bite(distance, above, way, _left <= 0.0):
		return Vector3.ZERO
	if not _crowded and threat >= 25.0 and _left <= 0.0 and absf(above) <= 1.0 \
			and distance <= lerpf(3.8, 5.5, threat / 100.0) and _may_attack():
		_go(Mode.CLOSE_IN, lerpf(0.9, 1.2, threat / 100.0))
	return _stalk_round(way, distance, pace)


func _stalk(_time: float) -> void:
	_blows = 0
	_go(Mode.STALK, randf_range(1.1, 1.6) * lerpf(1.0, 0.22, threat / 100.0))


func _wander(pace: float, delta: float) -> Vector3:
	if _wander_goal.is_finite():
		if _flat_to(_wander_goal).length_squared() > 0.16 and _left > 0.0:
			return _travel_to(_wander_goal, 1.45 * pace, minf(stray_radius, leash), delta)
		_wander_goal = Vector3.INF
		_left = randf_range(0.4, 1.1)
	if _left <= 0.0 and is_on_floor():
		var radius := minf(stray_radius, leash) * randf_range(0.35, 0.85)
		_wander_goal = home + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * radius
		_way.clear()
		_left = 4.0
	return Vector3.ZERO


func _return_home(pace: float, delta: float) -> Vector3:
	var distance := _flat_to(home).length()
	if distance < 0.75:
		_wander_goal = Vector3.INF
		_go(Mode.ASLEEP, 0.5)
		return Vector3.ZERO
	return _travel_to(home, 2.65 * pace, leash, delta)


func _travel_to(at: Vector3, speed: float, radius: float, delta: float) -> Vector3:
	if _flat_to(at).length_squared() < 0.16:
		return Vector3.ZERO
	var step := _way_to(at, delta).normalized()
	if step.is_zero_approx():
		return Vector3.ZERO
	var wanted := _safe_velocity(step, speed, radius)
	if wanted.is_zero_approx():
		for side: float in [_side, -_side]:
			wanted = _safe_velocity(step.rotated(Vector3.UP, side * PI / 3.0), speed, radius)
			if not wanted.is_zero_approx():
				break
	if not wanted.is_zero_approx():
		var heading := wanted.normalized()
		_turn(heading, delta, 7.0)
		# Plant and turn before setting off in a new direction.
		if _heading.dot(heading) >= 0.45:
			return wanted
	return Vector3.ZERO


func _stalk_round(way: Vector3, distance: float, pace: float) -> Vector3:
	var heat := threat / 100.0
	var ring := lerpf(3.7, 1.75, heat) + (0.6 if _crowded else 0.0)
	var to_intercept := way * distance + _intercept_lead(distance)
	var inward := to_intercept.normalized() * clampf((to_intercept.length() - ring) * 0.95, -1.45, 2.6)
	var tangent := way.rotated(Vector3.UP, _side * PI / 2.0)
	if _crowded:
		var flank_angle := (-way).signed_angle_to(_flank, Vector3.UP)
		var drift_angle := sin(_age * 2.4) * 0.24
		tangent = way.rotated(Vector3.UP, PI / 2.0) * clampf(-(flank_angle + drift_angle) * 2.0, -1.0, 1.0)
	var scuttle := lerpf(0.48 + 0.52 * smoothstep(-0.65, 0.65, sin(_age * 5.0)), 1.0, heat * 0.65)
	var speed := lerpf(2.4, 4.65, heat) * pace * scuttle
	var drift := _safe_velocity(_apart((inward + tangent).limit_length(1.0)), speed, leash)
	if not drift.is_zero_approx():
		return drift
	drift = _safe_velocity(_apart((inward - tangent).limit_length(1.0)), speed, leash)
	if not drift.is_zero_approx():
		_side = -_side
		return drift
	return _safe_velocity(_apart(inward.limit_length(1.0)), speed, leash)


func _close_in(way: Vector3, distance: float, above: float, pace: float, delta: float) -> Vector3:
	_turn(way, delta, 10.0)
	if _try_bite(distance, above, way, true):
		return Vector3.ZERO
	if _crowded or _left <= 0.0 or absf(above) > 1.0:
		_stalk(0.3)
		return _stalk_round(way, distance, pace)
	if distance <= SNAP_REACH:
		var step := _prey_motion.slide(way).limit_length(2.0) * 0.5
		if step.length_squared() < 0.16:
			step = way.rotated(Vector3.UP, _side * PI / 2.0)
		return _safe_velocity(_apart(step), 2.1 * pace, leash)
	var fleeing := maxf(_prey_motion.dot(way), 0.0)
	var speed := minf(lerpf(3.6, 7.3, threat / 100.0), 2.7 + (distance - SNAP_REACH) * 4.0 + fleeing * 0.44)
	var lead := (way * distance + _intercept_lead(distance)).normalized()
	var wanted := _safe_velocity(_apart(lead), speed * pace, leash)
	if wanted.is_zero_approx():
		wanted = _safe_velocity(_apart(way), speed * pace, leash)
	if wanted.is_zero_approx():
		_stalk(0.3)
	return wanted


func _intercept_lead(distance: float) -> Vector3:
	var horizon := clampf(distance / 11.0, 0.1, 0.32)
	return (_prey_motion * horizon).limit_length(minf(1.45, distance * 0.55))


func _coordinate_flanks() -> void:
	var squad: Array[ActOneMediumSpider] = []
	var has_leader := false
	for spider: ActOneMediumSpider in get_tree().get_nodes_in_group(LISTENERS):
		if spider.prey != prey or spider.health <= 0 or spider.is_queued_for_deletion() \
				or spider._is_too_far_off() or spider._attention <= 0.0:
			continue
		if spider._visible and not has_leader:
			if spider != self:
				return # The first member with sight makes the decision for the group.
			has_leader = true
		squad.append(spider)

	var point: ActOneMediumSpider
	var point_score := INF
	for spider in squad:
		if not spider._visible or spider.mode in [Mode.PINNED, Mode.FLIPPED, Mode.TUMBLE, Mode.STAGGER]:
			continue
		var score := spider._flat_to(prey.global_position).length()
		if spider._flank_side != 0:
			score += 4.0
		elif spider.is_attacking():
			score -= 3.0
		if score < point_score:
			point = spider
			point_score = score

	var slots := 0
	for spider in squad:
		if spider != point and (spider._visible or spider._flank_side != 0) \
				and spider.mode in [Mode.STALK, Mode.CLOSE_IN, Mode.RETREAT]:
			slots += 1
	var assigned := _assign_flanks(squad, point, mini(slots, 2 if squad.size() >= 4 else 1))
	for spider in squad:
		if spider not in assigned:
			spider._clear_flank()


func _assign_flanks(squad: Array[ActOneMediumSpider], point: ActOneMediumSpider, slots: int) -> Array[ActOneMediumSpider]:
	var assigned: Array[ActOneMediumSpider] = []
	if point == null or slots == 0:
		return assigned
	var center := prey.global_position + _intercept_lead(3.0) * 0.65 - Vector3.UP * Player.HALF_HEIGHT
	var back := Vector3.BACK.rotated(Vector3.UP, prey.camera_yaw)
	var sides: Array[int] = [1, -1]

	for slot in slots:
		var best: ActOneMediumSpider
		var best_side := 0
		var best_route := PackedVector3Array()
		var best_score := INF
		for spider in squad:
			if spider == point or spider in assigned or spider.mode not in [Mode.STALK, Mode.CLOSE_IN, Mode.RETREAT]:
				continue
			for side in sides:
				if not spider._visible and spider._flank_side != side:
					continue
				var route := spider._route_for_flank(center, back, side)
				if route.is_empty():
					continue
				var score := Spider._flat_between(spider.global_position, route[0])
				for i in range(1, route.size()):
					score += Spider._flat_between(route[i - 1], route[i])
				if side == spider._flank_side:
					score -= 2.5 # Let a spider finish its route as the fight shifts.
				if score < best_score:
					best = spider
					best_side = side
					best_route = route
					best_score = score
		if best == null:
			break
		if best._visible and (best_side != best._flank_side or best_route != best._flank_route):
			best._flank_center = center
			best._flank_back = back
			best._flank_blocked = 0.0
		best._flank_side = best_side
		best._flank_route = best_route
		assigned.append(best)
		sides.erase(best_side)
	return assigned


func _route_for_flank(center: Vector3, back: Vector3, side: int) -> PackedVector3Array:
	if _flank_side == side and _flank_blocked < 0.4 and (not _visible \
			or (_flat_between(center, _flank_center) < 1.1 and back.dot(_flank_back) > 0.7)):
		return _flank_route
	if not _visible:
		return PackedVector3Array()
	return MeleeFlank.route(self, prey, center, back, side)


func _clear_flank() -> void:
	_flank_side = 0
	_flank_route.clear()
	_flank_blocked = 0.0


func _move_on_flank(way: Vector3, distance: float, above: float, pace: float, delta: float) -> Vector3:
	if _visible:
		_turn(way, delta, 10.0)
		if _try_bite(distance, above, way, false):
			return Vector3.ZERO
	while _flank_route.size() > 1 and _flat_to(_flank_route[0]).length_squared() < 0.42:
		_flank_route.remove_at(0)
	if _flank_route.is_empty():
		return Vector3.INF
	var step := _flat_to(_flank_route[0])
	if not _visible and step.length_squared() > 0.03:
		_turn(step.normalized(), delta, 7.0)
	var behind := _visible and (-way).dot(Vector3.BACK.rotated(Vector3.UP, prey.camera_yaw)) > 0.45
	if behind and _flank_route.size() == 1 and step.length() < 1.25:
		if mode == Mode.CLOSE_IN:
			return _close_in(way, distance, above, pace, delta)
		if not _crowded and _left <= 0.0 and threat >= 25.0 and absf(above) <= 1.0 and _may_attack():
			_go(Mode.CLOSE_IN, 0.9)
			return _close_in(way, distance, above, pace, delta)
		step += way.rotated(Vector3.UP, PI / 2.0) * sin(_age * 3.2) * 0.4
	elif mode == Mode.CLOSE_IN:
		_stalk(0.0)
	var speed := lerpf(3.5, 6.0, threat / 100.0) * pace
	var movement := _safe_velocity(_apart(step.limit_length(1.0)), speed, leash)
	if movement.is_zero_approx() and step.length_squared() > 0.55:
		_flank_blocked += delta
		return Vector3.INF
	_flank_blocked = 0.0
	return movement


func _turn(way: Vector3, delta: float, speed: float) -> void:
	# Slerping near 180 degrees in the inherited turn can snap to the new heading.
	var yaw := atan2(-_heading.x, -_heading.z)
	var goal := atan2(-way.x, -way.z)
	_heading = Vector3.FORWARD.rotated(Vector3.UP, rotate_toward(yaw, goal, speed * delta))


func _update_crowd(way: Vector3) -> void:
	if _age < _next_crowd_check:
		return
	_next_crowd_check = _age + 0.16
	var active := 0
	var left := 0.0
	var right := 0.0
	var occupied := Vector3.ZERO
	var sideways := way.rotated(Vector3.UP, PI / 2.0)
	for other: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		if other == self or other.is_queued_for_deletion():
			continue
		var offset := other.global_position - prey.global_position
		if absf(offset.y) > 1.6 or offset.length_squared() > MELEE_DISTANCE * MELEE_DISTANCE:
			continue
		if other.has_method(&"is_pressuring_melee") and other.call(&"is_pressuring_melee", prey):
			active += 1
			occupied += Vector3(offset.x, 0, offset.z).normalized()
			var side := offset.dot(sideways)
			left += maxf(-side, 0.0)
			right += maxf(side, 0.0)
	if active >= 2 and not _crowded:
		if absf(left - right) > 0.2:
			_side = 1.0 if left > right else -1.0
		var on_this_side := (-way).rotated(Vector3.UP, -_side * PI / 2.0)
		_flank = -occupied.normalized() if occupied.length() > 0.6 else on_this_side
	_crowded = active >= 2


func _may_attack() -> bool:
	if _age < _next_attack_at or _hopping > 0.0 or not is_on_floor():
		return false
	for spider: ActOneMediumSpider in get_tree().get_nodes_in_group(LISTENERS):
		if spider != self and spider.prey == prey and not spider.is_queued_for_deletion() \
				and spider.is_attacking() and spider.global_position.distance_squared_to(global_position) < 144.0:
			return false
	return super()


func _try_bite(distance: float, above: float, way: Vector3, opening: bool) -> bool:
	if distance > snap_range or absf(above) > 1.0 or _heading.dot(way) <= 0.65:
		return false
	if distance <= SNAP_START_REACH and absf(above) <= 0.75:
		if _age >= _next_snap_at and prey.can_be_hit(Player.Hit.LIGHT) and _may_attack():
			_go(Mode.WIND_UP, SNAP_WINDUP)
			_snapping = true
			_aim = Vector3.ZERO
			return true
	elif opening and not _crowded and threat >= 25.0 and _nips_since_heavy >= NIPS_BEFORE_HEAVY \
			and _ground_ahead(way, 0.85) and _may_attack():
		_nips_since_heavy = 0
		_charging = false
		_wind_up()
		return true
	return false


func _windup_velocity(to: Vector3, distance: float, delta: float) -> Vector3:
	if not _snapping:
		return super(to, distance, delta)
	var tracking := _left > SNAP_LOCK_TIME
	if tracking and distance > 0.05:
		var lead := (_prey_motion * 0.11).limit_length(minf(0.58, distance * 0.5))
		_turn((to + lead).normalized(), delta, 15.0)
	elif not tracking and _aim == Vector3.ZERO:
		_aim = _heading
		_call()
	if _left > SNAP_WINDUP - SNAP_BRACE_TIME:
		return Vector3.ZERO
	if _left > 0.0:
		var way := _heading if tracking else _aim
		var step_speed := minf(SNAP_STEP_SPEED, maxf(distance - 0.82, 0.0) / delta)
		var wanted := _safe_velocity(way, step_speed, leash)
		var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(wanted, 85.0 * delta)
		velocity = Vector3(flat.x, velocity.y, flat.z)
		return wanted

	var above := prey.global_position.y - Player.HALF_HEIGHT - global_position.y
	var in_arc := distance < 0.05 or _aim.dot(to / distance) > 0.65
	if is_on_floor() and distance <= SNAP_REACH and absf(above) <= 0.75 and in_arc \
			and not _is_too_far_off() and _clear_to(prey.global_position):
		prey.take_bite(global_position, SNAP_DAMAGE, Player.Hit.LIGHT)
	_nips_since_heavy = mini(_nips_since_heavy + 1, NIPS_BEFORE_HEAVY)
	_next_snap_at = _age + lerpf(0.95, 0.52, threat / 100.0)
	_begin_retreat()
	return Vector3.ZERO


func _bite(distance: float, above: float) -> void:
	if not _hurt_him and not _is_too_far_off() and _clear_to(prey.global_position):
		super(distance, above)


func _finish_bite() -> void:
	_begin_retreat(0.0)


func _begin_retreat(nip_pose := 1.0) -> void:
	var recovery := lerpf(0.48, 0.22, threat / 100.0)
	_next_attack_at = _age + recovery + 0.13
	_nip_pose = nip_pose
	_changed_retreat_side = false
	_go(Mode.RETREAT, recovery)


func _retreat_velocity(way: Vector3) -> Vector3:
	var angle := lerpf(0.60, 1.1, threat / 100.0)
	var step := -way.rotated(Vector3.UP, _side * angle)
	var wanted := _safe_velocity(_apart(step), 3.7, leash)
	if wanted.is_zero_approx() and not _changed_retreat_side:
		_changed_retreat_side = true
		_side = -_side
		step = -way.rotated(Vector3.UP, _side * angle)
		wanted = _safe_velocity(_apart(step), 3.7, leash)
	if wanted.is_zero_approx():
		return _safe_velocity(way.rotated(Vector3.UP, _side * PI / 2.0), 2.4, leash)
	return wanted


func _safe_velocity(step: Vector3, speed: float, radius: float) -> Vector3:
	if step.length_squared() < 0.01:
		return Vector3.ZERO
	var ahead := step.normalized() * 0.78
	var from_home := -_flat_to(home)
	if (from_home + ahead).length() > radius and from_home.dot(ahead) >= 0.0:
		return Vector3.ZERO
	if not _can_go(ahead / 1.2) or not _ground_ahead(ahead.normalized(), ahead.length()):
		return Vector3.ZERO
	return step * speed


func _ground_ahead(way: Vector3, reach: float) -> bool:
	var from := global_position + way * reach + Vector3.UP * 0.5
	var hit := prey.probe(from, Vector3.DOWN * 1.25)
	return not hit.is_empty() and (hit.normal as Vector3).y >= 0.5


func _clear_to(at: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.4
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, at, 13, [prey.get_rid()])).is_empty()


func _rear_up() -> void:
	if not _snapping:
		super()


func _react_to_hit(away: Vector3, _hard: bool, leg_damage: int, damage_taken: int) -> void:
	if mode == Mode.STAGGER:
		_roll_speed = 0.0
		return # Further hits still deal damage. Let the stagger finish on schedule.
	if damage_taken > 0 and is_on_floor() and mode not in [Mode.TUMBLE, Mode.FLIPPED, Mode.POUNCE]:
		var damage_share := float(damage_taken) / full_health
		_stagger_meter += STAGGER_FULL * damage_share * stagger_gain_multiplier * (1.0 - _stagger_resistance)
		_stagger_decay_at = _age + stagger_decay_delay
		if _stagger_meter >= STAGGER_FULL:
			_start_impact_stagger()
			return
	# Keep the normal hit feedback while the stagger meter builds.
	super(away, false, leg_damage, damage_taken)


func _start_impact_stagger() -> void:
	_stagger_meter = 0.0
	_stagger_resistance = minf(_stagger_resistance + stagger_resistance_gain, stagger_resistance_cap)
	_stagger_resistance_decay_at = _age + stagger_resistance_delay
	threat = 100.0
	_go(Mode.STAGGER, IMPACT_STAGGER_TIME)
	velocity = Vector3.ZERO
	_roll_speed = 0.0
	_nip_pose = 0.0
	_impact_stagger_pose(1.0)
	visual.reset_physics_interpolation()
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.screech(), 1.55, -4.0)


func _impact_stagger_pose(share: float) -> void:
	_pitch = 0.63 * share
	visual.rotation.x = _pitch
	visual.rotation.z = _roll
	visual.position = (Vector3.UP * 0.12 - _heading * 0.18) * share * _size
	for i in _legs.size():
		var leg := _legs[i]
		if not leg:
			continue
		var side := float(leg.get_meta(&"side"))
		var fan := side * deg_to_rad(float(leg.get_meta(&"fan")))
		var front := i % 4 < 2
		leg.rotation.y = fan + side * (0.32 if front else -0.20) * share
		leg.rotation.z = side * (0.68 if front else -0.14) * share
		BroodBody.bend(leg, COILED, (0.55 if front else 0.18) * share)


func _pose_body(delta: float, speed: float) -> void:
	var previous_yaw := visual.rotation.y
	super(delta, speed)
	if mode == Mode.STAGGER:
		var share := smoothstep(0.0, IMPACT_STAGGER_TIME - IMPACT_STAGGER_HOLD, _left)
		_impact_stagger_pose(share)
		return
	if is_on_floor() and (mode in [Mode.ASLEEP, Mode.HOMEWARD, Mode.STALK, Mode.CLOSE_IN, Mode.RETREAT] or _snapping):
		_step_legs(delta, previous_yaw)
	if _snapping:
		var pull := smoothstep(0.0, 0.75, 1.0 - _left / SNAP_WINDUP)
		visual.position -= _heading * 0.13 * pull
		visual.rotation.x = lerpf(visual.rotation.x, 0.25, pull)
		for leg in _legs:
			if leg:
				BroodBody.bend(leg, COILED, 0.55 * pull)
	elif _nip_pose > 0.0:
		BroodBody.pose_nip(visual, _legs, _heading, smoothstep(0.0, 1.0, _nip_pose))
		_nip_pose = move_toward(_nip_pose, 0.0, delta / SNAP_EASE_TIME)
	else:
		for leg in _legs:
			if leg:
				BroodBody.bend(leg, COILED, 0.0)


func _step_legs(delta: float, previous_yaw: float) -> void:
	var yaw := visual.rotation.y
	var motion := get_real_velocity().rotated(Vector3.UP, -yaw)
	motion.y = 0.0
	var turn := angle_difference(previous_yaw, yaw) / delta
	_step_phase += delta * (motion.length() * 6.0 + absf(turn) * 2.1)
	var attentive := mode != Mode.ASLEEP and mode != Mode.HOMEWARD
	for i in _legs.size():
		var leg := _legs[i]
		if not leg:
			continue
		var side := float(leg.get_meta(&"side"))
		var fan := side * deg_to_rad(float(leg.get_meta(&"fan")))
		var contact := Vector3(side * 0.55, 0.0, -0.4 + (i % 4) * 0.27)
		var step := motion + Vector3.UP.cross(contact) * turn
		var sweep := step.dot(Vector3.BACK.rotated(Vector3.UP, fan)) * side
		var phase := _step_phase + PI * ((i % 2) + (1 if i >= 4 else 0))
		var lift := minf(step.length() * 0.17, 0.65) * maxf(cos(phase), 0.0)
		var adjust := maxf(sin(_age * (5.0 if attentive else 2.1) + i * 2.4) - 0.5, 0.0)
		var fidget := adjust * (0.23 if attentive else 0.09)
		leg.rotation.y = fan - sin(phase) * clampf(sweep * 0.13, -0.52, 0.52)
		leg.rotation.z = side * (lift + fidget)


func startle(from: Vector3) -> void:
	if is_roaming() and is_on_floor():
		var away := -_flat_to(from).normalized()
		velocity = _safe_velocity(away, 4.0, leash) + Vector3.UP * 2.8
		_hopping = 0.36
	_next_attack_at = maxf(_next_attack_at, _age + 0.45)
	_notice_noise(from, 25.0)


func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, how := Splatter.Kind.CHOP) -> void:
	var before := health
	super(from, damage, knockback, swing, how)
	if health > 0 and health < before:
		_hit_raises_threat(from)


func take_bolt(bolt: Rebar, way: Vector3) -> void:
	var before := health
	super(bolt, way)
	if health > 0 and health < before:
		_hit_raises_threat(global_position - way * 2.0)


func _hit_raises_threat(from: Vector3) -> void:
	if _flat_between(from, home) <= leash:
		_notice_noise(from, STRIKE_THREAT)
	else:
		threat = minf(threat + STRIKE_THREAT, 100.0)
	_next_snap_at = maxf(_next_snap_at, _age + 0.35)
	if mode == Mode.RETREAT:
		_stalk(0.0)
