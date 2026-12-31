class_name ActOneMediumSpider
extends BroodSpider
## Circles for an opening, snaps at close range, or rears up for a committed bite.

const LISTENERS := &"act_one_medium_spiders"
const SNAP_REACH := 1.15
const SNAP_DAMAGE := 8.0
const SNAP_COOLDOWN := 1.0
const SNAP_EASE_TIME := 0.4
const STRIKE_THREAT := 45.0
const WOUNDED_THREAT := 35.0

var threat := 0.0
var _quiet_for := 0.0
var _next_attack_at := 0.0
var _next_snap_at := 0.0
var _snap_spent := false
var _nip_pose := 0.0
var _changed_retreat_side := false


func mob_state_name() -> String:
	if mode == Mode.RETREAT and _nip_pose > 0.7:
		return "Snap"
	return super()


func _ready() -> void:
	patience = -1
	super()
	add_to_group(LISTENERS)
	if waits:
		_go(Mode.ASLEEP, 1.0)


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
		for enemy in struck:
			amount = maxf(amount, spider._heard_at(enemy.global_position + Vector3.UP * 0.4, 6.0, 15.0))
		if amount > 0.0:
			spider._raise_threat(amount)


func _heard_at(at: Vector3, reach: float, amount: float) -> float:
	var distance := global_position.distance_to(at)
	if distance >= reach:
		return 0.0
	var audible := 1.0 if _clear_to(at) else 0.2
	return amount * (1.0 - distance / reach) * audible


func _raise_threat(amount: float) -> void:
	threat = minf(threat + amount, 100.0)
	_quiet_for = 3.0
	if not _is_too_far_off():
		alert()
		if mode == Mode.STALK:
			_left = minf(_left, lerpf(1.6, 0.25, threat / 100.0))


func _physics_process(delta: float) -> void:
	_quiet_for -= delta
	if _quiet_for <= 0.0:
		threat = move_toward(threat, WOUNDED_THREAT if health * 2 <= full_health else 0.0, 11.0 * delta)
	if _snap_spent and _flat_to(prey.global_position).length_squared() > pow(SNAP_REACH + 0.2, 2.0):
		_snap_spent = false
	if mode == Mode.STALK and not _wall and not _is_too_far_off():
		_left -= delta * threat * 0.016
		if _can_snap():
			_snap()
	super(delta)


func _stalk(_time: float) -> void:
	var wait := randf_range(1.25, 2.0) * lerpf(1.0, 0.45, threat / 100.0)
	_blows = 0
	_go(Mode.STALK, wait)


func _stalk_round(way: Vector3, distance: float, pace: float) -> Vector3:
	if _hopping > 0.0:
		return Vector3(velocity.x, 0, velocity.z)
	var ring := lerpf(3.2, 2.15, threat / 100.0)
	var inward := way * clampf(distance - ring, -1.35, 2.2)
	var tangent := way.rotated(Vector3.UP, _side * PI / 2.0)
	var step := (inward + tangent).normalized()
	if not _can_go(step):
		step = (inward - tangent).normalized()
		if not _can_go(step):
			return Vector3.ZERO
		_side = -_side
	var scuttle := 0.55 if sin(_age * 5.0) < -0.5 else 1.0
	return _apart(step) * circle_speed * pace * scuttle


func _may_attack() -> bool:
	if _age < _next_attack_at or _hopping > 0.0 or not is_on_floor():
		return false
	for spider: ActOneMediumSpider in get_tree().get_nodes_in_group(LISTENERS):
		if spider != self and spider.prey == prey and not spider.is_queued_for_deletion() \
				and spider.is_attacking() and spider.global_position.distance_squared_to(global_position) < 144.0:
			return false
	return super()


func is_attacking() -> bool:
	return super() or (mode == Mode.RETREAT and _nip_pose > 0.7)


func _can_snap() -> bool:
	if _snap_spent or _age < _next_snap_at or not prey.can_be_hit(Player.Hit.LIGHT):
		return false
	var to := _flat_to(prey.global_position)
	var above := prey.global_position.y - Player.HALF_HEIGHT - global_position.y
	return to.length_squared() <= SNAP_REACH * SNAP_REACH and absf(above) <= 0.75 \
			and _heading.dot(to.normalized()) > 0.65 and _may_attack() and _clear_to(prey.global_position)


func _snap() -> void:
	_charging = false
	var to := _flat_to(prey.global_position)
	_heading = to.normalized() if to.length_squared() > 0.0025 else _heading
	prey.take_bite(global_position, SNAP_DAMAGE, Player.Hit.LIGHT)
	_snap_spent = true
	_next_snap_at = _age + SNAP_COOLDOWN
	_next_attack_at = _age + 0.75
	_nip_pose = 1.0
	_changed_retreat_side = false
	_go(Mode.RETREAT, 0.42)
	var off := -_heading.rotated(Vector3.UP, _side * 0.60)
	if _can_back_off(off):
		velocity = off * 4.5


func _attack(distance: float, above: float) -> void:
	if absf(above) > 1.0 or distance > 5.5 or not _clear_to(prey.global_position):
		_left = 0.3
		return
	_charging = false
	if distance <= snap_range:
		_wind_up()
	else:
		_go(Mode.CLOSE_IN, 0.9)


func _wind_up() -> void:
	var above := prey.global_position.y - Player.HALF_HEIGHT - global_position.y
	if prey.health <= 0.0 or absf(above) > 1.0 or not _clear_to(prey.global_position):
		_stalk(0.0)
		return
	super()


func _bite(distance: float, above: float) -> void:
	if not _hurt_him and _clear_to(prey.global_position):
		super(distance, above)


func _finish_bite() -> void:
	_stalk(0.0)


func _pose_body(delta: float, speed: float) -> void:
	super(delta, speed)
	if _nip_pose > 0.0:
		_nip_pose = move_toward(_nip_pose, 0.0, delta / SNAP_EASE_TIME)
		BroodBody.pose_nip(visual, _legs, _heading, smoothstep(0.0, 1.0, _nip_pose))


func _retreat_velocity(way: Vector3) -> Vector3:
	var step := -way.rotated(Vector3.UP, _side * 0.60)
	if not _can_back_off(step):
		if not _changed_retreat_side:
			_changed_retreat_side = true
			_side = -_side
			step = -way.rotated(Vector3.UP, _side * 0.60)
		if not _can_back_off(step):
			_left = 0.0
			return Vector3.ZERO
	return _apart(step) * 4.8


func _can_back_off(step: Vector3) -> bool:
	if not _can_go(step):
		return false
	var there := global_position + step * 0.85
	return not prey.probe(there + Vector3.UP * 0.4, Vector3.DOWN * 1.15).is_empty()


func _clear_to(at: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.4
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, at, 13, [prey.get_rid()])).is_empty()


func startle(from: Vector3) -> void:
	if not is_roaming() or not is_on_floor():
		_raise_threat(25.0)
		return
	var away := -_flat_to(from).normalized()
	velocity = (away * 4.0 if _can_back_off(away) else Vector3.ZERO) + Vector3.UP * 2.8
	_hopping = 0.36
	_raise_threat(25.0)
	_next_attack_at = maxf(_next_attack_at, _age + 0.45)


func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, how := Splatter.Kind.CHOP) -> void:
	var before := health
	super(from, damage, knockback, swing, how)
	if health > 0 and health < before:
		_hit_raises_threat()


func take_bolt(bolt: Rebar, way: Vector3) -> void:
	var before := health
	super(bolt, way)
	if health > 0 and health < before:
		_hit_raises_threat()


func _hit_raises_threat() -> void:
	_raise_threat(STRIKE_THREAT)
	_next_snap_at = maxf(_next_snap_at, _age + 0.35)
	if mode == Mode.RETREAT:
		_stalk(0.0)
