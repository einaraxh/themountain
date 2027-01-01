class_name DwarfWalk
extends Node
## Makes the dwarf walk and run by moving the joints in dwarf.tscn. It only looks at how
## fast he moves and never changes that. A foot on the ground stays where it was put.

## Full cycles, left and right, per second at walking and at running speed.
@export var walk_pace := 2.4
@export var run_pace := 3.4
## How far ahead of and behind his middle the feet reach, in metres.
@export var walk_reach := 0.21
@export var run_reach := 0.27
@export var foot_lift := 0.12
## How high he bounces between steps.
@export var bounce := 0.04
## How far he sinks into his knees, standing, walking and running.
@export var stand_sink := 0.01
@export var walk_sink := 0.045
@export var run_sink := 0.07
## Degrees his hips turn with his legs, and his shoulders the other way.
@export var hip_turn := 11.0
@export var shoulder_turn := 5.0
## Degrees he rocks from side to side, and leans forwards when running.
@export var waddle := 3.0
@export var run_lean := 7.0
## Degrees the arms swing each way.
@export var arm_swing := 32.0
## How fast the arms go round in a fall, in radians per second.
@export var flail_speed := 19.0
## With something in both hands his torso, arms and all, turns from side to side instead, and
## leans over the foot he stands on. Degrees each way, at a walk. Running he holds still.
@export var torso_turn := 10.0
@export var torso_lean := 3.0
@export_group("Idle")
## Seconds from the last hit or attack until he puts the weapon away.
@export var guard_duration := 5.0
@export_range(0.1, 1.0, 0.01) var sheath_time := 0.38
@export_group("The axe")
## Degrees he turns his shoulders with each step while he carries it, and how much of the
## other arm's swing the arm with the axe has.
@export var axe_turn := 9.0
@export var axe_arm := 0.65
## Degrees the head of the axe leans forwards, standing or walking and running.
@export var axe_lean := 16.0
@export var axe_lean_run := 58.0
## Degrees it leans out to the side, away from his face.
@export var axe_out := 10.0
## How much of his arm's turning the axe goes along with. His wrist does the rest.
@export var axe_wrist := 0.4
@export_group("Jumping")
## How far he pulls up his feet at the top of a jump, and how far apart they are on the way
## up, in metres.
@export var tuck := 0.2
@export var spread := 0.2
## Degrees he leans forwards on the way up, and back on the way down.
@export var jump_lean := 9.0
## Degrees the free arms go out to the sides on the way down.
@export var arms_out := 65.0
## How deep he sinks when he lands from a normal jump, in metres.
@export var landing := 0.2
@export_group("")
## Seconds to get the hands on a gun or under the boy, or off again.
@export var grab_time := 0.14

## How much of the turning, leaning and tipping of his chest his hips do too.
const HIPS_FOLLOW := 0.4
## The heel and the ball of a foot that is flat on the ground, seen from the ankle.
const HEEL := Vector3(0.0, -0.1, 0.1)
const BALL := Vector3(0.0, -0.1, -0.17)
## How much longer than they are his arms can get.
const MOST_STRETCH := 1.05

var _player: Player
## How far into the cycle he is, 0 to 1. The left foot lands at 0, the right at 0.5.
var _cycle := 0.0
## 0 standing still, 1 in full swing.
var _amount := 0.0
var _breath := 0.0
var _idle := 0.0
var _quiet := INF
var _guard := 0.0
## 0 in hand, 1 on his back.
var _sheathed := 1.0
var _before := Vector3.ZERO
## 0 on the ground, 1 in the air.
var _air := 0.0
## 1 on the way up at full speed, -1 on the way down.
var _rise := 0.0
var _fall_speed := 0.0
## How far he has sunk after landing, below 0, and how fast that changes.
var _dip := 0.0
var _dip_speed := 0.0
## 1 flailing in a fall, 0 not at all.
var _wild := 0.0
var _flail_time := 0.0
## For the left and the right hand: 1 when it is where something else wants it.
var _held: Array[float] = [0.0, 0.0]
## 1 while his torso turns with his steps, 0 while he needs the gun still.
var _at_ease := 0.0
## 1 the moment he comes off the wall, and how he hung there.
var _leaving := 0.0
var _hung := Transform3D.IDENTITY
var _hung_hips := Transform3D.IDENTITY
var _hung_feet: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
## The rope at his side, before his torso moves it.
var _coil_rest := Transform3D()
## How far his body is turned to aim, in radians.
var _twist := 0.0
## 1 while he runs with the axe, 0 when he walks.
var _axe_run := 0.0
## How far a hit has bent him, seen from himself: x to the right, z backwards, in radians. A
## spring brings him back.
var _bent := Vector3.ZERO
var _bent_speed := Vector3.ZERO
var _white := StandardMaterial3D.new()
var _flashes := 0
var _true_colors := {}
var _since_jerk := 10.0
## Which way a heavy one threw him.
var _thrown := Vector3.ZERO
## Which way he goes and how fast, seen from himself.
var _going := Vector3.ZERO

@onready var _figure := get_parent() as DwarfFigure
@onready var _climb := $"../Climb" as DwarfClimb
@onready var _hips := $"../Hips" as Node3D
@onready var _legs: Array[Node3D] = [$"../Hips/LegLeft", $"../Hips/LegRight"]
@onready var _head: Node3D = $"../Head"
@onready var _arm_left: Node3D = $"../ArmLeft"
@onready var _arm_right: Node3D = $"../ArmRight"
@onready var _shoulders: Array[Vector3] = [_arm_left.position, _arm_right.position]
@onready var _elbows: Array[Vector3] = [($"../ArmLeft/Forearm" as Node3D).position, ($"../ArmRight/Forearm" as Node3D).position]


func _unhandled_input(event: InputEvent) -> void:
	if _player and event.is_action_pressed(&"helmet"):
		Options.write("helmet", not Options.read("helmet"))
		Effects.play(_player.get_parent(), _player.global_position, Effects.clang(), 0.55 if Options.read("helmet") else 0.8, -9.0)


func _ready() -> void:
	_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var up := get_parent()
	while up and not up is Player:
		up = up.get_parent()
	_player = up as Player
	set_physics_process(_player != null)
	process_physics_priority = 1 # After the guns have moved, so that the hands are not a step behind.
	if _player:
		_before = _player.global_position
		_climb.setup(_player)
		_player.jerked.connect(_jerk)
		_player.hurt.connect(_combat)
		_player.tool_changed.connect(_watch_weapon)


# Tools can be picked up later. Count even swings and shots that miss.
func _watch_weapon() -> void:
	var tool := _player.tools[_player.tool_index]
	if tool is Axe and not tool.swung.is_connected(_combat):
		tool.swung.connect(_combat)
	elif tool is Gun and not tool.fired.is_connected(_combat):
		tool.fired.connect(_combat)


func _combat() -> void:
	_quiet = 0.0


func _physics_process(delta: float) -> void:
	if _figure.helmet != Options.read("helmet"):
		_figure.helmet = Options.read("helmet")
	_spring_back(delta)
	_quiet += delta
	var tool := _player.tools[_player.tool_index]
	var attacking: bool = tool is Axe and (tool.is_swinging() or tool.is_charging())
	var shooting: bool = tool is Gun and (tool.wants_aim() or tool.is_reloading())
	var alert := _quiet < guard_duration or attacking or shooting
	if not _player.weapon_active() or not tool.equipped or _player.hands.are_full():
		_sheathed = 1.0
	elif attacking or shooting:
		_sheathed = 0.0
	else:
		_sheathed = move_toward(_sheathed, 0.0 if alert else 1.0, delta / (0.18 if alert else sheath_time))
	_guard = move_toward(_guard, 1.0 if alert or _sheathed < 1.0 else 0.0, delta / (0.22 if alert else 0.5))
	_breath = fposmod(_breath + TAU * delta * lerpf(0.25, 0.62, _guard), TAU * 2.0)
	if _climb.update(delta):
		_idle = 0.0
		_sheathed = 1.0
		_hang(delta)
		_place_weapon()
		return
	_leaving = move_toward(_leaving, 0.0, delta / 0.2)
	var moved := (_player.global_position - _before) / delta
	_before = _player.global_position
	var speed := Vector3.ZERO
	if _player.state == Player.State.GROUND:
		speed = _player.velocity # Without that of a lift he stands on.
	elif _player.state == Player.State.SCRIPTED:
		speed = _player.velocity # Up a step, or over the edge of a ledge.
	elif _player.state == Player.State.WORK:
		speed = moved # Behind the cart he is put in place instead.
	speed.y = 0.0
	var fast := speed.length()
	var walking := fast > 0.3
	_amount = move_toward(_amount, 1.0 if walking else 0.0, delta * 7.0)
	if walking:
		_going = _player.visual.global_basis.orthonormalized().inverse() * speed
	elif _amount == 0.0:
		_cycle = 0.0 # So that he always starts with the same foot.

	var run := clampf(inverse_lerp(_player.walk_speed, _player.run_speed, _going.length()), 0.0, 1.0)
	# Slower than a walk he takes slower steps, but not in proportion.
	var slow := clampf(_going.length() / _player.walk_speed, 0.35, 1.0)
	var pace := lerpf(walk_pace, run_pace, run) * sqrt(slow)
	var reach := lerpf(walk_reach, run_reach, run)
	_cycle = fposmod(_cycle + pace * delta, 1.0)
	# The share of the cycle a foot needs to pass under him at the speed of the ground.
	var planted := clampf(2.0 * reach * pace / maxf(_going.length(), 0.1), 0.2, 0.6)

	_jump(delta)

	var axe := _player.tools[_player.tool_index] as Axe
	var swing := axe.pose() if axe and axe.visible and not _player.flailing else null
	var effort := swing.effort if swing else 0.0
	var resting := _player.state == Player.State.GROUND and not _player.aiming and not _player.is_knocked() and _player.health > 0.0
	_idle = move_toward(_idle, 1.0 if resting else 0.0, delta * 6.0)
	var idle := _idle * (1.0 - _amount) * (1.0 - _air) * (1.0 - effort)
	var guard := idle * smoothstep(0.0, 1.0, _guard)
	var inhale := sin(_breath) * idle
	var sway := sin(_breath * 0.5) * idle
	var sink := lerpf(stand_sink, lerpf(walk_sink, run_sink, run), _amount) + (swing.crouch if swing else 0.0)
	sink += 0.045 * guard - 0.009 * inhale
	# Lowest with a foot right under him, highest between two steps.
	var height := -sink * (1.0 - _air) + bounce * _amount * (0.5 - 0.5 * cos(TAU * 2.0 * (_cycle - planted / 2.0))) + _dip
	_player.visual.position.y = height
	var way := _going.normalized()

	# 1 with the left foot in front, -1 with the right.
	var stride := cos(TAU * (_cycle - 0.04)) * _amount
	var over := sin(TAU * (_cycle + 0.25 - planted / 2.0)) * _amount # Over the planted foot.
	var forwards := -way.z
	var gun := _player.tools[_player.tool_index] as Shotgun
	var holding := gun != null and gun.in_both_hands() and _sheathed < 1.0
	var lantern := _player.tools[_player.tool_index] as LanternTool
	if lantern and not lantern.visible:
		lantern = null
	_twist = lerp_angle(_twist, deg_to_rad(-gun.twist()) if holding else 0.0, 1.0 - exp(-18.0 * delta))
	_at_ease = move_toward(_at_ease, gun.at_ease() if holding else 0.0, delta * 8.0)
	var turning := _at_ease * (1.0 - run)
	var lean := deg_to_rad(-run_lean * run * _amount * forwards - jump_lean * _rise * _air)
	# The shoulder goes forwards with the opposite foot.
	var usual := axe_turn if axe and _sheathed < 1.0 else shoulder_turn
	var turn := deg_to_rad(lerpf(usual, torso_turn, turning)) * stride * forwards * (1.0 if turning > 0.0 or not holding else 0.0)
	var rock := deg_to_rad(waddle + torso_lean * turning) * over
	lean += deg_to_rad(1.6 * inhale - 10.0 * guard)
	rock += deg_to_rad(2.0 * sway)
	var twist := _twist + deg_to_rad(9.0 * guard + 2.5 * sway)
	var spin := Basis.IDENTITY
	if swing:
		twist += swing.twist
		lean += swing.lean
		rock += swing.tip
		spin = Basis(Vector3.UP, swing.spin)
	lean += _bent.z
	rock -= _bent.x
	_figure.transform = _at_waist(spin * Basis.from_euler(Vector3(lean, turn, rock)) * Basis(Vector3.UP, twist)) * Transform3D(Basis.IDENTITY, DwarfFigure.SEAT)
	var hips := _at_waist(spin * Basis.from_euler(Vector3(lean * HIPS_FOLLOW, twist * HIPS_FOLLOW - deg_to_rad(hip_turn) * stride * forwards, rock * HIPS_FOLLOW))) \
			* Transform3D(Basis.IDENTITY, DwarfFigure.HIPS)
	var hung := smoothstep(0.0, 1.0, _leaving)
	_figure.transform = _figure.transform.interpolate_with(_hung, hung)
	_hips.transform = _figure.transform.affine_inverse() * hips.interpolate_with(_hung_hips, hung)
	for i in 2:
		var foot := _step(i, fposmod(_cycle + 0.5 * i, 1.0), planted, way * reach, height, effort + 0.65 * guard)
		foot = (Transform3D(spin, Vector3.ZERO) * foot).interpolate_with(_hung_feet[i], hung)
		_figure.step_to(i, foot.origin, spin * _toes_out(i, 10.0) * Vector3.FORWARD, foot.basis)
	# The gun is not part of his figure, but goes where his torso goes.
	if holding:
		gun.follow(_figure.transform * Transform3D(Basis(Vector3.UP, -_twist), Vector3.ZERO))
	_carry()
	_head.rotation = Vector3(0.0, -clampf(twist, -1.0, 1.0) - turn, -(rock + _bent.x) * 0.6) + Vector3(_bent.z, 0.0, -_bent.x) * 0.9 # He keeps looking ahead.
	_head.rotation.x += deg_to_rad(7.0 * guard - 1.2 * idle * sin(_breath - 0.5))
	_arm_left.rotation.x = _swing(-stride * forwards, run, _is_busy(true))
	_arm_right.rotation.x = _swing(stride * forwards, run, _is_busy(false)) * (axe_arm if axe and _sheathed < 1.0 else 1.0)
	_arm_left.rotation.x += deg_to_rad(34.0 * guard + 3.0 * inhale + 2.0 * sway)
	_arm_right.rotation.x += deg_to_rad(26.0 * guard + 3.0 * inhale - 2.0 * sway)
	_flail(delta)
	if axe and axe.visible and _sheathed < 1.0:
		_hold_axe(axe, run)
	_place_weapon()
	var goals: Array[Vector3] = [Vector3.INF, Vector3.INF]
	if holding:
		goals[1] = gun.right_hand()
		if _sheathed < 0.25:
			goals[0] = gun.left_hand()
	elif tool is Gun and _sheathed > 0.0 and _sheathed < 1.0:
		goals[1] = tool.position
	elif lantern:
		goals[1] = _figure.transform * lantern.grip()
		lantern.follow(_figure.transform)
	elif swing and _sheathed < 1.0:
		goals[1] = axe.right_hand()
		if swing.effort > 0.05 and _player.son.state != Son.State.HELD:
			goals[0] = axe.left_hand(_figure.transform)
	if goals[0] == Vector3.INF and not lantern and _player.son.state == Son.State.HELD:
		goals[0] = Son.PALM + Vector3.DOWN * 0.11
	# Everything else he holds keeps its place, and so do his hands.
	for i in 2:
		if goals[i] == Vector3.INF and not swing and not holding and not (lantern and i == 1) and _is_busy(i == 0):
			goals[i] = _figure.hands[i]
	for i in 2:
		# A swing is over before he could reach for it calmly.
		var time := grab_time * (0.3 if swing and swing.effort > 0.05 else 1.0)
		_held[i] = move_toward(_held[i], 1.0 if goals[i] != Vector3.INF else 0.0, delta / time)
		if goals[i] != Vector3.INF:
			_reach(i, goals[i])
		elif i == 1 and _held[i] > 0.0 and _sheathed == 1.0 and _player.weapon_active():
			# Blend away from the grip until the upper arm hangs free.
			_reach(i, tool.position)
		else:
			_let_go(i)


## A hit that comes right after another one shows less, or he would only tremble.
func _jerk(way: Vector3, strength: float) -> void:
	var local := _player.visual.global_basis.orthonormalized().inverse() * way
	if strength < 1.0:
		strength *= clampf(_since_jerk / 0.9, 0.3, 1.0)
	else:
		_thrown = local
	_since_jerk = 0.0
	_bent_speed = local * strength * 16.0
	_flash_white()


func _spring_back(delta: float) -> void:
	_since_jerk += delta
	# Bent over for as long as he is thrown.
	var goal := _thrown * 0.55 if _player.is_knocked() else Vector3.ZERO
	_bent_speed += ((goal - _bent) * 260.0 - _bent_speed * 21.0) * delta
	_bent += _bent_speed * delta


func _flash_white() -> void:
	_end_flash()
	for part: MeshInstance3D in _figure.find_children("*", "MeshInstance3D", true, false):
		_true_colors[part] = part.material_override
		part.material_override = _white
	_flashes += 1
	var mine := _flashes
	await get_tree().create_timer(0.08, false).timeout
	if mine == _flashes:
		_end_flash()


func _end_flash() -> void:
	for part: Variant in _true_colors:
		if is_instance_valid(part):
			part.material_override = _true_colors[part]
	_true_colors.clear()


## On the wall: dwarf_climb.gd says where everything goes.
func _hang(delta: float) -> void:
	_before = _player.global_position
	_amount = 0.0
	_cycle = 0.0
	_air = 0.0
	_fall_speed = 0.0
	_dip = 0.0
	_dip_speed = 0.0
	_twist = 0.0
	_wild = 0.0
	_player.visual.position.y = 0.0
	_figure.transform = _climb.torso * _at_waist(Basis.from_euler(Vector3(_bent.z, 0.0, -_bent.x))) * Transform3D(Basis.IDENTITY, DwarfFigure.SEAT)
	_carry()
	var lantern := _player.tools[_player.tool_index] as LanternTool
	if lantern:
		lantern.follow(_figure.transform)
	_head.rotation = Vector3(_climb.look.y, _climb.look.x, -_climb.torso.basis.get_euler().z * 0.6) + Vector3(_bent.z, 0.0, -_bent.x) * 0.9
	# The hip over the higher foot goes up with it.
	var tip := clampf((_climb.holds[3].y - _climb.holds[2].y) * 0.7, -0.3, 0.3)
	_hung_hips = _climb.torso * _at_waist(Basis(Vector3.BACK, tip)) * Transform3D(Basis.IDENTITY, DwarfFigure.HIPS)
	_hips.transform = _figure.transform.affine_inverse() * _hung_hips
	for i in 2:
		_arm(i).rotation = Vector3.ZERO
		_held[i] = move_toward(_held[i], 1.0, delta / grab_time)
		_reach(i, _climb.holds[i])
		_hung_feet[i] = Transform3D(_toes_out(i, 15.0) * Basis(Vector3.RIGHT, 0.3), _climb.holds[2 + i])
		_figure.step_to(i, _climb.holds[2 + i], _toes_out(i, 45.0) * Vector3.FORWARD, _hung_feet[i].basis)
	_hung = _figure.transform
	_leaving = 1.0


## Turned around his waist, wherever the rest of him is.
func _at_waist(turned: Basis) -> Transform3D:
	return Transform3D(turned, DwarfFigure.WAIST - turned * DwarfFigure.WAIST)


func _toes_out(leg: int, degrees: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(degrees if leg == 0 else -degrees))


## The boy and the rope at his side are not part of his figure, but go where his torso goes.
func _carry() -> void:
	_player.son.follow(_figure.transform)
	if _player.back_load:
		_player.back_load.call(&"follow", _figure.transform)
	var coil := _player.coil
	if _coil_rest == Transform3D():
		_coil_rest = coil.transform.orthonormalized()
	coil.transform = _figure.transform * _coil_rest.scaled_local(coil.scale)


## In the air, and the moment he lands.
func _jump(delta: float) -> void:
	var up := _player.state == Player.State.AIR
	if up:
		_fall_speed = maxf(-_player.velocity.y, 0.0)
		_rise = lerpf(_rise, clampf(_player.velocity.y / _player.jump_speed, -1.0, 1.0), 1.0 - exp(-20.0 * delta))
	elif _fall_speed > 0.0:
		if _player.state == Player.State.GROUND:
			_dip_speed = -landing * 38.0 * clampf(_fall_speed / _player.jump_speed, 0.0, 1.5)
		_fall_speed = 0.0
	_air = move_toward(_air, 1.0 if up else 0.0, delta * (9.0 if up else 14.0))
	# A stiff spring: down quickly, up again and hardly past it.
	_dip_speed += (-330.0 * _dip - 24.0 * _dip_speed) * delta
	_dip += _dip_speed * delta


## Where an ankle belongs, and how the foot is turned. `at` is how far this leg is into the
## cycle, `effort` how hard he swings something.
func _step(leg: int, at: float, planted: float, reach: Vector3, height: float, effort: float) -> Transform3D:
	var ahead := 0.0 # 1 in front of him, -1 behind.
	var lift := 0.0
	var toes := 0.0 # Degrees up.
	if at < planted:
		var t := at / planted
		ahead = 1.0 - 2.0 * t
		toes = lerpf(14.0, 0.0, minf(t * 4.0, 1.0)) - 32.0 * smoothstep(0.55, 1.0, t)
	else:
		var t := (at - planted) / (1.0 - planted)
		ahead = -cos(t * PI)
		lift = sin(t * PI) * foot_lift
		toes = lerpf(-32.0, 14.0, smoothstep(0.0, 0.8, t)) - 20.0 * sin(t * PI) * (1.0 - t)
	var forwards := -reach.normalized().z
	var offset := reach * ahead * _amount
	# In the air: one foot ahead on the way up, pulled up at the top, both ahead on the way down.
	var side := -1.0 if leg == 0 else 1.0
	var rising := maxf(_rise, 0.0)
	var falling := maxf(-_rise, 0.0)
	var flying := Vector3(0.0, tuck * (1.0 - absf(_rise) * 0.75) + (0.05 * rising if leg == 0 else 0.0), side * spread * rising - 0.07 * falling - 0.08 * (1.0 - absf(_rise)))
	# The body goes up and down, a foot on the ground does not.
	offset.y = lift * _amount - height
	# Standing still for a swing he takes a wider stance, with the left foot in front.
	offset += Vector3(side * 0.05, 0.0, side * 0.09) * effort * (1.0 - _amount)
	offset = offset.lerp(flying, _air)
	var pitch := deg_to_rad(lerpf(toes * _amount * forwards, 18.0 * falling - 30.0 * rising, _air))
	var foot := _toes_out(leg, 6.0) * Basis(Vector3.RIGHT, pitch)
	# The foot rolls over its heel or its ball, not around the ankle.
	var edge := _toes_out(leg, 6.0) * (HEEL if pitch > 0.0 else BALL)
	offset += (edge - foot * (HEEL if pitch > 0.0 else BALL)) * (1.0 - _air)
	return Transform3D(foot, DwarfFigure.ANKLE * Vector3(side, 1.0, 1.0) + offset)


func _swing(share: float, run: float, busy: bool) -> float:
	return 0.0 if busy else share * deg_to_rad(arm_swing) * lerpf(1.0, 1.4, run)


## Whether a hand holds something, which would be left behind if the arm swung.
func _is_busy(left: bool) -> bool:
	if _player.state == Player.State.WORK:
		return true
	if left:
		return (_player.aiming and not _player.tools[_player.tool_index] is Axe) or _player.zip_tool.is_visible_in_tree()
	var tool := _player.tools[_player.tool_index]
	if tool is Gun and _sheathed == 1.0:
		return false
	if tool is Axe:
		return (tool as Axe).pose().effort > 0.0 and not _player.flailing
	return tool.visible and not tool is Bait


## Falling: arms going round beside his head, legs kicking.
func _flail(delta: float) -> void:
	_wild = move_toward(_wild, 1.0 if _player.flailing else 0.0, delta * 8.0)
	_flail_time += delta
	for side: float in [-1.0, 1.0]:
		var arm := _arm_left if side < 0.0 else _arm_right
		var out := 0.0 if _is_busy(side < 0.0) else deg_to_rad(arms_out) * lerpf(1.0, 0.35, 0.5 + 0.5 * _rise) * _air
		var turn := _flail_time * flail_speed + side * 1.3
		arm.rotation = Vector3(arm.rotation.x * (1.0 - _wild) + sin(turn) * 1.1 * _wild, 0.0, side * lerpf(out, 1.9 + cos(turn) * 0.7, _wild))
		if _wild > 0.0:
			var leg := _legs[0 if side < 0.0 else 1]
			leg.basis = Basis(Vector3.RIGHT, sin(turn * 0.8) * 0.8 * _wild) * Basis(Vector3.BACK, side * 0.25 * _wild) * leg.basis


## The swing starts from the grip his wrist would give the weapon.
func _hold_axe(axe: Axe, run: float) -> void:
	var arm := _arm_right.basis.get_rotation_quaternion()
	var hand := _shoulders[1] + arm * (_figure.hands[1] - _shoulders[1])
	_axe_run = lerpf(_axe_run, run * _amount * (1.0 - _air), 0.15)
	var tilt := Quaternion(Vector3.RIGHT, deg_to_rad(-lerpf(axe_lean, axe_lean_run, _axe_run)))
	var out := Quaternion(Vector3.BACK, deg_to_rad(-axe_out * (1.0 + _axe_run)))
	# Keep the point up between strikes, even as he steps forward.
	var high := Vector3(0.43, 0.22 + 0.024 * sin(_breath), -0.34)
	var grip := out * Quaternion.IDENTITY.slerp(arm, axe_wrist) * tilt
	axe.carry(hand.lerp(high, _guard), grip.slerp(out * Quaternion(Vector3.RIGHT, -0.14), _guard))
	axe.follow(_figure.transform)


## The hand follows the grip up and around the shoulder, then lets go.
func _place_weapon() -> void:
	var item := _player.pack.weapon
	if not item or not item.tool or _sheathed <= 0.0:
		return
	var weapon := item.tool
	weapon.visible = true
	var loaded := _player.son.state == Son.State.CARRIED or _player.back_load != null
	var angle := 0.06 if loaded else 0.86
	var mount := Vector3(0.42 if loaded else 0.29, 0.32, 0.31)
	# Blades point up their local Y axis, barrels point down -Z.
	var axis := Basis(Vector3.RIGHT, PI / 2.0) if weapon is Gun else Basis(Vector3.UP, PI / 2.0)
	var back := Basis(Vector3.BACK, PI - angle) * axis
	if weapon is Gun:
		mount -= back.z * 0.22
	if _sheathed == 1.0:
		weapon.transform = _figure.transform * Transform3D(back, mount)
		if weapon is Axe and weapon.equipped:
			weapon.sheathe(mount, back)
		return
	# Rotate outwards first so the blade clears his helmet and the boy.
	var raised := Basis(Vector3.BACK, -PI / 2.0) * axis
	var start := _figure.transform.affine_inverse() * weapon.transform
	var t := smoothstep(0.0, 1.0, _sheathed)
	var turn := start.basis.slerp(raised, t * 2.0) if t < 0.5 else raised.slerp(back, t * 2.0 - 1.0)
	var grip := start.origin.lerp(mount, t) + Vector3(0.16, 0.21, 0.0) * sin(PI * t)
	weapon.transform = _figure.transform * Transform3D(turn, grip)


func _arm(side: int) -> Node3D:
	return _arm_left if side == 0 else _arm_right


## Bends an arm so that its hand gets to a point beside the figure.
func _reach(side: int, goal: Vector3) -> void:
	var arm := _arm(side)
	var upper := _elbows[side]
	var lower := _figure.hands[side] - _shoulders[side] - upper
	var shoulder := _shoulders[side]
	var to := _figure.transform.affine_inverse() * goal - shoulder
	var longest := (upper.length() + lower.length()) * 0.97
	# The shoulder follows when his short arms do not get there, and then the arm gives a bit.
	# Any further off, the hand stays short of it: a longer arm is a thicker one too.
	shoulder += to.normalized() * clampf(to.length() - longest, 0.0, 0.1)
	to = (_figure.transform.affine_inverse() * goal - shoulder).limit_length(longest * MOST_STRETCH)
	var stretch := maxf(to.length() / longest, 1.0)
	var a := upper.length() * stretch
	var b := lower.length() * stretch
	# The elbow sits where both halves fit, out to the side and down.
	var far := to.length()
	var along := clampf((a * a - b * b + far * far) / (2.0 * far), -a, a)
	var way := to / far
	var out := Vector3(-0.7 if side == 0 else 0.7, -1.0, 0.1).slide(way).normalized()
	var elbow := way * along + out * sqrt(maxf(a * a - along * along, 0.0))
	var first := Basis(Quaternion(upper.normalized(), elbow.normalized()))
	var second := Basis(Quaternion(lower.normalized(), (to - elbow).normalized()))
	var share := smoothstep(0.0, 1.0, _held[side])
	arm.position = _shoulders[side].lerp(shoulder, share)
	arm.basis = Basis(arm.basis.get_rotation_quaternion().slerp(first.get_rotation_quaternion(), share)).scaled_local(
			Vector3.ONE * lerpf(1.0, stretch, share))
	var forearm := arm.get_node(^"Forearm") as Node3D
	forearm.quaternion = Quaternion.IDENTITY.slerp((first.inverse() * second).get_rotation_quaternion(), share)


func _let_go(side: int) -> void:
	var arm := _arm(side)
	var forearm := arm.get_node(^"Forearm") as Node3D
	arm.position = arm.position.lerp(_shoulders[side], 1.0 - _held[side])
	arm.scale = Vector3.ONE
	forearm.quaternion = forearm.quaternion.slerp(Quaternion.IDENTITY, 1.0 - _held[side])
