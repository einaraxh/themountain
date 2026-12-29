class_name Axe
extends Tool
## Melee, light but with some weight behind it. A strike hits the moment the button goes
## down; the swing you see is only for show, and stands in axe_swing.gd. He can walk while he
## swings, but not run. He locks on to an enemy near the middle of the view, which gets the
## marker. What is marked gets hit: at once within his reach, and further off he charges at
## it first. The marker and the strike ask the same question, _pick(). Two strikes that hit
## build up to a wide slash that hits everyone in front. Hold the button to keep going.

signal struck(slash: bool)
## Any swing of his own, also a charged one.
signal swung
## Just before a blow lands on somebody.
signal landing(enemy: Node3D)
## A charged swing met nobody.
signal swept_air

@export_group("Strikes")
@export var reach := 2.6
## Those this near get the marker. Beyond his reach he charges, if the way there is clear.
@export var charge_range := 5.0
@export var charge_speed := 17.0
## He gives up a charge after this many seconds.
@export var charge_most := 0.6
## Full width of the arc he locks on within, round the way the camera looks, in degrees.
@export_range(10.0, 360.0) var lock_angle := 60.0
@export var strike_time := 0.45
@export var strike_damage := 1
## How hard an enemy is thrown back, in metres per second.
@export var strike_knockback := 7.0
@export_group("Slash (after two hits)")
@export var slash_reach := 3.3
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
@export var sweep_reach := 3.0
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
## Metres an enemy may slip away between the marker and the click.
const SLACK := 0.5
const ROCK := 1
const TIMBER := 4

## The enemy the next strike goes for, for the marker.
var target: Node3D = null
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
var _on_the_way := false
## Seconds of the charge so far.
var _charging_for := 0.0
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
	if not value:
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
	if _on_the_way:
		_charge_on(delta)
	if _sweeping:
		_sweep_on()
	if _charge >= 0.0:
		_wind_up(delta)
		return
	target = _pick() if equipped and can_strike() else null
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
	return _wait <= 0.0


func can_strike() -> bool:
	return not player.busy and not player.is_knocked() and player.state in [Player.State.GROUND, Player.State.AIR]


func strike() -> void:
	if not can_strike() or _wait > 0.0:
		return
	_charge = -1.0
	_slashing = combo == 2
	_forward = Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	var marked: Node3D = target if is_instance_valid(target) else null
	target = _pick()
	if target == null and _is_still_near(marked):
		target = marked
	_target_id = target.get_instance_id() if target else 0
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
	_on_the_way = target != null and not _in_reach(target) and player.state == Player.State.GROUND
	_charging_for = 0.0
	if _on_the_way:
		Effects.dust(player.get_parent() as Node3D, player.global_position + Vector3.DOWN * 0.5, -_forward, 0.4, Color(0.62, 0.6, 0.5))
	elif target:
		_land(target)
	else:
		_bounce_off()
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
	target = null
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
	_charge = -1.0
	_forward = Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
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
	Swoosh.arc(stage, feet, _forward, sweep_reach, sweep_angle)
	for enemy in _sweepable(sweep_reach):
		if rad_to_deg(_flat_to(enemy).angle_to(_forward)) <= sweep_angle / 2.0 or _flat_to(enemy).length() < 0.8:
			_sweep_up(enemy)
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
		if not egg in found and _flat_to(egg).length() <= distance and absf(egg.global_position.y + 0.35 - player.global_position.y) <= 1.6:
			found.append(egg)
	return found


## Once each. What hatches from an egg on the way gets off this time.
func _sweep_up(enemy: Node3D) -> void:
	var id := enemy.get_instance_id()
	if _swept.has(id) or (enemy.has_method(&"is_newborn") and enemy.call(&"is_newborn")):
		return
	_swept[id] = true
	landing.emit(enemy)
	var stage := player.get_parent() as Node3D
	Effects.star(stage, enemy.global_position + Vector3.UP * 0.6, 0.8)
	if enemy.has_method(&"take_sweep"):
		enemy.call(&"take_sweep", player.global_position, sweep_damage)
	else:
		enemy.call(&"take_hit", player.global_position, sweep_damage, strike_knockback, 1.0)


func _reach_now() -> float:
	return slash_reach if _slashing else reach


func _face_target() -> void:
	var enemy := instance_from_id(_target_id) as Node3D if _target_id else null
	if enemy and _flat_to(enemy).length() > 0.05:
		_forward = _flat_to(enemy).normalized()


## At it, wherever it goes, and the blow as soon as he is there. Until then the axe is held
## back, so that one sees it land.
func _charge_on(delta: float) -> void:
	var enemy := instance_from_id(_target_id) as Node3D
	if enemy == null or enemy.is_queued_for_deletion() or enemy.get(&"health") == 0 or not can_strike():
		_on_the_way = false
		return
	_charging_for += delta
	_face_target()
	player.visual.rotation.y = atan2(-_forward.x, -_forward.z)
	var far := _flat_to(enemy).length()
	if far <= _reach_now() * 0.8 or (_charging_for > charge_most and far <= _reach_now() * 1.3):
		_on_the_way = false
		if player._lunge_left > 0.0:
			player._lunge_left = 0.0
			player.velocity = _forward * 2.0
		_land(enemy)
	elif _charging_for > charge_most:
		_on_the_way = false # Something is in between that wasn't there before.
	else:
		var speed := minf(charge_speed, (far - _reach_now() * 0.7) / delta)
		player.lunge(_forward, speed / 2.0, 1.0)
		_since = minf(_since, _wait_length * AxeSwing.WOUND)
		_wait = _wait_length - _since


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


func _land(struck_one: Node3D) -> void:
	var hits: Array[Node3D] = [struck_one]
	if _slashing:
		hits = _enemies_within(slash_reach).filter(func(enemy: Node3D) -> bool:
			return enemy == struck_one or rad_to_deg(_flat_to(enemy).angle_to(_forward)) <= slash_angle / 2.0)
	var stage := player.get_parent() as Node3D
	var side := AxeSwing.side(_kind)
	_bites = true
	for enemy in hits:
		landing.emit(enemy)
		# What a shield stops doesn't look like a hit: the enemy shows that itself.
		if not (enemy.has_method(&"is_guarded") and enemy.call(&"is_guarded", player.global_position)):
			Effects.star(stage, enemy.global_position + Vector3.UP * 0.6, 0.75 if _slashing else 0.55)
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", player.global_position, slash_damage if _slashing else strike_damage,
					slash_knockback if _slashing else strike_knockback, side)
		else:
			enemy.call(&"take_blast", player.global_position, Splatter.Kind.CHOP, side)
	# The bonk climbs with the combo and ends on a deep one. A heavy one has a sound of its own.
	_heft = struck_one.get(&"heft") if struck_one.get(&"heft") != null else 1.0
	if _heft == 1.0:
		Effects.play(stage, struck_one.global_position, Effects.bonk(), [1.0, 1.2, 0.75][combo], 2.0)
	combo = (combo + 1) % 3 if slashes else 0
	_since_hit = 0.0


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
	_on_the_way = false
	_bites = false
	_asked = false
	_sweeping = false
	_sweep_to_land = false
	_charge = -1.0


## Lets go of the swing under way, for instance to roll. He can't strike for `time` seconds,
## but a click meanwhile is kept.
func break_off(time: float) -> void:
	_since = 100.0
	_wait = time
	_on_the_way = false
	_bites = false
	_asked = false
	_asked_sweep = false
	_sweeping = false
	_sweep_to_land = false
	_charge = -1.0


## The nearest one that he can hit or get at within the arc, with a preference for the middle
## of the view and for the one he struck last.
func _pick() -> Node3D:
	var way := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	var best: Node3D = null
	var best_rank := INF
	for enemy in _enemies_within(maxf(charge_range, _reach_now())):
		var to := _flat_to(enemy)
		var off := rad_to_deg(to.angle_to(way))
		if off > lock_angle / 2.0 and to.length() > 0.7:
			continue
		var rank := to.length() + off / 30.0
		if enemy.get_instance_id() == _target_id:
			rank -= 0.8
		if rank < best_rank and (_in_reach(enemy) or _can_get_to(enemy)):
			best_rank = rank
			best = enemy
	return best


## The marked one may have slipped just outside since the marker was drawn. That still counts.
func _is_still_near(enemy: Node3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.get(&"health") == 0:
		return false
	var far := _flat_to(enemy).length()
	return far <= _reach_now() + SLACK or (far <= charge_range + SLACK and _can_get_to(enemy))


func _in_reach(enemy: Node3D) -> bool:
	return _flat_to(enemy).length() <= _reach_now()


## Whether a charge ends at it: from the ground, over ground all the way, nothing between.
func _can_get_to(enemy: Node3D) -> bool:
	if player.state != Player.State.GROUND or player.walk_speed <= 0.0:
		return false
	var to := _flat_to(enemy)
	var run := to.length() - _reach_now() * 0.8
	var way := to.normalized()
	var knees := player.global_position + Vector3.DOWN * 0.3
	for side: float in [-0.25, 0.25]:
		if not player.probe(knees + way.cross(Vector3.UP) * side, way * (run + 0.4)).is_empty():
			return false
	for i in ceili(run / 0.6) + 1:
		if player.probe(player.global_position + way * minf(0.6 * i + 0.5, run + 0.5), Vector3.DOWN * 1.5).is_empty():
			return false
	return true


func _enemies_within(distance: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies") + get_tree().get_nodes_in_group(&"choppable"):
		if not enemy.is_queued_for_deletion() and _flat_to(enemy).length() <= distance \
				and absf(enemy.global_position.y + 0.35 - player.global_position.y) <= 1.6 \
				and not (enemy.has_method(&"is_riding") and enemy.call(&"is_riding")) and _clear_path(enemy):
			found.append(enemy)
	return found


func _flat_to(enemy: Node3D) -> Vector3:
	return (enemy.global_position - player.global_position) * Vector3(1, 0, 1)


func _clear_path(enemy: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.global_position,
			enemy.global_position + Vector3.UP * 0.35, ROCK | TIMBER, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or enemy.is_ancestor_of(hit.collider)


## Some trees are too thick for it.
func _bounce_off() -> void:
	var hit := player.probe(player.global_position, _forward * reach)
	if hit.is_empty() or not (hit.collider as Node).is_in_group(&"too_thick"):
		return
	var stage := player.get_parent() as Node3D
	Effects.burst(stage, hit.position, hit.normal, 5, 2.0, 0.04, Color(0.45, 0.33, 0.24), 0.5)
	Effects.play(stage, hit.position, Effects.bonk(), 0.45, 0.0)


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
	_pose = AxeSwing.at(_kind, minf(share, 1.0), _start, body)
	if rested > 0.0:
		_pose = _pose.towards(_rest, smoothstep(0.0, 1.0, rested))
	if _bites and share >= AxeSwing.times(_kind)[1]:
		_bites = false
		Effects.freeze(get_tree(), bite_time * _heft * (1.6 if _slashing else 1.0))


func pose() -> AxeSwing:
	return _pose


## Between swings it is wherever his arm carries it: dwarf_walk.gd says where that is, seen
## from his torso.
func carry(hand: Vector3, hold: Quaternion) -> void:
	_rest.hand = hand
	_rest.hold = hold


## Goes where his torso goes, like everything else he holds.
func follow(torso: Transform3D) -> void:
	transform = torso * Transform3D(Basis(_pose.hold), _pose.hand)


## Middle of each hand, seen from his middle, like the axe itself.
func right_hand() -> Vector3:
	return transform.origin


func left_hand(torso: Transform3D) -> Vector3:
	var flung := torso * Vector3(-0.62, 0.02 + 0.1 * _pose.tip, 0.16 * signf(_pose.twist) - 0.12)
	return flung.lerp(transform * Vector3(0.0, -0.17, 0.0), _pose.both)
