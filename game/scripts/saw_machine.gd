@tool
class_name SawMachine
extends Node3D
## The great saw machine, from the stream to a finished cog, as one part that any map can add:
## scenes/saw_machine.tscn. The dwarf picks a log out of the stream with the crane and lays it
## on the table. The saw cuts it into stumps, and one of them goes on to the lathe. There it is
## shaved round, and an iron die punches it into the thing they wanted. Gnorp runs it all from
## his booth on the ledge, and shows by how he works his sticks how the machine is feeling.
##
## The map gives it flat ground at Y = 0, a ledge LEDGE high along Z = WALL, and a stream that
## runs towards +Z between X = -14 and -8.6 (see scenes/saw_yard.tscn), and calls setup(). The
## way through it all is _run(), further down, step by step.

signal started
signal finished(goods: SawGoods)

## Without water nothing turns.
@export var water := true:
	set(value):
		water = value
		for one in _wet:
			one.visible = value
@export_group("The player's hand")
## Metres for each pixel the mouse moves, at normal mouse speed.
@export var crane_speed := 0.011
@export var saw_speed := 0.0045
@export var lathe_speed := 0.0024
## The same for a stick on a pad, in metres a second at full tilt.
@export var stick_crane := 6.0
@export var stick_saw := 1.1
@export var stick_lathe := 0.9
@export_group("Sawing")
## How fast the blade can go down at the very most, in metres a second.
@export var cutting := 1.15
## So far ahead of the blade the hand has to be for a pressure of 1.
@export var saw_lead := 0.28

const S := preload("res://scripts/saw_shapes.gd")

# --- Where things are -----------------------------------------------------------------

const WATER := -0.3
const LEDGE := 4.0
const WALL := -4.4
## The table and the lathe stand in one line along X, at Z = 0.
const TABLE := 0.9
const BLADE := 0.0
const BLADE_RADIUS := 1.95
const BLADE_UP := TABLE + 1.68 + 0.15 + BLADE_RADIUS
const BLADE_DOWN := TABLE - 0.04 + BLADE_RADIUS
## Where stumps roll off the table, and the rack they roll to.
const ROLL_OFF := 1.5
const RACK_END := 6.4
const RACK_ROOM := 3
## The middle of the wood on the lathe.
const LATHE := Vector3(4.4, 1.9, 0)
## The die waits up here, comes down beside the wood, and punches.
const DIE_UP := Vector3(2.85, 3.35, 0)
const DIE_BESIDE := Vector3(3.3, 1.9, 0)
## The long shaft that carries the power.
const SHAFT := Vector3(0, 4.0, -2.3)
const BOOTH := Vector3(3.0, LEDGE + 0.1, -3.35)

const CRANE := Vector3(-6.4, 0, 3.4)
const BOOM := 4.75
const HOOK_UP := 3.5
## Where each kind of log waits in the stream, and where new ones come from.
const POOL: Array[Vector3] = [Vector3(-9.6, 0, 1.3), Vector3(-11.2, 0, 1.7), Vector3(-12.95, 0, 1.2)]
const UPSTREAM := -2.6

## Where he stands all the time, with his feet.
const AT_CRANE := Vector3(-5.55, 0, 4.75)

## How wide the camera sees, in degrees.
const FIELD := 50.0

var player: Player
var rig: CameraRig
var hud: Hud
## Watches the saw and the lathe. For anybody who wants to know how it goes.
var strain := SawStrain.new()

var _busy := false
## Gnorp does it by himself, and the player goes where he likes.
var _alone := false
var _made := {}
## What the mouse has done since the last frame.
var _moved := Vector2.ZERO
var _clicked := false
var _listening := false

# The drive.
var _power := 0.0
var _wanted_power := 0.5
enum Part { DRIVE, SAW, LATHE }
## What turns about its own Y, how fast at power 1, and which part it belongs to.
var _turning: Array[Array] = []
var _belts: Array[Array] = []
var _wet: Array[Node3D] = []
var _cutting := Part.DRIVE
var _roar: AudioStreamPlayer3D
var _clock := 0.0

# Stream and crane.
var _pool: Array[Node3D] = []
var _boom := Node3D.new()
var _trolley: Node3D
var _hook := Node3D.new()
var _cable: MeshInstance3D
var _hook_at := Vector3(-9.6, HOOK_UP, 0.5)
var _mark: MeshInstance3D

# Saw.
var _pusher := Node3D.new()
var _head := Node3D.new()
var _blade: Node3D
## The first one lies farthest down, at the stop.
var _spares: Array[Node3D] = []
var _rolling := 0

# Lathe.
var _wood := SawLathe.new()
var _on_lathe: Node3D
var _arms := Node3D.new()
var _die := Node3D.new()
var _die_rod: MeshInstance3D
var _spike := Node3D.new()
var _tool := Node3D.new()
var _spindle: Node3D
var _booth := SawBooth.new()

# Camera and words.
var _eye := Camera3D.new()
var _eye_at := Vector3.ZERO
var _look_at := Vector3.ZERO
var _eye_goal := Vector3.ZERO
var _look_goal := Vector3.ZERO
var _glide := 3.0
var _layer := CanvasLayer.new()
var _tag: Control


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_water()
	_build_drive()
	_build_crane()
	_build_saw()
	_build_rack()
	_build_lathe()
	# It hangs out over the edge on two beams.
	for side: float in [-0.45, 0.45]:
		S.box(self, BOOTH + Vector3(side, -0.15, -0.6), Vector3(0.2, 0.3, 2.3), S.TIMBER)
		S.rod(self, BOOTH + Vector3(side, -0.25, 0.4), Vector3(BOOTH.x + side, LEDGE - 1.2, WALL), 0.09, S.TIMBER)
	_booth.position = BOOTH
	_booth.rotation.y = PI
	add_child(_booth)
	for i in S.LOGS.size():
		_pool.append(_new_log(S.LOGS[i]))
		_pool[i].position = _afloat(i)
	_set_hook(_hook_at)
	water = water
	if Engine.is_editor_hint():
		set_process(false)
		return
	_build_solids()
	_eye.fov = FIELD
	_eye.far = 2000.0
	add_child(_eye)
	_layer.layer = 2
	add_child(_layer)
	strain.stalled.connect(_stall)
	Handle.make(self, BOOTH + Vector3(0, 0.8, -1.0), _offer_booth, _use_booth)
	Handle.make(self, CRANE + Vector3(0.35, 0.8, 0.75), _offer_crane, _use_crane)
	BasinSounds.hum(self, Vector3(-5.6, 1.9, -3.7), "wheel", -9.0, 6.0, 50.0)
	BasinSounds.hum(self, Vector3(-11, 1, -4), "stream", -7.0, 8.0, 60.0)
	_roar = BasinSounds.hum(self, Vector3(2, 2, 0), "saw", -60.0, 12.0, 80.0)


func setup(for_player: Player, with_rig: CameraRig, with_hud: Hud) -> void:
	player = for_player
	rig = with_rig
	hud = with_hud


func is_busy() -> bool:
	return _busy


func spares() -> int:
	return _spares.size()


## The mouse belongs to the machine while the player works it.
func _input(event: InputEvent) -> void:
	if not _listening:
		return
	if event is InputEventMouseMotion:
		_moved += (event as InputEventMouseMotion).screen_relative * rig.mouse_sensitivity / 0.0025
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"fire") or event.is_action_pressed(&"grab") or event.is_action_pressed(&"jump"):
		_clicked = true
		get_viewport().set_input_as_handled()


## How far his hand has moved since last time, in metres: x to the right, y towards the player.
func _hand(mouse: float, stick: float) -> Vector2:
	var moved := _moved * mouse
	_moved = Vector2.ZERO
	var tilt := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	return moved + tilt * stick * get_process_delta_time()


# --- The booth and the crane ------------------------------------------------------------

func _is_seated() -> bool:
	return _booth.boy() != null


func _offer_booth(_hands: Hands) -> String:
	if _busy or player == null:
		return ""
	if _is_seated():
		return "" if player.back_load else "E: take Gnorp along"
	if player.son.state == Son.State.CARRIED:
		return "E: put Gnorp in the booth"
	return "Just his size"


func _use_booth(_hands: Hands) -> void:
	if _busy:
		return
	if _is_seated():
		if player.back_load == null:
			player.son.leave_perch()
	elif player.son.state == Son.State.CARRIED:
		player.son.perch(_booth.seat)


func _offer_crane(_hands: Hands) -> String:
	if _busy or player == null:
		return ""
	if not water:
		return "The wheel stands still. No water comes down"
	return "E: start the machine" if _is_seated() else "Gnorp has to sit in the booth on the ledge"


func _use_crane(_hands: Hands) -> void:
	if _busy or not water or not _is_seated():
		return
	var panel := SawPanel.new(_spares.size(), _made.keys())
	panel.chosen.connect(make)
	add_child(panel)


## Starts the machine, as if chosen on the panel.
func make(goods: Dictionary, from := SawPanel.From.NEW_LOG) -> void:
	if _busy or not water or not _is_seated() or (from != SawPanel.From.NEW_LOG and _spares.is_empty()):
		return
	_run(goods, from)


# --- From the stream to the finished thing ----------------------------------------------

func _run(goods: Dictionary, from: SawPanel.From) -> void:
	_busy = true
	_alone = from == SawPanel.From.ALONE
	_booth.working = true
	_wanted_power = 1.5
	started.emit()
	if not _alone:
		_take_over()

	if from == SawPanel.From.NEW_LOG:
		var which := await _choose_log()
		await _saw_log(await _lift_log(which))
	else:
		_shot(Vector3(6.8, 5.2, 10.5), Vector3(2.2, 2.0, 0.5), 0.0)
		await _raise_spare()
	await _put_on_lathe(goods)
	await _work_lathe()
	var thing := await _punch(goods)
	await _roll_out(thing)
	while _rolling > 0:
		await get_tree().process_frame

	_wanted_power = 0.5
	_made[goods.title] = true
	_booth.working = false
	if not _alone:
		await _give_back()
	_busy = false
	var count := _spares.size()
	var left := "No spare stumps" if count == 0 else "%d spare stump%s in the rack" % [count, "" if count == 1 else "s"]
	hud.say("%s\n%s" % ["Gnorp has made a %s" % goods.title if _alone else "One %s" % goods.title, left], 4.0)
	finished.emit(thing)


func _take_over() -> void:
	player.busy = true
	player.velocity = Vector3.ZERO
	player.show_tool(false)
	player.global_position = to_global(AT_CRANE + Vector3.UP * (Player.HALF_HEIGHT + 0.02))
	var out := global_basis * Vector3(-0.8, 0, -1)
	player.visual.rotation.y = atan2(-out.x, -out.z)
	player.reset_physics_interpolation()
	hud.hide()
	_eye.fov = FIELD
	_eye.make_current()


func _give_back() -> void:
	player.last_safe = player.global_transform
	# Towards what they have made.
	rig.yaw = global_rotation.y - 1.6
	rig.pitch = -0.25
	_glide = -1.0
	var from := _eye.global_transform
	await _to(func(s: float) -> void:
		_eye.global_transform = from.interpolate_with(rig.camera.global_transform, s)
		_eye.fov = lerpf(FIELD, rig.camera.fov, s), 0.0, 1.0, 0.9)
	rig.camera.make_current()
	player.busy = false
	player.show_tool(true)
	hud.show()


## The mouse moves the hook over the water. The nearest log is the one he gets.
func _choose_log() -> int:
	_shot(Vector3(-4.6, 7.0, 9.6), Vector3(-9.8, 0.4, 0.4), 0.0)
	_listen(true)
	var which := -1
	_mark.show()
	_clicked = false
	while true:
		var hand := _hand(crane_speed, stick_crane)
		_hook_at.x = clampf(_hook_at.x + hand.x, -13.6, -9.0)
		_hook_at.z = clampf(_hook_at.z + hand.y, -0.8, 3.6)
		_set_hook(_hook_at)
		var near := 0
		for i in _pool.size():
			if _flat(_pool[i].position, _hook_at) < _flat(_pool[near].position, _hook_at):
				near = i
		if near != which:
			which = near
			var kind := S.LOGS[which]
			_prompt("Mouse: move the hook  Click: take the %s. %s" % [kind.title.to_lower(), kind.about])
		_mark.position = _pool[which].position + Vector3.UP * (S.LOGS[which].radius + 0.5 + 0.08 * sin(_clock * 5.0))
		_booth.watched = to_global(_hook_at)
		if _clicked:
			break
		await get_tree().process_frame
	_mark.hide()
	_listen(false)
	_prompt("")
	return which


## Down, up, round, and onto the table. Returns the log.
func _lift_log(which: int) -> Node3D:
	var kind := S.LOGS[which]
	var trunk := _pool[which]
	_pool[which] = _new_log(kind)
	_pool[which].position = Vector3(POOL[which].x, WATER, UPSTREAM)
	var high: float = kind.radius + 0.12
	var from := _hook_at
	var above := trunk.position + Vector3.UP * high
	await _to(func(s: float) -> void: _set_hook(from.lerp(above, s)), 0.0, 1.0, 0.7)
	Effects.play(get_parent(), trunk.global_position, Effects.clang(), 0.7, -4.0)
	_splash(trunk.global_position)
	var up := Vector3(above.x, HOOK_UP, above.z)
	await _to(func(s: float) -> void:
		_set_hook(above.lerp(up, s))
		trunk.position = _hook_at - Vector3.UP * high, 0.0, 1.0, 0.8)
	_splash(to_global(Vector3(above.x, WATER, above.z)))
	_shot(Vector3(5.6, 5.4, 10.4), Vector3(-0.9, 2.2, -0.6), 1.7)
	# Round the post, a little closer to it on the way so that it clears the wheel.
	var long: float = kind.stumps * S.STUMP
	var goal := Vector3(BLADE - 0.4 - long / 2.0, HOOK_UP, 0)
	var start := up - CRANE
	var end := goal - CRANE
	var angle := atan2(start.z, start.x)
	var turn := wrapf(atan2(end.z, end.x) - angle, -PI, PI)
	var reach := Vector2(start.x, start.z).length()
	var reach_end := Vector2(end.x, end.z).length()
	var yaw := trunk.rotation.y
	await _to(func(s: float) -> void:
		var out := lerpf(reach, reach_end, s) - 2.0 * sin(PI * s)
		var now := angle + turn * s
		_set_hook(CRANE + Vector3(cos(now) * out, HOOK_UP, sin(now) * out))
		trunk.position = _hook_at - Vector3.UP * high
		trunk.rotation.y = lerpf(yaw, 0.0, smoothstep(0.1, 0.9, s)), 0.0, 1.0, 1.9)
	var lying := TABLE + float(kind.radius) + high
	await _to(func(y: float) -> void:
		_set_hook(Vector3(goal.x, y, 0))
		trunk.position = _hook_at - Vector3.UP * high, HOOK_UP, lying, 0.6, Tween.TRANS_QUAD, Tween.EASE_IN)
	Effects.play(get_parent(), trunk.global_position, Effects.bonk(), 0.45, 3.0)
	Effects.dust(get_parent(), to_global(Vector3(goal.x, TABLE, 0.8)), Vector3.UP, 1.4, S.PLANK)
	_hook_home(goal, lying)
	return trunk


## Not waited for: the crane goes back while the saw begins.
func _hook_home(over: Vector3, low: float) -> void:
	await _to(func(y: float) -> void: _set_hook(Vector3(over.x, y, 0)), low, HOOK_UP, 0.6)
	var from := over - CRANE
	var to := Vector3(-3.2, 0, -2.9)
	var angle := atan2(from.z, from.x)
	var turn := wrapf(atan2(to.z, to.x) - angle, -PI, PI)
	await _to(func(s: float) -> void:
		var out := lerpf(Vector2(from.x, from.z).length(), Vector2(to.x, to.z).length(), s)
		_set_hook(CRANE + Vector3(cos(angle + turn * s) * out, HOOK_UP, sin(angle + turn * s) * out)), 0.0, 1.0, 1.6)


## Cut by cut. The first stump goes on to the lathe, the others down to the rack.
func _saw_log(trunk: Node3D) -> void:
	var parts := trunk.get_children()
	var radius: float = parts[0].get_meta(&"radius")
	var long := parts.size() * S.STUMP
	_wanted_power = 3.0
	_shot(Vector3(4.7, 4.7, 6.6), Vector3(1.0, 3.0, -1.0), 2.0)
	_pusher.position.x = -7.0
	await _to(func(x: float) -> void: _pusher.position.x = x, -7.0, trunk.position.x - long / 2.0, 0.4)
	for cut in parts.size() - 1:
		await _feed(trunk, long, BLADE + S.STUMP * (cut + 1))
		await _lower_saw(radius)
		var stump: Node3D = parts[parts.size() - 1 - cut]
		stump.reparent(self)
		if cut == 0:
			_to_lathe(stump)
		else:
			_to_rack(stump)
	# What is left on the pusher.
	var last: Node3D = parts[0]
	last.reparent(self)
	trunk.queue_free()
	_to_rack(last)
	_to(func(x: float) -> void: _pusher.position.x = x, _pusher.position.x, -5.6, 1.4)


## Pushes the log along until its front end is at `x`.
func _feed(trunk: Node3D, long: float, x: float) -> void:
	await _to(func(now: float) -> void:
		trunk.position.x = now
		_pusher.position.x = now - long / 2.0, trunk.position.x, x - long / 2.0, 0.55)


## The player pulls the saw down through the log with the mouse.
func _lower_saw(radius: float) -> void:
	var hand := BLADE_UP
	var top := TABLE + radius * 2.0
	strain.reset()
	_cutting = Part.SAW
	_listen(true)
	_prompt("Mouse: pull towards you to lower the saw, slowly through the wood")
	var chips := 0.0
	while _head.position.y > BLADE_DOWN + 0.005:
		var delta := get_process_delta_time()
		hand -= _hand(saw_speed, stick_saw).y
		if strain.is_stuck():
			hand = maxf(hand, _head.position.y + 0.05)
		hand = clampf(hand, maxf(BLADE_DOWN - 0.1, _head.position.y - 0.5), BLADE_UP)
		var tip := _head.position.y - BLADE_RADIUS
		if hand >= _head.position.y or tip > top:
			# Through the air it just follows, but never crashes into the wood.
			strain.step(0.0, delta)
			var free := move_toward(_head.position.y, hand, 5.0 * delta)
			_head.position.y = maxf(free, minf(top + BLADE_RADIUS - 0.004, _head.position.y))
		else:
			# The middle of the log is the widest, and the heaviest.
			var away := tip - TABLE - radius
			var wide := sqrt(maxf(radius * radius - away * away, 0.0)) / 0.72
			var pressure := (_head.position.y - hand) / saw_lead
			strain.step(pressure * sqrt(clampf(wide, 0.35, 1.3)), delta)
			var step := cutting * strain.bite(pressure) * delta / clampf(wide, 0.55, 1.3)
			_head.position.y = maxf(_head.position.y - minf(step, _head.position.y - hand), BLADE_DOWN)
			chips += step
			if chips > 0.03:
				chips = 0.0
				_shave(Vector3(BLADE, maxf(tip, TABLE) + 0.35, radius * 0.8), Vector3(randf_range(-0.2, 0.5), 0.8, 1.0), strain.worry(), S.PALE)
		_booth.watched = to_global(Vector3(BLADE, tip, 0))
		await get_tree().process_frame
	_listen(false)
	_prompt("")
	Effects.play(get_parent(), to_global(Vector3(BLADE, 1, 0)), Effects.bonk(), 0.75)
	strain.reset()
	_cutting = Part.DRIVE
	await _to(func(y: float) -> void: _head.position.y = y, _head.position.y, BLADE_UP, 0.35)


## A spare one instead, up the rails from the rack.
func _raise_spare() -> void:
	var stump: Node3D = _spares.pop_back()
	var radius: float = stump.get_meta(&"radius")
	_booth.watched = stump.global_position
	await _wait(0.5)
	await _roll(stump, [stump.position, Vector3(ROLL_OFF, 0.12 + radius, 1.9), Vector3(ROLL_OFF, TABLE + radius, 0.7), Vector3(ROLL_OFF, TABLE + radius, 0)], 1.6)
	Effects.play(get_parent(), stump.global_position, Effects.bonk(), 0.6)
	await _to_lathe(stump)


## Along the table, and lifted by two arms until its middle is where the lathe wants it.
func _to_lathe(stump: Node3D) -> void:
	_rolling += 1
	var radius: float = stump.get_meta(&"radius")
	var from := stump.position
	await _to(func(x: float) -> void: stump.position.x = x, from.x, LATHE.x, 1.1)
	Effects.play(get_parent(), stump.global_position, Effects.clack(), 0.7)
	await _to(func(y: float) -> void:
		stump.position.y = y
		_arms.position.y = y - radius, stump.position.y, LATHE.y, 0.4)
	_on_lathe = stump
	_rolling -= 1


## What is left over rolls down into the rack, for another time.
func _to_rack(stump: Node3D) -> void:
	_rolling += 1
	var radius: float = stump.get_meta(&"radius")
	await _to(func(x: float) -> void: stump.position.x = x, stump.position.x, ROLL_OFF, 0.45)
	var points := [stump.position, Vector3(ROLL_OFF, TABLE + radius, 0.7), Vector3(ROLL_OFF, 0.12 + radius, 1.9)]
	if _spares.size() < RACK_ROOM:
		var place := RACK_END - radius
		for one in _spares:
			place -= 2.0 * float(one.get_meta(&"radius"))
		_spares.append(stump)
		points.append(Vector3(ROLL_OFF, 0.12 + radius, place))
		await _roll(stump, points, 1.2)
		Effects.play(get_parent(), stump.global_position, Effects.bonk(), 0.7, -4.0)
	else:
		# No room. It bursts against the others.
		await _roll(stump, points, 0.7)
		Effects.play(get_parent(), stump.global_position, Effects.crack(), 0.9, 2.0)
		Effects.burst(get_parent(), stump.global_position, Vector3.UP, 26, 4.0, 0.14, S.HEART, 1.0)
		stump.queue_free()
	_rolling -= 1


## The die comes down beside the stump, and its spike holds it against the other end.
func _put_on_lathe(goods: Dictionary) -> void:
	_shot(Vector3(4.35, 4.7, 5.0), Vector3(4.05, 3.38, 0.0), 2.0)
	while _on_lathe == null:
		await get_tree().process_frame
	_booth.watched = to_global(LATHE)
	await _to(func(s: float) -> void: _set_die(DIE_UP.lerp(DIE_BESIDE, s)), 0.0, 1.0, 0.6)
	await _to(func(x: float) -> void: _spike.position.x = x, 0.0, LATHE.x - S.STUMP / 2.0 - DIE_BESIDE.x + 0.05, 0.2, Tween.TRANS_QUAD, Tween.EASE_IN)
	Effects.play(get_parent(), _on_lathe.global_position, Effects.clang(), 1.1, -5.0)
	_wood.load_wood(_on_lathe.get_meta(&"radius"), goods)
	_on_lathe.queue_free()
	_on_lathe = null
	_to(func(y: float) -> void: _arms.position.y = y, _arms.position.y, 0.35, 0.5)


## The player steers the tool with the mouse: up is into the wood, sideways is along it.
func _work_lathe() -> void:
	_wanted_power = 3.0
	strain.reset()
	_cutting = Part.LATHE
	if not _alone:
		_listen(true)
		_prompt("Mouse: up shaves into the wood, sideways goes along it. Until all of it is pale")
	var chips := 0.0
	while not _wood.is_done():
		var delta := get_process_delta_time()
		if _alone:
			_steer_alone()
		else:
			_wood.hand += _hand(lathe_speed, stick_lathe)
		if strain.is_stuck():
			# It throws the tool back a little, and there it stays until it runs again.
			_wood.hand = _wood.tip + Vector2(0, 0.06)
		chips += _wood.work(strain, delta)
		_set_tool()
		var at := LATHE + Vector3(_wood.tip.x, 0.03, _wood.tip.y)
		if chips > 0.0035:
			chips = 0.0
			_shave_off(at)
		_booth.watched = to_global(at)
		await get_tree().process_frame
	_listen(false)
	_prompt("")
	_wood.smooth()
	Effects.burst(get_parent(), _wood.global_position, global_basis * Vector3(0, 0.5, 1), 24, 3.0, 0.05, S.PALE, 0.9)
	Effects.play(get_parent(), _wood.global_position, Effects.clang(), 1.5, -8.0)
	strain.reset()
	_cutting = Part.DRIVE
	var tip := _wood.tip
	_to(func(s: float) -> void:
		_wood.tip = tip.lerp(Vector2(0.75, 1.15), s)
		_set_tool(), 0.0, 1.0, 0.5)


## Gnorp by himself: calm and steady, where most of the wood is left.
func _steer_alone() -> void:
	var place := _wood.thickest()
	var tip := _wood.tip
	if absf(place - tip.x) > SawLathe.NOSE * 1.5:
		# Out, across, and only then in again.
		var clear := _wood.clear()
		_wood.hand = Vector2(place if tip.y > clear - 0.02 else tip.x, clear)
	else:
		_wood.hand = Vector2(place, tip.y - SawLathe.LEAD * 0.72)


## The die runs over the round wood, and what comes out is the finished thing.
func _punch(goods: Dictionary) -> SawGoods:
	await _wait(0.35)
	_wanted_power = 1.5
	await _to(func(x: float) -> void:
		_set_die(Vector3(x, LATHE.y, 0))
		_spike.position.x = LATHE.x - S.STUMP / 2.0 - x + 0.05, DIE_BESIDE.x, LATHE.x, 0.16, Tween.TRANS_QUAD, Tween.EASE_IN)
	Effects.play(get_parent(), _wood.global_position, Effects.boom(), 0.8, -4.0)
	Effects.play(get_parent(), _wood.global_position, Effects.clang(), 0.5)
	Effects.dust(get_parent(), _wood.global_position, Vector3.UP, 2.0, S.PALE)
	Effects.burst(get_parent(), _wood.global_position, Vector3.UP, 30, 4.0, 0.08, S.PALE, 1.0)
	_wood.hide()
	var thing := SawGoods.create(goods, player)
	get_parent().add_child(thing)
	thing.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	thing.wait_for_ground()
	thing.global_transform = Transform3D(global_basis * S.ALONG_X, to_global(LATHE))
	await _wait(0.3)
	var spike := _spike.position.x
	await _to(func(s: float) -> void:
		_set_die(Vector3(lerpf(LATHE.x, DIE_BESIDE.x, s), LATHE.y, 0))
		_spike.position.x = lerpf(spike, 0.0, s), 0.0, 1.0, 0.5)
	_to(func(s: float) -> void: _set_die(DIE_BESIDE.lerp(DIE_UP, s)), 0.0, 1.0, 0.7)
	await _wait(0.45)
	return thing


## Off the lathe, down the chute on its edge, and over on its side.
func _roll_out(thing: SawGoods) -> void:
	_shot(Vector3(8.0, 4.8, 12.6), Vector3(3.2, 1.2, 2.6), 2.4)
	var place := _free_place()
	var out: float = thing.goods.tip
	var points := [LATHE, Vector3(LATHE.x, 1.02 + out, 0.45), Vector3(LATHE.x, 0.12 + out, 2.7), Vector3(LATHE.x, 0.02 + out, place - 0.5)]
	thing.wait_for_ground()
	await _to(func(s: float) -> void:
		var at := _along(points, s)
		thing.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, at.z / out) * S.ALONG_X, at), 0.0, 1.0, 1.3, Tween.TRANS_QUAD, Tween.EASE_IN)
	var up := Quaternion(Basis(Vector3.RIGHT, (place - 0.5) / out) * S.ALONG_X)
	var flat := Quaternion(Vector3.BACK, PI / 2.0) * up
	await _to(func(s: float) -> void:
		var at := Vector3(LATHE.x - 0.5 * s, lerpf(0.02 + out, Cog.LYING, s), place - 0.5 * (1.0 - s))
		thing.global_transform = global_transform * Transform3D(Basis(up.slerp(flat, s)), at), 0.0, 1.0, 0.45, Tween.TRANS_BOUNCE, Tween.EASE_OUT)
	thing.wait_for_ground()
	Effects.play(get_parent(), thing.global_position, Effects.bonk(), 0.8)
	await _wait(0.5)


## Beyond the foot of the chute, where nothing lies yet.
func _free_place() -> float:
	for z: float in [6.6, 5.1, 3.6]:
		var spot := to_global(Vector3(LATHE.x - 0.5, Cog.LYING, z))
		if not get_tree().get_nodes_in_group(&"usable").any(func(one: Node) -> bool:
				return one is Cog and one.is_lying() and one.global_position.distance_to(spot) < 1.4):
			return z
	return 3.6


func _stall() -> void:
	var at := Vector3(BLADE, 2, 0) if _cutting == Part.SAW else LATHE
	Effects.play(get_parent(), to_global(at), Effects.clang(), 0.45)
	Effects.play(get_parent(), to_global(at), Effects.crack(), 0.6, -4.0)
	Effects.burst(get_parent(), to_global(at + Vector3(0, 0.3, 0.8)), Vector3.UP, 12, 3.0, 0.05, Ui.GLOW, 0.4)
	if not _alone:
		_say("Too hard. It is stuck")


# --- Small steps ------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	var pause := create_tween()
	pause.tween_interval(seconds)
	await pause.finished


## Runs `action` with a number that goes from one value to another.
func _to(action: Callable, from: float, to: float, seconds: float, how := Tween.TRANS_SINE, ends := Tween.EASE_IN_OUT) -> void:
	var move := create_tween()
	move.tween_method(action, from, to, seconds).set_trans(how).set_ease(ends)
	await move.finished


func _along(points: Array, share: float) -> Vector3:
	var whole := 0.0
	for i in points.size() - 1:
		whole += points[i].distance_to(points[i + 1])
	var left := share * whole
	for i in points.size() - 1:
		var part: float = points[i].distance_to(points[i + 1])
		if left <= part and part > 0.0:
			return points[i].lerp(points[i + 1], left / part)
		left -= part
	return points[-1]


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _listen(on: bool) -> void:
	_listening = on
	_moved = Vector2.ZERO
	_clicked = false


## What the mouse does right now, in the corner of the screen.
func _prompt(words: String) -> void:
	if _tag:
		_tag.queue_free()
		_tag = null
	if words.is_empty():
		return
	_tag = PanelContainer.new()
	var back := Ui.frame("tag", 4.0).duplicate() as StyleBoxTexture
	back.content_margin_left = 16.0
	back.content_margin_right = 18.0
	back.content_margin_top = 8.0
	back.content_margin_bottom = 10.0
	_tag.add_theme_stylebox_override(&"panel", back)
	_tag.add_child(KeyCap.sentence(words))
	_layer.add_child(_tag)
	_tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 28)


func _say(text: String) -> void:
	var words := Ui.label(text, 30, Ui.BONE)
	words.add_theme_constant_override(&"outline_size", 10)
	words.add_theme_color_override(&"font_outline_color", Color(Ui.INK, 0.7))
	_layer.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 32)
	# Above what the mouse does.
	words.position.y -= 58.0
	var fade := words.create_tween()
	fade.tween_interval(1.2)
	fade.tween_property(words, "modulate:a", 0.0, 0.4)
	fade.tween_callback(words.queue_free)


## Thicker the harder it is pushed.
func _shave(at: Vector3, way: Vector3, worry: float, color: Color) -> void:
	Effects.burst(get_parent(), to_global(at), global_basis * way, 4 + roundi(4.0 * worry), 3.4, lerpf(0.035, 0.08, worry), color, 0.8)


func _shave_off(at: Vector3) -> void:
	_shave(at, Vector3(randf_range(-0.6, 0.6), 0.5, 1.2), strain.worry(), S.PALE if randf() < 0.6 else S.HEART)


func _splash(at: Vector3) -> void:
	Effects.burst(get_parent(), at, Vector3.UP, 16, 3.2, 0.06, Color(0.75, 0.86, 0.90), 0.6)


# --- Moving parts -------------------------------------------------------------------------

func _new_log(kind: Dictionary) -> Node3D:
	var trunk := Node3D.new()
	add_child(trunk)
	trunk.rotation.y = PI / 2.0
	for i: int in kind.stumps:
		var stump := S.stump(kind.radius)
		stump.transform = Transform3D(S.ALONG_X, Vector3(i - (kind.stumps - 1) / 2.0, 0, 0) * S.STUMP)
		trunk.add_child(stump)
	return trunk


## Where a log in the stream floats right now.
func _afloat(place: int) -> Vector3:
	return POOL[place] + Vector3.UP * (WATER - 0.1 + 0.05 * sin(_clock * 1.7 + place * 2.0))


## The boom turns to where the hook is, and the trolley runs out to it.
func _set_hook(at: Vector3) -> void:
	_hook_at = at
	var out := at - CRANE
	var angle := atan2(out.z, out.x)
	_boom.rotation.y = -angle
	var reach := Vector2(out.x, out.z).length()
	_trolley.position.x = reach
	_hook.position = at
	S.span(_cable, Vector3(at.x, BOOM - 0.2, at.z), at + Vector3.UP * 0.1)


func _set_die(at: Vector3) -> void:
	_die.position = at
	S.span(_die_rod, at, Vector3(at.x, 4.25, 0))


func _set_tool() -> void:
	_tool.position = LATHE + Vector3(_wood.tip.x, 0, _wood.tip.y)


## Rolls a lying stump along some places, as far round as it has moved.
func _roll(stump: Node3D, points: Array, seconds: float) -> void:
	var radius: float = stump.get_meta(&"radius")
	await _to(func(s: float) -> void:
		stump.position = _along(points, s)
		stump.basis = Basis(Vector3.RIGHT, (stump.position.z - points[0].z) / radius) * S.ALONG_X, 0.0, 1.0, seconds)


# --- Every frame ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	_power = lerpf(_power, _wanted_power if water else 0.0, 1.0 - exp(-1.8 * delta))
	var turn := strain.turn
	for one in _turning:
		var speed := _power
		# What cuts is slowed down the most. The wheel only feels some of it, for the belt slips.
		if one[2] == Part.DRIVE:
			speed *= lerpf(0.45, 1.0, turn)
		elif one[2] == _cutting:
			speed *= turn
		elif one[2] == Part.LATHE:
			speed *= 0.3
		(one[0] as Node3D).rotation.y = fposmod((one[0] as Node3D).rotation.y + one[1] * speed * delta, TAU)
	if _cutting == Part.LATHE:
		_wood.turn_by(9.0 * _power / 3.0 * turn * delta)
	var worry := strain.worry() if _cutting != Part.DRIVE else 0.0
	for belt in _belts:
		var slack := Vector3(0, randf_range(-1, 1), randf_range(-1, 1)) * 0.07 * worry if belt[3] == _cutting else Vector3.ZERO
		S.span(belt[0], belt[1].call() + slack, belt[2].call() - slack)
	for i in _pool.size():
		var one := _pool[i]
		var goal := _afloat(i)
		one.position = one.position.move_toward(goal, delta * clampf(one.position.distance_to(goal), 0.15, 1.6))
		one.rotation.y = PI / 2.0 + 0.05 * sin(_clock * 0.8 + i * 1.7)
	_booth.worry = worry
	_booth.stuck = strain.is_stuck()
	# The sound says it too: it drops when the saw slows down.
	var loud := 0.0
	if _cutting != Part.DRIVE:
		loud = 0.35 + 0.65 * clampf(worry * 1.5, 0.0, 1.0)
	_roar.volume_db = linear_to_db(lerpf(db_to_linear(_roar.volume_db), loud * 0.6 * minf(turn * 3.0, 1.0) + 0.001, 1.0 - exp(-10.0 * delta)))
	_roar.pitch_scale = maxf((1.0 if _cutting == Part.SAW else 1.35) * lerpf(0.35, 1.15, turn), 0.2)
	if _busy and not _alone and _glide >= 0.0:
		_move_eye(delta)


## Where the camera goes. A `glide` of 0 cuts there, higher ones get there faster.
func _shot(eye: Vector3, look: Vector3, glide: float) -> void:
	_eye_goal = eye
	_look_goal = look
	_glide = glide
	if glide == 0.0:
		_eye_at = eye
		_look_at = look


func _move_eye(delta: float) -> void:
	var share := 1.0 - exp(-_glide * delta)
	_eye_at = _eye_at.lerp(_eye_goal, share)
	_look_at = _look_at.lerp(_look_goal, share)
	_eye.transform = Transform3D(Basis.looking_at(_look_at - _eye_at), _eye_at)


# --- Building it ------------------------------------------------------------------------------------

## The waterwheel, and the three wheels from it to the long shaft. Radius and teeth.
const WHEEL := Vector3(-5.6, 1.95, -3.75)
const TRAIN := -3.02
const FIRST := 0.9
const SECOND := 1.0
const THIRD := 0.6
const THIRD_RATE := FIRST / THIRD
## The long shaft is turned by the face of the third wheel.
const SHAFT_RATE := THIRD_RATE * 0.5 / 0.55


## A wooden channel from the top of the waterfall to the wheel, and a ditch back.
func _build_water() -> void:
	var blue := Color(0.42, 0.62, 0.72)
	var bottom := 3.86
	var from := -10.4
	var to := WHEEL.x + 0.1
	var middle := (from + to) / 2.0
	var long := to - from
	S.box(self, Vector3(middle, bottom, WHEEL.z), Vector3(long, 0.1, 0.9), S.PLANK)
	for side: float in [-0.45, 0.45]:
		S.box(self, Vector3(middle, bottom + 0.18, WHEEL.z + side), Vector3(long, 0.42, 0.08), S.TIMBER)
	for x: float in [-8.0, -7.75]:
		S.box(self, Vector3(x, bottom / 2.0, WHEEL.z + 0.36), Vector3(0.2, bottom, 0.2), S.TIMBER)
	_wet.append(S.box(self, Vector3(middle, bottom + 0.16, WHEEL.z), Vector3(long, 0.2, 0.82), blue))
	_wet.append(S.box(self, Vector3(to + 0.08, bottom - 0.05, WHEEL.z), Vector3(0.16, 0.6, 0.78), blue))
	_wet.append(S.box(self, Vector3((WHEEL.x - 8.6) / 2.0, 0.02, WHEEL.z), Vector3(WHEEL.x + 9.3, 0.05, 0.9), blue))


func _build_drive() -> void:
	var wheel := _turner(WHEEL, S.ALONG_Z, 1.0)
	for side: float in [-0.45, 0.45]:
		S.part(wheel, S.ring(S.toothed(0, 1.7, 1.7), 1.42, 0.1), Vector3.UP * side, S.TIMBER)
		for i in 3:
			S.box(wheel, Vector3.UP * side, Vector3(3.0, 0.1, 0.16), S.TIMBER, Basis(Vector3.UP, PI * i / 3.0))
	for i in 12:
		var turn := Basis(Vector3.UP, TAU * i / 12.0)
		S.box(wheel, turn * Vector3(1.6, 0, 0), Vector3(0.5, 0.95, 0.06), S.PLANK, turn)
	S.round_bar(wheel, Vector3(0, 0.2, 0), 0.13, 1.7, S.IRON)
	var first := Vector3(WHEEL.x, WHEEL.y, TRAIN)
	var second := first + Vector3(1.25, 1.43, 0)
	var third := Vector3(second.x + sqrt(2.56 - pow(SHAFT.y - second.y, 2.0)), SHAFT.y, TRAIN)
	for one: Array in [[first, FIRST, 18, S.BRASS, 1.0], [second, SECOND, 20, S.IRON, -FIRST / SECOND], [third, THIRD, 12, S.BRASS, THIRD_RATE]]:
		_turning.append([S.gear(self, one[0], one[1], one[2], 0.18, one[3], S.ALONG_Z), one[4], Part.DRIVE])
		S.box(self, Vector3(one[0].x, one[0].y / 2.0, TRAIN - 0.2), Vector3(0.2, one[0].y + 0.3, 0.16), S.TIMBER)
	# The long shaft along the wall.
	var left := third.x + 0.2
	var right := 6.2
	_turning.append([S.gear(self, Vector3((left + right) / 2.0, SHAFT.y, SHAFT.z), 0.08, 0, right - left, S.STEEL, S.ALONG_X), SHAFT_RATE, Part.DRIVE])
	_turning.append([S.gear(self, Vector3(third.x + 0.5, SHAFT.y, SHAFT.z), 0.55, 11, 0.16, S.IRON, S.ALONG_X), SHAFT_RATE, Part.DRIVE])
	for x: float in [-1.6, 1.4, 6.1]:
		S.box(self, Vector3(x, SHAFT.y / 2.0, SHAFT.z), Vector3(0.2, SHAFT.y + 0.3, 0.2), S.TIMBER)


## Something that turns about an axle. Returns the part to build on.
func _turner(at: Vector3, axle: Basis, rate: float, part := Part.DRIVE, on: Node3D = null) -> Node3D:
	var stand := Node3D.new()
	stand.transform = Transform3D(axle, at)
	(on if on else self).add_child(stand)
	var turning := Node3D.new()
	stand.add_child(turning)
	_turning.append([turning, rate, part])
	return turning


## Two pulleys and the two sides of the belt between them. The lower one can move with `on`.
func _add_belt(x: float, above: float, below: Callable, radius: float, part: Part, on: Node3D = null) -> void:
	var high := Vector3(x, SHAFT.y, SHAFT.z)
	_turning.append([S.gear(self, high, above, 0, 0.2, S.TIMBER, S.ALONG_X), SHAFT_RATE, Part.DRIVE])
	var at: Vector3 = below.call()
	_turning.append([S.gear(on if on else self, at - (on.position if on else Vector3.ZERO), radius, 0, 0.2, S.TIMBER, S.ALONG_X), SHAFT_RATE * above / radius, part])
	for side: float in [-1.0, 1.0]:
		var strap := S.rod(self, Vector3.ZERO, Vector3.UP, 0.04, S.LEATHER)
		# Across the line between them, so that it lies on both rims.
		var across := func(r: float) -> Vector3: return ((below.call() - high) as Vector3).normalized().cross(Vector3.RIGHT) * side * r
		_belts.append([strap, func() -> Vector3: return high + across.call(above), func() -> Vector3: return below.call() + across.call(radius), part])


func _build_crane() -> void:
	S.box(self, CRANE + Vector3(0, 0.1, 0), Vector3(1.5, 0.2, 1.5), S.TIMBER.darkened(0.15))
	S.box(self, CRANE + Vector3(0, BOOM / 2.0, 0), Vector3(0.34, BOOM, 0.34), S.TIMBER)
	for way: Vector3 in [Vector3(0.65, 0, 0), Vector3(-0.65, 0, 0), Vector3(0, 0, 0.65), Vector3(0, 0, -0.65)]:
		S.rod(self, CRANE + way + Vector3.UP * 0.15, CRANE + Vector3.UP * 1.5, 0.07, S.TIMBER)
	# The winch that he stands at.
	S.box(self, CRANE + Vector3(0.35, 0.55, 0.62), Vector3(0.6, 0.7, 0.4), S.IRON)
	S.round_bar(self, CRANE + Vector3(0.35, 0.95, 0.62), 0.16, 0.8, S.PLANK, S.ALONG_X)
	add_child(_boom)
	_boom.position = CRANE + Vector3.UP * BOOM
	S.box(_boom, Vector3(2.9, 0, 0), Vector3(8.2, 0.22, 0.22), S.TIMBER)
	S.box(_boom, Vector3(-1.0, -0.2, 0), Vector3(0.6, 0.6, 0.6), S.IRON)
	S.box(_boom, Vector3(0, 0.45, 0), Vector3(0.2, 0.9, 0.2), S.TIMBER)
	S.rod(_boom, Vector3(0, 0.85, 0), Vector3(6.6, 0.1, 0), 0.03, S.STEEL)
	S.rod(_boom, Vector3(0, 0.85, 0), Vector3(-1.1, 0.1, 0), 0.03, S.STEEL)
	_trolley = S.box(_boom, Vector3(3, -0.16, 0), Vector3(0.4, 0.2, 0.34), S.IRON)
	_cable = S.rod(self, Vector3.ZERO, Vector3.UP, 0.035, S.STEEL)
	add_child(_hook)
	S.box(_hook, Vector3(0, 0.06, 0), Vector3(0.24, 0.24, 0.24), S.BRASS)
	for side: float in [-1.0, 1.0]:
		S.rod(_hook, Vector3.ZERO, Vector3(side * 0.42, -0.22, 0), 0.05, S.IRON)
		S.rod(_hook, Vector3(side * 0.42, -0.22, 0), Vector3(side * 0.46, -0.5, 0), 0.05, S.IRON)
	# An arrow over the log he would get.
	_mark = S.round_bar(self, Vector3.ZERO, 0.24, 0.4, Ui.GLOW, S.ALONG_Y, 4)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.26
	cone.bottom_radius = 0.0
	cone.height = 0.45
	cone.radial_segments = 4
	_mark.mesh = cone
	_mark.hide()
	# The beam that keeps the logs from going any further.
	S.rod(self, Vector3(-14.2, WATER + 0.05, 4.6), Vector3(-8.4, WATER + 0.05, 4.2), 0.2, S.TIMBER)
	for x: float in [-14.2, -8.4]:
		S.box(self, Vector3(x, 0.1, 4.4), Vector3(0.36, 1.2, 0.36), S.TIMBER)


func _build_saw() -> void:
	# The table: two long beams on legs, with a gap for the blade.
	for part: Vector2 in [Vector2(-5.2, BLADE - 0.1), Vector2(BLADE + 0.1, 3.2)]:
		var middle := (part.x + part.y) / 2.0
		for side: float in [-0.55, 0.55]:
			S.box(self, Vector3(middle, TABLE - 0.14, side), Vector3(part.y - part.x, 0.28, 0.26), S.TIMBER)
		for x: float in [part.x + 0.25, part.y - 0.25]:
			S.box(self, Vector3(x, (TABLE - 0.28) / 2.0, 0), Vector3(0.24, TABLE - 0.28, 1.36), S.TIMBER.darkened(0.12))
	for x: float in [-4.6, -3.6, -2.6, -1.6, -0.6, 0.6, 1.5, 2.4]:
		S.round_bar(self, Vector3(x, TABLE - 0.09, 0), 0.09, 0.86, S.IRON, S.ALONG_Z, 8)
	# What pushes the log along.
	add_child(_pusher)
	_pusher.position.x = -5.6
	S.box(_pusher, Vector3(-0.1, TABLE + 0.55, 0), Vector3(0.14, 0.9, 1.0), S.IRON)
	S.box(_pusher, Vector3(-0.5, TABLE + 0.05, 0), Vector3(0.9, 0.12, 0.7), S.IRON)
	# The frame stands on the side the log comes from, so that the blade is in full view.
	for z: float in [-1.5, 1.5]:
		S.box(self, Vector3(BLADE - 0.75, 2.85, z), Vector3(0.24, 5.7, 0.24), S.TIMBER)
	S.box(self, Vector3(BLADE - 0.75, 5.75, 0), Vector3(0.34, 0.34, 3.5), S.TIMBER)
	add_child(_head)
	_head.position = Vector3(BLADE, BLADE_UP, 0)
	S.box(_head, Vector3(-0.75, 0.02, 0), Vector3(0.3, 0.3, 3.3), S.IRON)
	S.round_bar(_head, Vector3(-0.6, 0, 0), 0.08, 1.3, S.STEEL, S.ALONG_X)
	_blade = _turner(Vector3.ZERO, S.ALONG_X, SHAFT_RATE * 0.5 / 0.27, Part.SAW, _head)
	S.part(_blade, S.ring(S.toothed(32, BLADE_RADIUS, BLADE_RADIUS - 0.13), 0.0, 0.05), Vector3.ZERO, S.STEEL)
	S.round_bar(_blade, Vector3.ZERO, 0.12, 0.16, S.BRASS)
	for i in 5:
		S.round_bar(_blade, Basis(Vector3.UP, TAU * i / 5.0) * Vector3(1.1, 0, 0), 0.17, 0.062, S.IRON)
	_add_belt(BLADE - 1.2, 0.5, func() -> Vector3: return Vector3(BLADE - 1.2, _head.position.y, 0), 0.27, Part.SAW, _head)


func _build_rack() -> void:
	for x: float in [ROLL_OFF - 0.35, ROLL_OFF + 0.35]:
		S.rod(self, Vector3(x, TABLE - 0.05, 0.65), Vector3(x, 0.1, 1.9), 0.06, S.IRON)
		S.box(self, Vector3(x, 0.06, (1.9 + RACK_END) / 2.0), Vector3(0.14, 0.12, RACK_END - 1.7), S.TIMBER)
	S.box(self, Vector3(ROLL_OFF, 0.3, RACK_END + 0.1), Vector3(1.1, 0.6, 0.18), S.TIMBER)


func _build_lathe() -> void:
	# The bed, and the end that drives.
	for x: float in [3.35, 5.75]:
		S.box(self, Vector3(x, 0.3, 0), Vector3(0.3, 0.6, 1.3), S.TIMBER.darkened(0.12))
	S.box(self, Vector3(5.0, 0.62, -0.35), Vector3(3.6, 0.2, 0.3), S.IRON)
	S.box(self, Vector3(5.6, 1.45, -0.05), Vector3(0.7, 1.7, 0.7), S.IRON)
	S.box(self, Vector3(5.6, 2.34, -0.05), Vector3(0.8, 0.1, 0.8), S.BRASS)
	_spindle = _turner(Vector3(5.08, LATHE.y, 0), S.ALONG_X, SHAFT_RATE * 0.55 / 0.32, Part.LATHE)
	S.round_bar(_spindle, Vector3.ZERO, 0.2, 0.36, S.STEEL, S.ALONG_Y, 10)
	S.part(_spindle, S.ring(S.toothed(4, 0.42, 0.24), 0.0, 0.1), Vector3(0, -0.12, 0), S.BRASS)
	_add_belt(6.12, 0.55, func() -> Vector3: return Vector3(6.12, LATHE.y, 0), 0.32, Part.LATHE)
	# Two arms that lift the stump off the table.
	add_child(_arms)
	_arms.position = Vector3(LATHE.x, 0.35, 0)
	for side: float in [-0.3, 0.3]:
		S.box(_arms, Vector3(side, -0.06, 0), Vector3(0.12, 0.1, 0.9), S.BRASS)
		S.box(_arms, Vector3(side, -0.5, -0.1), Vector3(0.1, 0.9, 0.1), S.IRON)
	# The wood, and the tool: a long bar in front of the driving end, with the cutter across it.
	add_child(_wood)
	_wood.position = LATHE
	add_child(_tool)
	S.box(_tool, Vector3(0, 0, 0.2), Vector3(0.09, 0.08, 0.4), S.STEEL)
	S.box(_tool, Vector3(1.0, -0.02, 0.44), Vector3(2.2, 0.13, 0.13), S.IRON)
	S.box(_tool, Vector3(2.15, -0.4, 0.44), Vector3(0.4, 1.0, 0.5), S.RED)
	S.box(_tool, Vector3(2.15, -0.96, 0.44), Vector3(0.7, 0.14, 0.7), S.IRON)
	S.box(self, Vector3(6.55, 0.4, 1.0), Vector3(2.3, 0.8, 1.7), S.TIMBER)
	_set_tool()
	# The die on its rod, under a beam.
	for z: float in [-1.15, 1.15]:
		S.box(self, Vector3(2.65, 2.15, z), Vector3(0.2, 4.3, 0.2), S.TIMBER)
	S.box(self, Vector3(3.3, 4.35, 0), Vector3(2.6, 0.24, 0.34), S.TIMBER)
	S.box(self, Vector3(2.65, 4.35, 0), Vector3(0.3, 0.24, 2.6), S.TIMBER)
	_die_rod = S.rod(self, Vector3.ZERO, Vector3.UP, 0.08, S.STEEL)
	add_child(_die)
	S.part(_die, S.ring(S.toothed(0, 0.8, 0.8), 0.0, 0.14), Vector3(-0.07, 0, 0), S.IRON, S.ALONG_X)
	S.part(_die, S.ring(S.toothed(10, 0.76, 0.64), 0.42, 0.14), Vector3(0.06, 0, 0), S.BRASS, S.ALONG_X)
	_die.add_child(_spike)
	S.round_bar(_spike, Vector3(-0.25, 0, 0), 0.07, 0.6, S.STEEL, S.ALONG_X, 8)
	_set_die(DIE_UP)
	# The chute.
	var from := Vector3(LATHE.x, 0.98, 0.45)
	var to := Vector3(LATHE.x, 0.05, 2.7)
	var way := (to - from).normalized()
	for side: float in [-0.2, 0.2]:
		S.box(self, (from + to) / 2.0 + Vector3(side, 0, 0), Vector3(0.14, 0.1, from.distance_to(to)), S.PLANK, Basis(Vector3.RIGHT, Vector3.RIGHT.cross(way).normalized() * -1.0, -way))


## What the dwarf bumps into. Rough boxes, never seen.
func _build_solids() -> void:
	var body := StaticBody3D.new()
	body.add_to_group(&"no_climb")
	add_child(body)
	for one: Array in [
			[Vector3(-0.9, 0.7, 0), Vector3(8.8, 1.4, 1.5)],
			[Vector3(BLADE - 0.75, 2.8, 0), Vector3(0.3, 5.6, 3.3)],
			[Vector3(4.7, 1.2, -0.1), Vector3(3.2, 2.4, 1.5)],
			[Vector3(6.55, 0.8, 1.0), Vector3(2.3, 1.6, 1.7)],
			[Vector3(LATHE.x, 0.45, 1.6), Vector3(0.7, 0.9, 2.2)],
			[Vector3(ROLL_OFF, 0.7, 3.6), Vector3(1.1, 1.4, 6.0)],
			[Vector3(-4.3, 1.9, -3.3), Vector3(4.6, 3.8, 1.8)],
			[Vector3(2.0, 2.0, SHAFT.z), Vector3(8.6, 4.0, 0.4)],
			[CRANE + Vector3(0, 1.2, 0.1), Vector3(1.3, 2.4, 1.5)],
			[BOOTH + Vector3(0, 0.6, 0), Vector3(1.3, 1.2, 1.1)]]:
		var shape := CollisionShape3D.new()
		var block := BoxShape3D.new()
		block.size = one[1]
		shape.shape = block
		shape.position = one[0]
		body.add_child(shape)
