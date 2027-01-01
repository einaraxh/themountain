class_name Player
extends CharacterBody3D
## The dwarf, as a pill. Walks, jumps, climbs rock that is marked for it, and pulls
## himself up onto ledges. Every number that affects feel is exported: change them in the
## Inspector, also while the game is running (Scene dock > Remote).

signal attack_feedback(at: Vector3, words: String)

const CombatSettings := preload("res://scripts/combat_settings.gd")

var combat := CombatSettings.DEFAULTS.duplicate()

enum State { GROUND, AIR, CLIMB, SCRIPTED, ZIP, WORK, FLY }

@export_group("Walking")
@export var walk_speed := 3.4
@export var run_speed := 5.6
## Walking speed while aiming with the camera close.
@export var aim_walk_speed := 2.4
## Ground speed change in m/s². At the default run speed, starting and stopping take 0.15 s.
@export var acceleration := 38.0
@export var air_acceleration := 6.0
@export var turn_speed := 10.0
@export var aim_turn_speed := 22.0

@export_group("Jumping")
## Heights to build with: he jumps onto 1 m, grabs a ledge of 2 m, and 3 m is out of reach.
@export var jump_speed := 7.1
@export var gravity := 20.0
@export var max_fall_speed := 40.0
@export var coyote_time := 0.12
## The highest ledge he can grab, above the ground he jumped from.
@export var ledge_highest := 2.25
## Seconds he pulls to get up a ledge that hangs 1.4 m above him. Less for a lower one.
@export var ledge_time := 0.38

## A step this high he just walks up. 0 turns it off. Only on maps made with map_tools.
@export var step_height := 0.0

@export_group("Climbing")
@export var climb_speed := 1.9
## 0 is a smooth glide, 1 is a heavy reach-and-pull rhythm.
@export_range(0.0, 1.0) var climb_rhythm := 0.65
@export var climb_strides_per_second := 1.5
@export var leap_speed := 5.5
@export var leap_time := 0.28
## Distance from the pill's centre to the rock.
@export var wall_gap := 0.48
@export var pull_up_time := 0.75

@export_group("Rope")
## How close to an anchor or nail you must be to latch on: right next to it.
@export var base_reach := 1.6
## How close to the rope you must be on the wall to get back onto it.
@export var rope_reach := 1.1
## How far he can climb freely from the nail or base the harness is locked to.
@export var tether := 3.6
## Speed along rope that is already up.
@export var rope_speed := 4.8
@export var rope_acceleration := 22.0
## Standing on the ground, the line reaches this much further than on the wall.
@export var ground_slack := 1.0
## How far from the middle of the screen the thing you look at may be, as a share of the
## height of the screen.
@export var looking_at := 0.12

@export_group("Zipline")
## Walking towards the start of a zipline gets on by itself from this close.
@export var auto_hook_reach := 2.0
## How far, in degrees, the camera may point away from it.
@export var auto_hook_angle := 40.0
## Top speed on a zipline, in metres per second.
@export var zip_speed := 14.0
@export var zip_acceleration := 8.0

@export_group("Grip (only when climbing freely)")
@export var grip_enabled := true
@export var max_grip := 100.0
@export var grip_climbing := 5.0
@export var grip_hanging := 1.2
@export var grip_leap := 12.0
@export var grip_recovery := 45.0

@export_group("Knocked into the air")
## Radians per second he spins.
@export var spin := 8.5
## How close the rope has to be for him to catch it.
@export var catch_reach := 2.3
## He can only catch it while he faces it: the width of that moment, in degrees.
@export_range(20.0, 360.0) var catch_window := 130.0
## Seconds before he can try again after grabbing at nothing.
@export var catch_pause := 0.5

@export_group("God mode")
@export var fly_speed := 12.0
## Times faster while running.
@export var fly_boost := 3.0

@export_group("Falling")
## Metres below the last safe spot before you are put back.
@export var fall_limit := 32.0

@export_group("Health")
@export var max_health := 60
## Seconds without a bite before health starts coming back by itself. Food works all the time.
@export var heal_delay := 5.0
## 0 on maps where he has to eat to get well.
@export var heal_per_second := 12.0
@export_subgroup("Being hit")
## Seconds before another small bite can land, whoever deals it.
@export var light_gap := 0.35
## A heavy hit throws him back so far, and takes the controls from him so many seconds. A
## roll gets him out of it. After that nothing knocks him down again for a while.
@export var knock_distance := 2.2
@export var knock_time := 0.5
@export var steady_time := 1.0

const Food := preload("res://scripts/food.gd")
const Nourishment := preload("res://scripts/nourishment.gd")
const Meal := preload("res://scripts/meal.gd")

signal fell
signal notice(text: String)
signal tool_changed
signal caught
signal hurt
## Which way a hit sent him, for his body: from 0 to 1 how hard.
signal jerked(way: Vector3, strength: float)
## For the camera: a shake from 0 to 1, and a jump upwards in radians.
signal jolted(amount: float)
signal view_kicked(angle: float)
signal died

## The path along a rope is an average over this many points, this far to either side.
const PATH_SAMPLES := 7
const PATH_ROUNDING := 0.7
const HALF_HEIGHT := 0.65
## How close to a climbing tip he has to be to see it.
## Falling faster than this his arms start flailing, and from the other he can catch rope.
const FLAIL_SPEED := 8.0
const MELEE_CHARGE_PAUSE := 2.0
const CATCH_SPEED := 4.0
const TIP_REACH := 5.0
const ARM_REACH := 1.4

## PLAIN pushes him a little. LIGHT is a small bite: he feels it and goes on with whatever he
## is doing. HEAVY throws him back, stops his swing and knocks him off a rope.
enum Hit { PLAIN, LIGHT, HEAVY }
const WALKABLE_Y := 0.7   # normal.y above this is ground
const OVERHANG_Y := -0.55 # normal.y below this is a ceiling

var state := State.AIR
var grip := 100.0
var wall_normal := Vector3.BACK
var last_safe := Transform3D.IDENTITY
var camera_yaw := 0.0
var health := 60.0
## Time without a melee attack on an enemy before a weapon can lunge again.
var melee_charge_wait := 0.0
## The rope the dwarf is hooked on to, if any.
var harness: RopeBase = null
## The zipline the dwarf hangs from, if any.
var zipline: Zipline = null
## Set while both hands are full, such as when hammering.
var busy := false
var tools: Array[Tool] = []
var tool_index := 0
var pack := Pack.new()
static var _shared_pack := Pack.new()
static var _shared_pack_started := false
static var _shared_slot := 0
static var _shared_weapon_active := false
## Stops arriving guns from adding their starting ammo to the carried pack again.
var restoring_inventory := false
## The chosen slot on the bar.
var slot := 0
## Something on his back instead of his son. It has follow(torso) and put_down().
var back_load: Node3D
var _bare := BareHands.new()
var _meal := Meal.new()
## How full he is, and the health that food is giving him.
var nourishment := Nourishment.new()
## Climb anywhere without rope. Kept between scenes.
static var free_climbing := false
## Holding the aim button with a gun out: he faces where the camera looks.
## Has the tool up and faces where it points. With a gun, for a moment after each shot.
var aiming := false
## The camera is close while he aims. Never with a gun.
var zooming := false

## Falling out of control, arms flailing. After a knock he also spins.
var flailing := false
var spinning := false
## The rope he could catch in a fall, and where. INF if there is none.
var catch_at := Vector3.INF
## How much of a turn is left until he can catch it: 0 is now.
var catch_wait := 1.0

var _catch_line: RopeBase = null
var _catch_lock := 0.0
var _spin_way := 1.0
var _coyote := 0.0
var _grab_lock := 0.0
## Where his feet last stood, to know how high a ledge is.
var _stood_at := 0.0
## On his way up a ledge that he caught in a jump.
var _hauling := false
## Where on the edge he took hold.
var haul_grip := Vector3.ZERO
## A flowing move: the places he passes, how fast he goes there, and when he is there.
var _flow_at: Array[Vector3] = []
var _flow_speed: Array[Vector3] = []
var _flow_when: Array[float] = []
var _flow_time := 0.0
var _leap_left := 0.0
var _leap_direction := Vector3.ZERO
var _stride := 0.0
var _safe_timer := 0.0

## A lunge carries him along and cannot be steered until it is over.
var _lunge_left := 0.0
var _lunge_time := 1.0
var _lunge_velocity := Vector3.ZERO

var _since_hurt := 100.0
## What hit him last.
var last_hit := Hit.PLAIN
## Nothing hurts him for so many seconds, such as in a roll.
var safe_for := 0.0
## Seconds until a hit of each kind counts again. For HEAVY: until he can be knocked down.
var _hit_wait: Array[float] = [0.0, 0.0, 0.0]
var _knock_left := 0.0
var _knock_way := Vector3.ZERO
var _riding := false
## Which nail the harness is locked to, unless he glides along the rope: 0 is the anchor.
var _nail := 0
## How fast he glides along the rope, below 0 towards the base, and which way the keys say.
var _glide := 0.0
var _glide_way := 0.0
var _glide_input := Vector2.ZERO
## How far he still is from the rope's path after getting on. Fades away.
var _off_path := Vector3.ZERO
var _rope_offset := 0.0
var _pushing := 0.0
## The keys that he held on his way over an edge would take him right back up. They count again once
## they have been let go.
var _wait_for_keys := false
## After coming off a line: wait until he stops or leaves before hooking on again.
var _just_unhooked := false
## Whether the line holds him back on the ground.
var _tight := false

var _zip_share := 0.0
var _zip_velocity := 0.0
var _zip_clack := 0.0

var _script_points: Array[Vector3] = []
var _script_time := 0.0
var _script_length := 1.0
var _script_end := State.GROUND
var _script_normal := Vector3.ZERO

@onready var visual: Node3D = $Visual
@onready var gun: Blunderbuss = $Visual/Blunderbuss
@onready var shotgun: Shotgun = $Visual/Shotgun
@onready var axe: Axe = $Visual/Axe
@onready var hammer: Hammer = $Visual/Hammer
@onready var zip_tool: ZipTool = $Visual/Hammer/ZipTool
@onready var son: Son = $Visual/Son
@onready var coil: Node3D = $Visual/Coil
@onready var hands: Hands = $Hands


func _enter_tree() -> void:
	var map := get_parent() as Segment
	if map and not map.separate_inventory:
		pack = _shared_pack
		restoring_inventory = _shared_pack_started


func _ready() -> void:
	add_to_group(&"player")
	grip = max_grip
	health = max_health
	last_safe = global_transform
	_stand_straight.call_deferred()
	floor_max_angle = acos(WALKABLE_Y)
	# Loose cargo is solid, but does not carry him along like a lift does. He pushes it, it
	# would push him back, and within moments he is thrown across the map.
	collision_mask |= Cargo.LOOSE
	platform_floor_layers &= ~Cargo.LOOSE
	floor_snap_length = 0.4
	if restoring_inventory:
		_restore_pack_tools()
	else:
		for child in visual.get_children():
			if child is Tool:
				tools.append(child)
				pack.add_tool(child)
	for empty: Tool in nothing_in_hand():
		empty.player = self
		visual.add_child(empty)
		tools.append(empty)
	pack.changed.connect(_on_pack_changed)
	slot = _shared_slot if restoring_inventory else 0
	var start_armed := _shared_weapon_active if restoring_inventory else tools[0] is Axe or tools[0] is Gun
	if start_armed and pack.weapon:
		equip(tools.find(pack.weapon.tool))
	else:
		select(slot)
	restoring_inventory = false
	if pack == _shared_pack:
		_shared_pack_started = true


func _restore_pack_tools() -> void:
	var available := {}
	for child in visual.get_children():
		if child is Tool:
			available[child.title] = child
			child.set_equipped(false)

	for i in Pack.SLOTS:
		var item := pack.at(i)
		if item == null or item.tool_script == null:
			continue
		var tool := available.get(item.title) as Tool
		if tool == null or tool.get_script() != item.tool_script:
			tool = item.tool_script.new()
			tool.player = self
			visual.add_child(tool)
		available.erase(item.title)
		item.tool = tool
		if tool is Gun:
			tool.rounds = item.loaded_rounds
		tools.append(tool)


func _exit_tree() -> void:
	if pack != _shared_pack:
		return
	if pack.changed.is_connected(_on_pack_changed):
		pack.changed.disconnect(_on_pack_changed)
	_shared_slot = slot
	_shared_weapon_active = weapon_active()
	for i in Pack.SLOTS:
		var item := pack.at(i)
		if item and is_instance_valid(item.tool):
			if item.tool is Gun:
				item.loaded_rounds = item.tool.rounds
			item.tool = null


func _input(_event: InputEvent) -> void:
	nourishment.idle = 0.0 # Somebody is there.


func _unhandled_input(event: InputEvent) -> void:
	for i in Pack.BAR:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			select(i)
	if event.is_action_pressed(&"cycle_weapon"):
		cycle_weapon()
	elif event.is_action_pressed(&"next_tool"):
		_select_next(1)
	elif event.is_action_pressed(&"previous_tool"):
		_select_next(-1)


## What stands in for a tool when the chosen slot has none.
func nothing_in_hand() -> Array[Tool]:
	return [_bare, _meal]


## The tool in a slot, his food, or his bare hands.
func _tool_for(on_bar: int) -> Tool:
	var item := pack.at(on_bar)
	if item and item.tool:
		return item.tool
	return _meal if item and Food.is_food(item.title) else _bare


## Chooses a slot on the bar. Without a tool or food in it, his hands are bare.
func select(on_bar: int) -> void:
	var index := tools.find(_tool_for(on_bar))
	if index >= 0:
		if tools[index] is Axe or tools[index] is Gun:
			equip(index)
			return
		slot = on_bar
		if tools[index] == _meal:
			_meal.hold(pack.at(on_bar).title)
		_hold(index)


func weapon_active() -> bool:
	return pack.weapon != null and tools[tool_index] == pack.weapon.tool


## First return from a tool to the last weapon, then cycle in pack order.
func cycle_weapon() -> void:
	if not pack.weapon or busy or is_knocked() or hands.are_full():
		return
	var current := pack.slot_of_tool(pack.weapon.tool)
	var first := 1 if weapon_active() else 0
	for offset in range(first, Pack.SLOTS + first):
		var tool := pack.tool_at((current + offset) % Pack.SLOTS)
		if tool is Axe or tool is Gun:
			if tool != tools[tool_index]:
				equip(tools.find(tool))
			return


## Weapons have their own shortcut and can stay anywhere in the pack.
func equip(index: int) -> void:
	if index < 0 or index >= tools.size():
		return
	var on_bar := pack.slot_of_tool(tools[index])
	if on_bar >= 0 and (tools[index] is Axe or tools[index] is Gun):
		pack.weapon = pack.at(on_bar)
		_hold(index)
		return
	if on_bar >= Pack.BAR:
		return
	if on_bar >= 0:
		slot = on_bar
	_hold(index)


## For places where he has nothing with him.
func leave_tools() -> void:
	for tool in tools:
		tool.set_equipped(false)
	tools = nothing_in_hand()
	tool_index = 0
	pack.clear()
	select(0)


## Gets a tool he did not have, and takes it in his hand.
func learn(tool: Tool) -> void:
	if tool in tools:
		return
	tool.player = self
	if tool.get_parent() == null:
		visual.add_child(tool)
	tools.append(tool)
	pack.add_tool(tool)
	equip(tools.size() - 1)


## To the next slot with a tool or food in it.
func _select_next(step: int) -> void:
	var start := (-1 if step > 0 else 0) if weapon_active() else slot
	for i in range(1, Pack.BAR + 1):
		var on_bar := posmod(start + i * step, Pack.BAR)
		if _tool_for(on_bar) != _bare:
			select(on_bar)
			return


func _hold(index: int) -> void:
	hands.empty()
	tool_index = index
	for i in tools.size():
		tools[i].set_equipped(i == index)
	tool_changed.emit()


## Something else may lie in the chosen slot now.
func _on_pack_changed() -> void:
	if weapon_active():
		return
	var tool := _tool_for(slot)
	if tool != tools[tool_index] or (tool == _meal and pack.at(slot).title != _meal.food):
		select(slot)


## Puts the tool in his hand away while they are needed for something else.
func show_tool(value: bool) -> void:
	tools[tool_index].set_equipped(value)


func _physics_process(delta: float) -> void:
	_grab_lock = maxf(_grab_lock - delta, 0.0)
	_lunge_left = maxf(_lunge_left - delta, 0.0)
	melee_charge_wait = maxf(melee_charge_wait - delta, 0.0)
	_since_hurt += delta
	safe_for = maxf(safe_for - delta, 0.0)
	for i in _hit_wait.size():
		_hit_wait[i] = maxf(_hit_wait[i] - delta, 0.0)
	var fed := nourishment.pass_time(delta)
	if velocity.length() > 1.0 and _input_vector().length() > 0.3:
		nourishment.idle = 0.0 # Holding a stick still counts.
	if health > 0.0:
		health = minf(health + fed, max_health)
	if _since_hurt > heal_delay and health > 0.0:
		health = minf(health + heal_per_second * delta, max_health)
	var tool := tools[tool_index]
	aiming = not is_knocked() and tool.wants_aim() and tool.can_aim() and not busy and not hands.are_full()
	zooming = aiming and tool.zooms()
	_tumble(delta)
	coil.visible = harness != null
	if harness:
		coil.scale = Vector3.ONE * lerpf(0.35, 1.0, clampf(harness.left() / harness.rope_length, 0.0, 1.0))
	if busy:
		velocity = Vector3.ZERO
		return
	if is_knocked():
		_be_knocked(delta)
		return
	match state:
		State.GROUND: _ground(delta)
		State.AIR: _air(delta)
		State.CLIMB: _climb(delta)
		State.SCRIPTED: _scripted(delta)
		State.ZIP: _zip(delta)
		State.WORK: hands.work(delta)
		State.FLY: _fly(delta)
	if state != State.ZIP and state != State.FLY and global_position.y < last_safe.origin.y - fall_limit:
		fell.emit()


## Spinning and flailing in the air, and looking out for rope to catch.
func _tumble(delta: float) -> void:
	_catch_lock = maxf(_catch_lock - delta, 0.0)
	spinning = spinning and state == State.AIR
	var wild := state == State.AIR and not aiming and (spinning or velocity.y < -FLAIL_SPEED)
	if wild != flailing:
		flailing = wild
		tools[tool_index].visible = not wild and not hands.are_full() and not tools[tool_index] is BareHands # He needs both hands.
	if spinning:
		visual.rotation.y = wrapf(visual.rotation.y + _spin_way * spin * delta, -PI, PI)
	visual.rotation.x = lerpf(visual.rotation.x, 0.5 if spinning else 0.0, 1.0 - exp(-(6.0 if spinning else 16.0) * delta))
	_find_catch()


## The rope beside him in a free fall, and how long until he faces it.
func _find_catch() -> void:
	catch_at = Vector3.INF
	_catch_line = null
	if state != State.AIR or harness or free_climbing or hands.cargo or _grab_lock > 0.0 or velocity.y > -CATCH_SPEED:
		return
	var nearest := catch_reach
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		if not line.nails.is_empty() and line.distance_to(global_position) < nearest:
			nearest = line.distance_to(global_position)
			_catch_line = line
	if _catch_line == null:
		return
	var offset := _catch_line.nearest_offset(global_position)
	catch_at = _catch_line.point_at(offset)
	catch_wait = 0.0
	if spinning:
		# Towards the rock behind the rope.
		var goal := _flat(-_catch_line.normal_at(offset))
		var left := fposmod((atan2(-goal.x, -goal.z) - visual.rotation.y) * _spin_way, TAU)
		var half := deg_to_rad(catch_window) / 2.0
		if left > half and left < TAU - half:
			catch_wait = (left - half) / (TAU - half * 2.0)


## E in a fall. Too early or too late, and his hands close on nothing.
func _try_catch() -> bool:
	if catch_at == Vector3.INF or _catch_lock > 0.0:
		return false
	if catch_wait > 0.0:
		_catch_lock = catch_pause
		Effects.play(get_parent(), global_position, Effects.swish(), 0.8, 2.0)
		return false
	var line := _catch_line
	state = State.CLIMB
	velocity = Vector3.ZERO
	spinning = false
	_wait_for_keys = true
	_follow(line)
	wall_normal = _ride_normal(_rope_offset)
	caught.emit()
	jolted.emit(0.6)
	Effects.play(get_parent(), global_position, Effects.twang())
	return true


func _input_vector() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")


## Stick or keys, turned into a flat world direction relative to the camera.
func steering() -> Vector3:
	var input := _input_vector()
	return Vector3(input.x, 0.0, -input.y).rotated(Vector3.UP, camera_yaw)


# --- Ground and air ----------------------------------------------------------

func _ground(delta: float) -> void:
	grip = minf(grip + grip_recovery * delta, max_grip)
	_stood_at = global_position.y - HALF_HEIGHT
	var wish := steering()
	var speed := hands.carry_speed if hands.cargo else aim_walk_speed if zooming else run_speed if Input.is_action_pressed(&"run") and not aiming else walk_speed
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	# Steering changes direction immediately while speed ramps up or down.
	if wish != Vector3.ZERO:
		flat = wish.normalized() * flat.length()
	flat = flat.move_toward(wish * speed, acceleration * delta)
	velocity = Vector3(flat.x, -1.0, flat.z)
	if _lunge_left > 0.0:
		_carry_lunge()
		return
	_face_walking(wish, delta)

	if Input.is_action_just_pressed(&"grab") and _use_e(wish):
		return
	if harness == null and _walked_up_to_zipline(wish):
		return
	if Input.is_action_just_pressed(&"jump") and hands.cargo == null:
		_jump()
		return
	if _pushed_against_rock(wish, delta):
		return
	if _step_up(wish):
		return
	_hold_on_ground()
	move_and_slide()
	_check_footing(delta)


## Walking against a low step he sets his foot on it and goes on at the same speed.
func _step_up(wish: Vector3) -> bool:
	if step_height <= 0.0 or harness or hands.are_full() or wish.length() < 0.3 or not is_on_floor():
		return false
	var way := wish.normalized()
	var feet := global_position + Vector3.DOWN * HALF_HEIGHT
	var front := probe(feet + Vector3.UP * 0.12, way * 0.6)
	if front.is_empty() or front.normal.y > 0.2 or way.dot(-_flat(front.normal)) < 0.3:
		return false
	var top := probe(front.position - _flat(front.normal) * 0.1 + Vector3.UP * (step_height + 0.2), Vector3.DOWN * (step_height + 0.2))
	if top.is_empty() or top.normal.y < 0.88 or not top.collider is StaticBody3D or top.collider is AnimatableBody3D or Boulder.of(top) \
			or top.position.y - feet.y > step_height + 0.03:
		return false
	var stand: Vector3 = top.position + Vector3.UP * (HALF_HEIGHT + 0.03)
	if not _has_room(stand):
		return false
	var going := Vector3(velocity.x, 0.0, velocity.z)
	var fast := maxf(going.length(), walk_speed * 0.6)
	going = way * fast
	# His foot is up before the rest of him gets there.
	var edge := global_position.lerp(stand, 0.45)
	edge.y = lerpf(global_position.y, stand.y, 0.75)
	var time := maxf(Vector2(stand.x - global_position.x, stand.z - global_position.z).length() / fast, 0.12)
	_flow([global_position, edge, stand], [going, going + Vector3.UP * (stand.y - edge.y) / time * 2.0, going],
			[0.0, time * 0.45, time])
	_flow_on(get_physics_process_delta_time())
	return true


## E on the ground. The anchor or piton he looks at comes first, then whatever he can use,
## and then his harness. True if there is nothing more to do in this moment.
func _use_e(wish: Vector3) -> bool:
	if looks_at_rope():
		if harness == null:
			return _latch_on(wish)
		unhook()
		return false
	if hands.use():
		return true
	if harness:
		unhook()
		return false
	return _try_grab(wish)


## Whether E is for the rope, because the player looks at a place to get on or off.
func looks_at_rope() -> bool:
	if state != State.GROUND or hands.boy or free_climbing:
		return false
	return not latch_target().is_empty() if harness == null else is_looking_at(harness.handle_of(locked_nail()))


func _check_footing(delta: float) -> void:
	if is_on_floor():
		_coyote = coyote_time
		_safe_timer += delta
		if _safe_timer > 0.4:
			_remember_safe_spot()
	else:
		_coyote -= delta
		if Input.is_action_pressed(&"grab"):
			_coyote = 0.0
		if _coyote <= 0.0:
			velocity.y = 0.0
			state = State.AIR


## Throws his weight forward: fast at first, then he digs in. Only from the ground.
func lunge(direction: Vector3, distance: float, time: float) -> void:
	if state != State.GROUND:
		return
	_lunge_velocity = _flat(direction) * 2.0 * distance / time
	_lunge_time = time
	_lunge_left = time


func note_melee_attack() -> void:
	melee_charge_wait = MELEE_CHARGE_PAUSE


func report_attack(enemy: Node3D, before: Variant, rolled: int, blocked := false) -> void:
	if not combat.combat_text or not is_instance_valid(enemy):
		return
	var after: Variant = enemy.get(&"health")
	var damage := rolled
	if (before is int or before is float) and (after is int or after is float):
		damage = maxi(0, roundi(float(before) - maxf(float(after), 0.0)))
	var words := "Blocked" if blocked and damage <= 0 else str(damage) if damage >= 0 else "Hit"
	attack_feedback.emit(enemy.global_position + Vector3.UP * (1.05 + HealthBars.extra_height(enemy)), words)


func _carry_lunge() -> void:
	var flat := _lunge_velocity * (_lunge_left / _lunge_time)
	# He stops at an edge instead of throwing himself off it.
	if probe(global_position + _lunge_velocity.normalized() * 0.5, Vector3.DOWN * 1.6).is_empty():
		flat = Vector3.ZERO
	velocity = Vector3(flat.x, -1.0, flat.z)
	move_and_slide()
	_check_footing(get_physics_process_delta_time())


func _jump() -> void:
	velocity.y = jump_speed
	_coyote = 0.0
	_grab_lock = 0.12
	state = State.AIR
	move_and_slide()


## Boulders are no place to stand: he slides off their front.
func _slip_off_boulder() -> bool:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var rock := (hit.get_collider() as Node).get_parent() as Boulder if hit.get_collider() is Node else null
		if rock and hit.get_normal().y > 0.5:
			velocity = rock.global_basis.z * 2.5 + Vector3.UP * 0.5
			state = State.AIR
			return true
	return false


func _air(delta: float) -> void:
	_safe_timer = 0.0
	var wish := steering()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if Input.is_action_pressed(&"grab"):
		# Reaching for rock: stay close to the edge instead of sailing past it.
		flat = flat.lerp(Vector3.ZERO, 1.0 - exp(-14.0 * delta))
	elif wish != Vector3.ZERO:
		flat = flat.move_toward(wish * maxf(walk_speed, flat.length()), air_acceleration * delta)
	velocity = Vector3(flat.x, maxf(velocity.y - gravity * delta, -max_fall_speed), flat.z)
	if Input.is_action_just_pressed(&"grab") and _try_catch():
		return
	if not spinning:
		_face_walking(wish, delta)
	move_and_slide()

	if is_on_floor():
		if not _slip_off_boulder():
			state = State.GROUND
		return
	_keep_hold()
	if harness and velocity.y < 0.0 and harness.distance_to(global_position) > tether:
		_caught_by_rope()
		return
	if _grab_ledge(wish):
		return
	if _grab_lock <= 0.0 and grip > 1.0 and not spinning:
		# Holding grab reaches for rock on any side. Otherwise push towards it.
		if Input.is_action_pressed(&"grab"):
			_try_grab(wish)
		elif wish.length() > 0.3:
			var hit := probe(global_position, wish.normalized() * 0.85)
			if _climbable(hit) and _may_climb() and wish.normalized().dot(-_flat(hit.normal)) > 0.4:
				_start_climb(hit)


## Jumping towards a ledge that is not too high he catches its edge and pulls himself up.
## Not from a rope: there the way up is an exit.
func _grab_ledge(wish: Vector3) -> bool:
	if harness or spinning or back_load or hands.are_full() or _grab_lock > 0.0 or wish.length() < 0.3 \
			or velocity.y > 4.5 or velocity.y < -8.0:
		return false
	var way := wish.normalized()
	var high := global_position + Vector3.UP * 1.15
	if not probe(global_position, Vector3.UP * 1.15).is_empty():
		return false
	for far: float in [0.5, 0.75, 1.0]:
		if not probe(high, way * far).is_empty():
			return false
		var top := probe(high + way * far, Vector3.DOWN * 1.6)
		# What he can simply jump onto he only catches when the jump turns out too short.
		if not _is_ledge(top) or (velocity.y > 2.0 and top.position.y - _stood_at < 1.3):
			continue
		var front := probe(Vector3(global_position.x, top.position.y - 0.12, global_position.z), way * (far + 0.1))
		if front.is_empty() or way.dot(-_flat(front.normal)) < 0.5:
			continue
		var out := _flat(front.normal)
		var floor_there := probe(Vector3(front.position.x, top.position.y + 0.5, front.position.z) - out * 0.45, Vector3.DOWN)
		if not _is_ledge(floor_there):
			continue
		var stand: Vector3 = floor_there.position + Vector3.UP * (HALF_HEIGHT + 0.06)
		if not _has_room(stand):
			continue
		wall_normal = front.normal
		haul_grip = Vector3(front.position.x, top.position.y, front.position.z)
		_haul(stand, out, way)
		Effects.play(get_parent(), front.position, Effects.bonk(), 1.3, -13.0)
		Effects.dust(get_parent(), front.position, out, 0.4, Color(0.75, 0.72, 0.68))
		return true
	return false


## One movement from the jump, up past the edge and on across the top: he never hangs still,
## and goes on at the speed he came with.
func _haul(stand: Vector3, out: Vector3, way: Vector3) -> void:
	var fast := clampf(Vector2(velocity.x, velocity.z).length(), walk_speed, run_speed)
	if Input.is_action_pressed(&"run"):
		fast = run_speed
	var over := haul_grip + out * 0.14
	over.y = stand.y - 0.1
	var pull := maxf(ledge_time * (over.y - global_position.y) / 1.4, 0.12)
	var from := Vector3(velocity.x, 0.0, velocity.z).slide(out) + Vector3.UP * clampf(velocity.y, -2.0, 4.5)
	var inwards := way * fast
	var time := pull + over.distance_to(stand) / (fast * 0.8)
	_flow([global_position, over, stand], [from, inwards * 0.6 + Vector3.UP * 1.6, inwards], [0.0, pull, time])
	_hauling = true


## Level ground that stays where it is, and low enough.
func _is_ledge(top: Dictionary) -> bool:
	return not top.is_empty() and top.normal.y > 0.88 and top.collider is StaticBody3D \
			and not top.collider is AnimatableBody3D and not Boulder.of(top) \
			and top.position.y - _stood_at <= ledge_highest


## Latched on, walking into the rock is enough to start climbing.
func _pushed_against_rock(wish: Vector3, delta: float) -> bool:
	var ready_to_climb := harness != null and _may_climb()
	var hit := probe(global_position, wish.normalized() * 0.75) if ready_to_climb and wish.length() > 0.5 else {}
	if not _climbable(hit) or wish.normalized().dot(-_flat(hit.normal)) < 0.6:
		_pushing = 0.0
		return false
	_pushing += delta
	if _pushing < 0.2:
		return false
	_pushing = 0.0
	_start_climb(hit)
	return true


## Only spots with solid ground around them count, so a fall never puts you
## back on the very edge you slipped from.
func _remember_safe_spot() -> void:
	for offset: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var floor_there := probe(global_position + offset * 0.8, Vector3.DOWN * 1.6)
		# Drawbridges, carts and barrels may be gone by the time he is put back.
		if floor_there.is_empty() or floor_there.collider is AnimatableBody3D or floor_there.collider is Cargo:
			return
	_safe_timer = 0.0
	last_safe = global_transform


func respawn() -> void:
	unhook()
	hands.empty()
	_leave_zipline()
	global_transform = Transform3D(Basis.IDENTITY, last_safe.origin)
	if not last_safe.basis.is_equal_approx(Basis.IDENTITY):
		visual.rotation.y = last_safe.basis.get_euler().y
	velocity = Vector3.ZERO
	grip = max_grip
	state = State.AIR
	reset_physics_interpolation()


func _face_walking(wish: Vector3, delta: float) -> void:
	if aiming:
		face(tools[tool_index].aim_direction(), delta, aim_turn_speed)
	else:
		face(wish, delta)


func face(direction: Vector3, delta: float, speed := turn_speed) -> void:
	direction.y = 0.0
	if direction.length_squared() > 0.01:
		var yaw := atan2(-direction.x, -direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-speed * delta))


# --- God mode ------------------------------------------------------------------

## For trying things out: flies where the camera looks, and nothing hurts him. False
## while his hands are in the middle of something.
func start_flying() -> bool:
	if busy:
		return false
	unhook()
	_leave_zipline()
	if hands.cart or hands.winch:
		hands.stop_working()
	_lunge_left = 0.0
	velocity = Vector3.ZERO
	state = State.FLY
	return true


func stop_flying() -> void:
	velocity = Vector3.ZERO
	state = State.AIR


func _fly(delta: float) -> void:
	var input := _input_vector()
	var view := get_viewport().get_camera_3d().global_basis
	var wish := (view.x * input.x - view.z * input.y).limit_length()
	wish.y += Input.get_action_strength(&"jump") - Input.get_action_strength(&"let_go")
	var speed := fly_speed * (fly_boost if Input.is_action_pressed(&"run") else 1.0)
	velocity = velocity.lerp(wish.limit_length() * speed, 1.0 - exp(-8.0 * delta))
	_face_walking(wish, delta)
	# Sliding along everything as if nothing were a floor.
	motion_mode = MOTION_MODE_FLOATING
	move_and_slide()
	motion_mode = MOTION_MODE_GROUNDED


# --- Health and knocks -------------------------------------------------------

## Whether that would hurt him now. Small spiders wait for it.
func can_be_hit(hit := Hit.PLAIN) -> bool:
	if health <= 0.0 or state == State.FLY or safe_for > 0.0 or is_knocked():
		return false
	return hit == Hit.HEAVY or _hit_wait[hit] <= 0.0


func take_bite(from: Vector3, damage := 12.0, hit := Hit.PLAIN) -> void:
	if not can_be_hit(hit):
		return
	last_hit = hit
	_since_hurt = 0.0
	health = maxf(health - damage, 0.0)
	var way := _flat(global_position - from)
	way = way.normalized() if way.length() > 0.05 else visual.global_basis.z
	match hit:
		Hit.PLAIN:
			_hit_wait[Hit.PLAIN] = 0.6
			push(way * 5.0)
		Hit.LIGHT:
			_hit_wait[Hit.LIGHT] = light_gap
			Effects.play(get_parent(), from, DuelSounds.nip(), randf_range(0.92, 1.12), 2.0)
			jerked.emit(way, 0.4)
		Hit.HEAVY:
			_hit_wait[Hit.PLAIN] = 0.6
			Effects.play(get_parent(), global_position, DuelSounds.thud(), 1.1, 5.0)
			Effects.play(get_parent(), global_position, Effects.bonk(), 0.55, 1.0)
			jerked.emit(way, 1.0)
	hurt.emit()
	if health <= 0.0:
		died.emit()
	elif hit == Hit.HEAVY and _hit_wait[Hit.HEAVY] <= 0.0:
		_knock_down(way)


func is_knocked() -> bool:
	return _knock_left > 0.0


## Thrown back, and nothing he can do about it but roll.
func _knock_down(way: Vector3) -> void:
	_hit_wait[Hit.HEAVY] = knock_time + steady_time
	if tools[tool_index] is Axe:
		tools[tool_index].break_off(0.0)
	if is_on_wall_side() or state == State.ZIP or (harness and state != State.GROUND):
		knock_loose(way * 3.0 + Vector3.UP)
		return
	if state != State.GROUND and state != State.AIR:
		return
	_lunge_left = 0.0
	_knock_way = way
	_knock_left = knock_time


func _be_knocked(delta: float) -> void:
	_knock_left -= delta
	# Fast at first, and standing still at the end.
	var flat := _knock_way * 2.0 * knock_distance / knock_time * maxf(_knock_left, 0.0) / knock_time
	if state == State.GROUND and probe(global_position + _knock_way * 0.5, Vector3.DOWN * 1.6).is_empty():
		flat = Vector3.ZERO # Not over an edge.
	velocity = Vector3(flat.x, -1.0 if state == State.GROUND else maxf(velocity.y - gravity * delta, -max_fall_speed), flat.z)
	move_and_slide()
	if state == State.GROUND:
		_check_footing(delta)
	elif is_on_floor():
		state = State.GROUND


## On his feet at once, for a roll.
func get_up() -> void:
	_knock_left = 0.0


## Why he can't eat this now, or "".
func why_not_eat(title: String) -> String:
	return nourishment.objection(title, health, max_health)


## Eats one from the pack. True if he did.
func eat(title: String) -> bool:
	var no := why_not_eat(title)
	if no or pack.count(title) == 0 or health <= 0.0:
		if no:
			notice.emit(no)
			Effects.play(get_parent(), global_position, Effects.click(), 0.5, 2.0)
		return false
	health = minf(health + nourishment.eat(title), max_health)
	Effects.play(get_parent(), global_position, Food.crunch(), 1.2 if title == Food.APPLE else 0.85, 2.0)
	pack.take(title, 1)
	return true


func is_holding_food() -> bool:
	return tools[tool_index] == _meal and _meal.food != "" and Food.is_food(_meal.food)


func held_food() -> String:
	return _meal.food


## A sudden shove, for bites and recoil.
func push(impulse: Vector3) -> void:
	if state == State.GROUND or state == State.AIR:
		if _lunge_left > 0.0: # Knocked out of a lunge.
			_lunge_left = 0.0
			velocity = Vector3.ZERO
		velocity += impulse


## Only the visual part ever turns. If the whole player did, he would walk one way and
## face another. A map may still put him down turned: that moves over to the visual part.
func _stand_straight() -> void:
	visual.rotation.y = wrapf(visual.rotation.y + global_rotation.y, -PI, PI)
	global_basis = Basis.IDENTITY
	last_safe.basis = Basis.IDENTITY
	reset_physics_interpolation()


func place(at: Transform3D) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at.origin)
	visual.rotation.y = at.basis.get_euler().y
	last_safe = global_transform
	velocity = Vector3.ZERO
	reset_physics_interpolation()


# --- Climbing ----------------------------------------------------------------

func _try_grab(wish: Vector3) -> bool:
	if not _may_climb():
		return false
	var facing := -visual.global_basis.z
	var directions: Array[Vector3] = []
	if wish.length() > 0.3:
		directions.append(wish.normalized())
	directions.append_array([facing, -facing, facing.rotated(Vector3.UP, PI / 2), facing.rotated(Vector3.UP, -PI / 2)])
	for direction in directions:
		var hit := probe(global_position, direction * 1.2)
		if _climbable(hit):
			_start_climb(hit)
			return true
	return false


func _start_climb(hit: Dictionary) -> void:
	state = State.CLIMB
	velocity = Vector3.ZERO
	wall_normal = hit.normal
	_leap_left = 0.0
	_riding = false
	_keep_hold()


func _let_go(push := Vector3.ZERO) -> void:
	state = State.AIR
	velocity = push
	_grab_lock = 0.45
	_riding = false


func _climb(delta: float) -> void:
	var input := _input_vector()
	if input.length() < 0.2:
		_wait_for_keys = false
	elif _wait_for_keys:
		input = Vector2.ZERO
	var right := Vector3.UP.cross(wall_normal).normalized()
	var up := wall_normal.cross(right).normalized()

	if Input.is_action_just_pressed(&"let_go"):
		_let_go()
		return
	if Input.is_action_just_pressed(&"grab"):
		_e_on_wall()
		if state != State.CLIMB:
			return
	if Input.is_action_just_pressed(&"run") and harness and not hammer.equipped and hammer in tools:
		equip(tools.find(hammer)) # Shift is for pitons here, whatever he has in hand.
	if harness and _leap_left <= 0.0 and not Input.is_action_just_pressed(&"jump") and _ride(input, delta):
		return
	if Input.is_action_just_pressed(&"jump") and _leap_left <= 0.0:
		_riding = false
		if input.length() < 0.3:
			_let_go(_flat(wall_normal) * 4.0 + Vector3.UP * 4.0)
			return
		if _spend_grip(grip_leap):
			_leap_left = leap_time
			_leap_direction = Vector3(input.x, input.y, 0.0).normalized()

	var leaping := _leap_left > 0.0
	var move := input
	var speed := climb_speed
	if leaping:
		_leap_left -= delta
		move = Vector2(_leap_direction.x, _leap_direction.y)
		speed = leap_speed
	elif input.length() > 0.1:
		_stride += delta * climb_strides_per_second * PI
		speed *= lerpf(1.0, absf(sin(_stride)) * 1.57, climb_rhythm)

	if not _spend_grip((grip_climbing if move.length() > 0.1 else grip_hanging) * delta):
		_let_go()
		return

	if move.y > 0.1:
		if harness and not free_climbing:
			# The harness does not let him over an edge. He needs an exit there.
			if _is_under_edge(up):
				move.y = 0.0
				if input.y > 0.3:
					_say_exit()
		elif move.y > 0.3 and _try_pull_up():
			return
	if absf(move.x) > 0.3:
		var side := right * signf(move.x)
		if _try_corner(side):
			return
		# No rock ahead to hold on to: stay put instead of sliding into the air.
		if not _climbable(probe(global_position + side * 0.4, -wall_normal * 1.3)):
			move.x = 0.0

	# Average a few contacts so faceted rock feels continuous.
	var normal_sum := Vector3.ZERO
	var gap_sum := 0.0
	var contacts := 0
	for offset: Vector3 in [Vector3.ZERO, right * 0.3, -right * 0.3, up * 0.45, -up * 0.45]:
		var hit := probe(global_position + offset, -wall_normal * 1.4)
		if _climbable(hit):
			normal_sum += hit.normal
			gap_sum += (global_position + offset - hit.position).dot(wall_normal)
			contacts += 1
	if contacts == 0:
		_let_go()
		return
	wall_normal = wall_normal.slerp(normal_sum.normalized(), 1.0 - exp(-9.0 * delta)).normalized()

	velocity = (right * move.x + up * move.y) * speed
	if harness:
		velocity = _hold_back(velocity, delta)
	velocity += wall_normal * clampf((wall_gap - gap_sum / contacts) * 8.0, -3.0, 3.0)
	face(-_flat(wall_normal), delta)
	move_and_slide()

	if move.y < -0.1 and is_on_floor() and not _is_above_boulder():
		state = State.GROUND


func _is_above_boulder() -> bool:
	return Boulder.of(probe(global_position, Vector3.DOWN * (HALF_HEIGHT + 0.5))) != null


func _spend_grip(amount: float) -> bool:
	if not grip_enabled or not free_climbing:
		return true
	if grip < amount:
		return false
	grip -= amount
	return true


## Whether there is no more rock to hold on to above him.
func _is_under_edge(up: Vector3) -> bool:
	for high: float in [0.75, 0.6]:
		if _climbable(probe(global_position + up * high + wall_normal * 0.1, -wall_normal * 1.5)):
			return false
	return true


## At the top of a wall without an exit.
func _say_exit() -> void:
	if not hammer.has_hint() and not _is_at_anchor():
		hammer.tell(global_position + Vector3.UP * (HALF_HEIGHT + 0.5), "hold and place an exit", &"run")


## Reached the top of the rock, climbing without rope: pull up onto the ledge if there is one.
func _try_pull_up() -> bool:
	var inward := -_flat(wall_normal)
	if not probe(global_position + Vector3.UP * 0.75, inward * 1.1).is_empty():
		return false
	var hit := probe(global_position + Vector3.UP * 0.75 + inward * 0.95, Vector3.DOWN * 1.5)
	if hit.is_empty() or hit.normal.y < WALKABLE_Y or Boulder.of(hit):
		return false
	var target: Vector3 = hit.position + Vector3.UP * (HALF_HEIGHT + 0.06)
	var above := Vector3(global_position.x, target.y + 0.1, global_position.z)
	if not _has_room(target):
		return false
	_play([global_position, above, target], pull_up_time, State.GROUND, Vector3.ZERO)
	return true


## Climb around corners: inside ones (rock ahead) and outside ones (rock ends).
func _try_corner(side: Vector3) -> bool:
	var ahead := probe(global_position, side * 0.7)
	if _climbable(ahead) and ahead.normal.dot(wall_normal) < 0.75:
		_turn_onto(ahead, 0.3)
		return true
	var out := global_position + side * 0.6
	if not probe(out, -wall_normal * 1.4).is_empty():
		return false
	var around := probe(out - wall_normal * 1.0, -side * 1.2)
	if _climbable(around) and around.normal.dot(wall_normal) < 0.75:
		_turn_onto(around, 0.45)
		return true
	return false


func _turn_onto(hit: Dictionary, time: float) -> void:
	var target: Vector3 = hit.position + hit.normal * (wall_gap + 0.02)
	if not _has_room(target) or (harness and _nail_position(_nail).distance_to(target) > tether):
		return
	var middle: Vector3 = (global_position + target) / 2.0 + (wall_normal + hit.normal) * 0.12
	_play([global_position, middle, target], time, State.CLIMB, hit.normal)


# --- Rope ----------------------------------------------------------------------

func unhook() -> void:
	if harness:
		harness = null
		_riding = false
		_just_unhooked = true
		Effects.play(get_parent(), global_position, Effects.clack(), 0.8, 3.0)


## Walking towards the start of a zipline with the camera on it gets on. True if he did.
func _walked_up_to_zipline(wish: Vector3) -> bool:
	if zooming or hands.cargo:
		return false
	var zip: Zipline = null
	var nearest := auto_hook_reach
	var towards := Vector3.ZERO
	for other: Zipline in get_tree().get_nodes_in_group(&"ziplines"):
		var to := other.start_ground - global_position
		var distance := Vector2(to.x, to.z).length()
		if other.finished and distance < nearest and absf(to.y) < auto_hook_reach:
			nearest = distance
			zip = other
			towards = _flat(to)
	if zip == null or wish.length() < 0.3:
		_just_unhooked = false
		return false
	var looking := Vector3.FORWARD.rotated(Vector3.UP, camera_yaw)
	if _just_unhooked or wish.normalized().dot(towards) < 0.7 or looking.dot(towards) < cos(deg_to_rad(auto_hook_angle)):
		return false
	ride_zipline(zip)
	return true


func _may_climb() -> bool:
	if hands.cargo:
		return false
	return free_climbing or (harness != null and _nail_position(_nail).distance_to(global_position) <= tether)


## Onto the rope at some point along it, at once.
func _board(offset: float) -> void:
	_rope_offset = clampf(offset, minf(0.4, harness.used()), harness.used())
	wall_normal = harness.normal_at(_rope_offset)
	global_position = _ride_position(_rope_offset)
	velocity = Vector3.ZERO
	visual.rotation.y = atan2(wall_normal.x, wall_normal.z)
	state = State.CLIMB
	_riding = true
	_glide = 0.0
	_glide_way = 0.0
	_off_path = Vector3.ZERO


## The path he glides along: on the rock behind the rope, with its corners rounded off.
func _ride_position(offset: float) -> Vector3:
	var sum := Vector3.ZERO
	for i in PATH_SAMPLES:
		var at := _path_sample(offset, i)
		sum += harness.rock_at(at) + harness.normal_at(at) * wall_gap
	return sum / PATH_SAMPLES


func _ride_normal(offset: float) -> Vector3:
	var sum := Vector3.ZERO
	for i in PATH_SAMPLES:
		sum += harness.normal_at(_path_sample(offset, i))
	return sum.normalized()


## Evenly spread around `offset`, closer together near the ends of the rope.
func _path_sample(offset: float, i: int) -> float:
	var reach := minf(PATH_ROUNDING, minf(offset, maxf(harness.used() - offset, 0.0)))
	return offset + reach * (2.0 * i / (PATH_SAMPLES - 1) - 1.0)


## Gliding along rope that is already up, locked to its path. Unfinished rope stops at its
## last nail. E, jumping or letting go gets him off it. False means: climb normally.
func _ride(input: Vector2, delta: float) -> bool:
	if not _riding or harness.nails.is_empty():
		_riding = false
		return false
	var pushing := input.length() > 0.3
	var towards := input.normalized()
	if pushing:
		var normal := harness.normal_at(_rope_offset)
		var right := Vector3.UP.cross(normal).normalized()
		var most := maxf(_best_along(towards), 0.4) + 0.05
		var turn := {}
		for other in harness.turn_offs(_rope_offset, 0.5):
			var share := towards.dot(Vector2(other.way.dot(right), other.way.dot(normal.cross(right).normalized())))
			if share > most:
				most = share
				turn = other
		if not turn.is_empty():
			_ride_on(turn.line, turn.offset)
			return true

	if not pushing:
		_glide_way = 0.0
	else:
		var along := _along_rope(towards)
		# The same keys keep him going the same way around bends in the rope.
		if _glide_way == 0.0 or towards.dot(_glide_input) < 0.9 or along * _glide_way < -0.75:
			_glide_way = signf(along) if absf(along) > 0.3 else 0.0
	_glide_input = towards
	_glide = move_toward(_glide, _glide_way * rope_speed, rope_acceleration * delta)

	var next := _rope_offset + _glide * delta
	if _glide > 0.0:
		if next >= harness.used():
			var into := harness.joint()
			if not into.is_empty():
				_ride_on(into.line, into.line.offset_of(into.index))
				return true
			next = harness.used() # The far anchor, or the stump.
			_glide = 0.0
	elif _glide < 0.0 and next < 0.4:
		if harness is Branch:
			var on := harness as Branch
			_ride_on(on.line, on.line.offset_of(on.index))
			return true
		next = 0.4
		_glide = 0.0
	_rope_offset = next
	_nail = nearest_nail(harness)
	wall_normal = _ride_normal(next)
	velocity = Vector3.ZERO
	_off_path *= exp(-12.0 * delta)
	global_position = _ride_position(next) + _off_path
	face(-_flat(wall_normal), delta)
	return true


## The same, whichever way that is, but only where the rope does go on.
func _best_along(towards: Vector2) -> float:
	var along := _along_rope(towards)
	var stuck := (along > 0.0 and _rope_offset > harness.used() - 0.1 and harness.joint().is_empty()) \
			or (along < 0.0 and _rope_offset < 0.5 and not harness is Branch)
	return 0.0 if stuck else absf(along)


## How much a push on the keys points along the rope: 1 towards its end, -1 its base.
func _along_rope(towards: Vector2) -> float:
	var normal := harness.normal_at(_rope_offset)
	var right := Vector3.UP.cross(normal).normalized()
	var tangent := harness.tangent_at(_rope_offset)
	# Across a ledge, in towards the mountain counts as up.
	return towards.dot(Vector2(tangent.dot(right), tangent.dot(normal.cross(right).normalized()) - tangent.dot(normal)).normalized())


# --- The nail that the harness is locked to ------------------------------------------

## 0 for the base, 1 for the first nail and so on.
func nearest_nail(line: RopeBase) -> int:
	var best := 0
	var nearest := line.anchor.global_position.distance_to(global_position)
	for i in line.nails.size():
		var distance: float = line.nails[i].position.distance_to(global_position)
		if distance < nearest:
			nearest = distance
			best = i + 1
	return best


func _nail_position(index: int) -> Vector3:
	return harness.hook_point(index)


## How far along the rope that nail is, for the harness line.
func nail_offset() -> float:
	return harness.offset_of(_nail)


## The nail the harness is locked to, for the hammer.
func locked_nail() -> int:
	return mini(_nail, harness.nails.size())


## Whether he can start or go on building from here: not while he glides.
func is_on_nail() -> bool:
	return harness != null and not _riding


## The closest nail or anchor of any line that he could climb around, leaving one out: its
## line and index. Empty if there is none.
func _other_hold(line: RopeBase, index: int) -> Dictionary:
	var best := {}
	var nearest := tether
	for other: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		for i: int in other.own_points():
			var distance := other.hook_point(i).distance_to(global_position)
			if (other != line or i != index) and distance <= nearest:
				nearest = distance
				best = {"line": other, "index": i}
	return best


func is_held_without(line: RopeBase, index: int) -> bool:
	return not _other_hold(line, index).is_empty()


## A nail or anchor is about to go. If it holds him, the harness moves to another one.
func lose_hold(line: RopeBase, index: int) -> void:
	if harness != line or (_rope_offset <= line.offset_of(index - 1) if _riding else _nail != index):
		return
	var other := _other_hold(line, index)
	if other.is_empty():
		unhook()
	else:
		lock_to(other.line, other.index)


## Jumping around he stays locked to his nail, but one that is too far away is no use.
func _keep_hold() -> void:
	if harness == null:
		return
	if _nail_position(_nail).distance_to(global_position) > tether:
		_nail = nearest_nail(harness)
	_settle()


## Where lines meet, the nail belongs to one of them.
func _settle() -> void:
	var there := RopeBase.settled(harness, _nail)
	harness = there[0]
	_nail = there[1]


func is_gliding() -> bool:
	return _riding


## Whether he climbs freely around a nail or base.
func is_locked() -> bool:
	return harness != null and not _riding and state in [State.CLIMB, State.SCRIPTED]


func nail_position() -> Vector3:
	return _nail_position(_nail)


## E on the wall. Next to an anchor it takes him onto the ground there. Otherwise it
## switches between the rope and the nearest nail.
func _e_on_wall() -> void:
	if harness == null or _leap_left > 0.0:
		return
	if _riding:
		_nail = nearest_nail(harness)
		_settle()
	if _is_at_anchor():
		_step_off()
	elif _riding:
		lock_to(harness, _nail)
	else:
		var line := _rope_beside()
		if line:
			_follow(line)
		else:
			Effects.play(get_parent(), global_position, Effects.click(), 0.5, 2.0)


## Whether he is right next to the anchor he is locked to, if it is one.
func _is_at_anchor() -> bool:
	return harness.is_anchor(_nail) and _nail_position(_nail).distance_to(global_position) <= base_reach


## The closest rope that he can reach from the wall, his own or another. Null if there is none.
func _rope_beside() -> RopeBase:
	var best: RopeBase = null
	var nearest := rope_reach
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		if not line.nails.is_empty() and line.distance_to(global_position) < nearest:
			nearest = line.distance_to(global_position)
			best = line
	return best


## From the wall onto a line right beside him, in a glide.
func _follow(line: RopeBase) -> void:
	harness = line
	_clip_on()
	_rope_offset = clampf(line.nearest_offset(global_position), minf(0.4, line.used()), line.used())
	_off_path = global_position - _ride_position(_rope_offset)
	_riding = true
	_glide = 0.0
	_glide_way = 0.0


func _clip_on() -> void:
	Effects.play(get_parent(), global_position, Effects.clack(), 1.25, 3.0)
	jolted.emit(0.12)


## E on the ground, at the anchor or nail he looks at: onto its rope, or onto the wall
## beside it if it has none. True if he left the ground.
func _latch_on(wish: Vector3) -> bool:
	var spot := latch_target()
	if spot.is_empty() or (wish.length() > 0.3 and wish.normalized().dot(_flat(spot.at - global_position)) < 0.3):
		return false
	var line: RopeBase = spot.line
	var from := global_position
	if line.nails.is_empty():
		var hit := wall_at(line.post_of(0))
		if hit.is_empty():
			hammer.complain(spot.at, "no room to climb")
			return false
		lock_to(line, 0)
		_start_climb(hit)
		global_position = hit.position + hit.normal * (wall_gap + 0.02)
	else:
		harness = line
		_clip_on()
		_board(line.offset_of(spot.index))
	visual.rotation.y = atan2(wall_normal.x, wall_normal.z)
	if line.is_anchor(spot.index) and line.post_of(spot.index).ledge:
		_swing_over(from, line.post_of(spot.index))
	return true


## From the top of a ledge down to where he hangs now.
func _swing_over(from: Vector3, post: Dictionary) -> void:
	var to := global_position
	var riding := _riding
	var out: Vector3 = post.at.origin + post.at.basis.z * 0.5
	out.y = from.y + 0.1
	global_position = from
	_play([from, out, to], 0.35, State.CLIMB, wall_normal)
	_riding = riding
	_wait_for_keys = true


## The rock beside an anchor where he can hang on. Empty if there is none.
func wall_at(post: Dictionary) -> Dictionary:
	var out: Vector3 = post.at.basis.z
	for down: float in ([0.55, 0.8, 1.1] if post.ledge else [0.0, -0.3, -0.6]):
		var hit := probe(post.at.origin + out * 0.7 + Vector3.DOWN * down, -out * 1.8)
		if _climbable(hit) and _has_room(hit.position + hit.normal * (wall_gap + 0.02)):
			return hit
	return {}


## The anchor or nail within reach that he looks at: its line, index and place. Empty if
## there is none.
func latch_target() -> Dictionary:
	if free_climbing or harness or hands.cargo or state != State.GROUND:
		return {}
	var best := {}
	var nearest := looking_at
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		for i: int in line.own_points():
			var at := line.handle_of(i)
			var off := _off_view(at)
			if off < nearest and line.hook_point(i).distance_to(global_position) <= base_reach:
				nearest = off
				best = {"line": line, "index": i, "at": at}
	return best


## How far something is from the middle of the screen, as a share of its height.
func _off_view(at: Vector3) -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(at):
		return INF
	var room := get_viewport().get_visible_rect().size
	return camera.unproject_position(at).distance_to(room / 2.0) / room.y


func is_looking_at(at: Vector3) -> bool:
	return _off_view(at) < looking_at


## What to show the player about the rope right now, see Hint.
func hint() -> Dictionary:
	if free_climbing or not state in [State.GROUND, State.CLIMB]:
		return {}
	if hammer.has_hint():
		return hammer.hint()
	if harness == null:
		var spot := latch_target()
		return _climb_tip() if spot.is_empty() else {"at": spot.at, "key": &"grab", "text": "latch on"}
	if _tight:
		return {"at": global_position + Vector3.UP * HALF_HEIGHT, "key": &"grab", "text": "unlatch"}
	var index := nearest_nail(harness) if _riding else locked_nail()
	var at := harness.handle_of(index)
	var text := ""
	if state == State.GROUND:
		text = "unlatch"
	elif harness.is_anchor(index) and _nail_position(index).distance_to(global_position) <= base_reach:
		text = "climb up" if harness.post_of(index).ledge else "step off"
	elif _riding:
		text = "lock harness"
	else:
		var line := _rope_beside()
		if line:
			at = line.point_at(line.nearest_offset(global_position))
			text = "follow rope"
	return {"at": at, "key": &"grab", "text": text} if text and is_looking_at(at) else {}


## Tells where to begin, until he has put up his first anchor.
func _climb_tip() -> Dictionary:
	if state != State.GROUND or get_tree().get_first_node_in_group(&"rope_bases"):
		return {}
	for tip: Node3D in get_tree().get_nodes_in_group(&"climb_tips"):
		# It is there to be found, so it does not take much aim.
		if tip.global_position.distance_to(global_position) < TIP_REACH and _off_view(tip.global_position) < looking_at * 2.0:
			return {"at": tip.global_position, "key": _key_for(hammer), "text": "place anchor to climb"}
	return {}


## What to press to use a tool: a click, its number on the bar, or the pack it lies in.
func _key_for(tool: Tool) -> StringName:
	if tool.equipped:
		return &"run" if tool == hammer else &"fire"
	if tool is Axe or tool is Gun:
		return &"cycle_weapon"
	var on_bar := pack.slot_of_tool(tool)
	return StringName("slot_%d" % (on_bar + 1)) if on_bar >= 0 and on_bar < Pack.BAR else &"inventory"


## Holds the harness to one nail: 0 is the base.
func lock_to(line: RopeBase, index: int) -> void:
	harness = line
	_nail = index
	_settle()
	_riding = false
	var at := _nail_position(_nail)
	var out := harness.normal_at(nail_offset())
	Effects.play(get_parent(), at, Effects.clack(), 0.9, 5.0)
	Effects.play(get_parent(), at, Effects.clang(), 1.9, -8.0)
	Effects.burst(get_parent(), at, out, 8, 2.5, 0.022, Color(1.0, 0.85, 0.5), 0.3)
	jolted.emit(0.22)


## From one line to another where it splits off.
func _ride_on(line: RopeBase, offset: float) -> void:
	harness = line
	_rope_offset = offset
	_riding = true
	_glide_way = 0.0
	_off_path = global_position - _ride_position(offset)


## After rope came down: hold on to what is left of it, or fall.
func check_rope() -> void:
	var line := harness
	while line is Branch and (line as Branch).torn:
		line = (line as Branch).line
	if line == null:
		return
	var on_wall := state == State.CLIMB or state == State.SCRIPTED
	var lost := line != harness or (_riding and _rope_offset > line.used()) or line.distance_to(global_position) > tether
	if line != harness or _nail > line.nails.size():
		_nail = nearest_nail(line)
	harness = line
	_settle()
	if line.nails.is_empty() and (on_wall or state == State.AIR) and lost:
		harness = null
	if lost and on_wall:
		hammer.cancel()
		_let_go(_flat(wall_normal) * 2.0)


## Whether he hangs on the wall, or is on his way over an edge or around a corner.
func is_on_wall_side() -> bool:
	return state == State.CLIMB or (state == State.SCRIPTED and (is_hauling() or _script_end == State.CLIMB))


## Butted off the wall, out of his harness: nothing catches him. The rope stays up.
func knock_loose(impulse: Vector3) -> void:
	if state == State.FLY:
		return
	throw_off(impulse)
	unhook()
	Effects.play(get_parent(), global_position, Effects.clang(), 0.6, 4.0)


## Swept off the wall. What rope he still has catches him.
func throw_off(impulse: Vector3) -> void:
	if state == State.FLY:
		return
	hammer.cancel()
	_leave_zipline()
	_lunge_left = 0.0
	_let_go(impulse)
	spinning = true
	_spin_way = 1.0 if randf() < 0.5 else -1.0
	jolted.emit(1.0)


## Onto the ground next to the anchor he is at: down from a wall, or up onto a ledge.
func _step_off() -> void:
	var post := harness.post_of(_nail)
	var out: Vector3 = post.at.basis.z
	var stand := beside(post)
	if stand == Vector3.INF:
		stand = post.at.origin + (Vector3.UP * (HALF_HEIGHT + AnchorPost.BELOW_EDGE) - out * 0.6 if post.ledge else out * 0.7)
	var middle := (global_position + stand) / 2.0 + Vector3.UP * 0.15
	if post.ledge:
		middle = Vector3(global_position.x, stand.y + 0.1, global_position.z)
	unhook()
	_play([global_position, middle, stand], 0.35 if post.ledge else 0.2, State.GROUND, Vector3.ZERO)


## Where he can stand next to an anchor. INF if there is no room.
func beside(post: Dictionary) -> Vector3:
	var ways: Array[Vector3] = [Vector3(0, 0, 0.7), Vector3(0.5, 0, 0.6), Vector3(-0.5, 0, 0.6), Vector3(0, 0, 1.0)]
	if post.ledge:
		ways = [Vector3(0, 0, -0.75), Vector3(0.4, 0, -0.7), Vector3(-0.4, 0, -0.7), Vector3(0, 0, -1.1)]
	for way in ways:
		var hit := probe(post.at * way + Vector3.UP * (1.1 if post.ledge else 0.3), Vector3.DOWN * 1.9)
		if hit.is_empty() or hit.normal.y < WALKABLE_Y:
			continue
		var stand: Vector3 = hit.position + Vector3.UP * (HALF_HEIGHT + 0.06)
		if _has_room(stand):
			return stand
	return Vector3.INF


## Latched on, he can only walk as far as the line lets him.
func _hold_on_ground() -> void:
	_tight = false
	if harness == null:
		return
	var away := global_position - _nail_position(_nail)
	var flat := away * Vector3(1, 0, 1)
	if away.length() > tether + ground_slack and velocity.dot(flat) > 0.0 and flat.length() > 0.1:
		_tight = true
		velocity -= flat.normalized() * velocity.dot(flat.normalized())


## The harness lets him climb freely in a circle around the nail it is locked to.
func _hold_back(wanted: Vector3, delta: float) -> Vector3:
	var away := global_position - _nail_position(_nail)
	var direction := away.normalized()
	if (away + wanted * delta).length() > tether and wanted.dot(away) > 0.0:
		wanted -= direction * wanted.dot(direction)
	# Bulges in the rock push him out a little. The line pulls him back.
	return wanted - direction * maxf(away.length() - tether, 0.0) * 10.0


func _caught_by_rope() -> void:
	caught.emit()
	Effects.play(get_parent(), global_position, Effects.twang())
	if harness.nails.is_empty():
		var stand := beside(harness.post_of(0))
		global_position = harness.global_position + harness.global_basis.z * wall_gap if stand == Vector3.INF else stand
		velocity = Vector3.ZERO
	else:
		_board(harness.nearest_offset(global_position))


# --- Zipline -------------------------------------------------------------------

func ride_zipline(line: Zipline) -> void:
	unhook()
	zipline = line
	state = State.ZIP
	velocity = Vector3.ZERO
	_zip_share = 0.0
	_zip_velocity = 2.0
	_zip_clack = 0.0
	Effects.play(get_parent(), global_position, Effects.clang(), 1.4)


func _zip(delta: float) -> void:
	if not is_instance_valid(zipline):
		_leave_zipline()
		_let_go()
		return
	if Input.is_action_just_pressed(&"let_go") or Input.is_action_just_pressed(&"jump"):
		var speed := zipline.slope_at(_zip_share).normalized() * _zip_velocity
		_leave_zipline()
		_let_go(speed)
		return
	var left := (1.0 - _zip_share) * zipline.length()
	# Pick up speed, then brake for the end post.
	_zip_velocity = minf(move_toward(_zip_velocity, zip_speed, zip_acceleration * delta), sqrt(6.0 + 30.0 * left))
	var slope := zipline.slope_at(_zip_share)
	_zip_share = minf(_zip_share + _zip_velocity * delta / slope.length(), 1.0)
	var hanging := zipline.rider_at(_zip_share)
	# Swing up onto the rope over the first moments instead of jumping there.
	global_position = global_position.move_toward(hanging, (_zip_velocity + 6.0) * delta)
	_face_walking(slope, delta)
	zipline.show_trolley(_zip_share, true)
	_zip_clack += _zip_velocity * delta
	if _zip_clack > 1.1:
		_zip_clack = 0.0
		Effects.play(get_parent(), global_position, Effects.click(), 0.6 + _zip_velocity / zip_speed * 0.6, -4.0)
	if _zip_share >= 1.0:
		var stand := zipline.landing + Vector3.UP * (HALF_HEIGHT + 0.08)
		_leave_zipline()
		_just_unhooked = true
		last_safe = Transform3D(Basis.IDENTITY, stand)
		_play([global_position, (global_position + stand) / 2.0 + Vector3.UP * 0.2, stand], 0.35, State.GROUND, Vector3.ZERO)


func _leave_zipline() -> void:
	if is_instance_valid(zipline):
		zipline.show_trolley(0.0, false)
	zipline = null


## Rock at arm's length. `offset` is in metres: right and up from his middle
## on the wall, from his chest on the ground.
func rock_in_reach(offset: Vector2) -> Dictionary:
	var chest := global_position + Vector3.UP * 0.3
	var hit := {}
	if state == State.CLIMB:
		var right := Vector3.UP.cross(wall_normal).normalized()
		var up := wall_normal.cross(right).normalized()
		var point := global_position + right * offset.x + up * offset.y
		hit = probe(point + wall_normal * 1.2, -wall_normal * 3.0)
		if not hit.is_empty():
			# A corner in between is closer to hand.
			var blocked := probe(chest, hit.position + hit.normal * 0.1 - chest)
			if not blocked.is_empty():
				hit = blocked
	elif state == State.GROUND:
		# On the ground: the wall in front, or else the ledge at his feet.
		var ahead := Vector3(-sin(camera_yaw), offset.y * 0.7, -cos(camera_yaw)) * ARM_REACH
		hit = probe(chest, ahead)
		if hit.is_empty():
			hit = probe(chest + ahead, Vector3.DOWN * 3.0)
	return hit if can_hold_nail(hit) else {}


func can_hold_nail(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.normal.y > OVERHANG_Y and _is_marked(hit) \
			and not LooseRock.fallen_at(hit.position)


## The middle of what his arms can reach: on the rock in front of him on a wall, his
## chest on the ground.
func reach_middle() -> Vector3:
	return global_position - wall_normal * wall_gap if state == State.CLIMB else global_position + Vector3.UP * 0.3


func can_climb(hit: Dictionary) -> bool:
	return _climbable(hit)


func turn_towards(point: Vector3) -> void:
	var to := point - global_position
	if state == State.GROUND and Vector2(to.x, to.z).length() > 0.2:
		visual.rotation.y = atan2(-to.x, -to.z)


# --- Short scripted moves (pulling up, turning corners) ------------------------

func _play(points: Array[Vector3], time: float, end: State, normal: Vector3) -> void:
	_script_points = points
	_script_length = time
	_script_time = 0.0
	_script_end = end
	_script_normal = normal
	_hauling = false
	_flow_at = []
	state = State.SCRIPTED
	velocity = Vector3.ZERO


## Moves that must not feel like moves: through the places at these speeds, without stopping
## at any of them, and back on his feet at the last speed.
func _flow(places: Array[Vector3], speeds: Array[Vector3], when: Array[float]) -> void:
	_play(places, 1.0, State.GROUND, Vector3.ZERO)
	_flow_at = places
	_flow_speed = speeds
	_flow_when = when
	_flow_time = 0.0
	velocity = speeds[0]


func _flow_on(delta: float) -> void:
	_flow_time += delta
	var last := _flow_at.size() - 1
	if _hauling:
		face(-_flat(wall_normal), delta, 18.0)
	if _flow_time < _flow_when[last]:
		var i := 0
		while _flow_time >= _flow_when[i + 1]:
			i += 1
		var time := _flow_when[i + 1] - _flow_when[i]
		var third := time / 3.0
		var before := global_position
		global_position = _flow_at[i].bezier_interpolate(_flow_at[i] + _flow_speed[i] * third,
				_flow_at[i + 1] - _flow_speed[i + 1] * third, _flow_at[i + 1], (_flow_time - _flow_when[i]) / time)
		velocity = (global_position - before) / delta
		return
	global_position = _flow_at[last] + _flow_speed[last] * (_flow_time - _flow_when[last])
	velocity = _flow_speed[last] if steering() != Vector3.ZERO else _flow_speed[last] * 0.4
	_flow_at.clear()
	_hauling = false
	state = State.GROUND


## Whether his hands are on the edge of a ledge he pulls himself up on. Not any more when he
## is nearly over it: then he is already walking.
func is_hauling() -> bool:
	return state == State.SCRIPTED and _hauling and global_position.y - HALF_HEIGHT < haul_grip.y - 0.25


func _scripted(delta: float) -> void:
	if not _flow_at.is_empty():
		_flow_on(delta)
		return
	_script_time = minf(_script_time + delta / _script_length, 1.0)
	var t := smoothstep(0.0, 1.0, _script_time)
	var along := t * (_script_points.size() - 1)
	var i := mini(int(along), _script_points.size() - 2)
	global_position = _script_points[i].lerp(_script_points[i + 1], along - i)
	if _script_end == State.CLIMB:
		face(-_flat(_script_normal), delta)
	if _script_time >= 1.0:
		state = _script_end
		_hauling = false
		if state == State.CLIMB:
			wall_normal = _script_normal


# --- Helpers -----------------------------------------------------------------

func probe(from: Vector3, reach: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + reach, collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


## Only rock in the group "climbable", and not what stands on it, in "no_climb".
func _climbable(hit: Dictionary) -> bool:
	if hit.is_empty() or hit.normal.y >= WALKABLE_Y or hit.normal.y <= OVERHANG_Y or LooseRock.fallen_at(hit.position):
		return false
	return _is_marked(hit)


## The group can sit on the body itself or on the Ledge or Cliff that made it.
func _is_marked(hit: Dictionary) -> bool:
	var body := hit.collider as Node
	var parent := body.get_parent()
	return (body.is_in_group(&"climbable") or parent.is_in_group(&"climbable")) \
			and not body.is_in_group(&"no_climb") and not parent.is_in_group(&"no_climb")


func _has_room(at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = HALF_HEIGHT * 2.0 - 0.1
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z).normalized()
