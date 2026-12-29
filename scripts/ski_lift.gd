class_name SkiLift
extends CargoLift
## The first lift, as the clan left it: something like an old ski lift that barely runs. He
## takes the lever on the platform and drives it himself, W the way he faces and S back. It
## starts and stops softly, but slips, jerks and groans on the way. It always gets there, and
## it can be called from both ends, so nobody is stranded.

signal called_boy

const UP_SPEED := 4.6
const DOWN_SPEED := 5.6
## Called from a station, with nobody at the lever.
const EMPTY_SPEED := 5.0
const PULL := 1.5
const COAST := 1.1
## Let go this close to a dock, it finds the hook by itself.
const HOOK := 2.2
const STAND := Vector3(0.95, 0, 0)
const LEVER := Vector3(1.6, 0, 0)

## The view from the lever, see camera_rig.gd.
var heading := 0.0
var view_distance := 23.0
var view_height := 3.0

var driver: Player
## Whether the winding gears have what they need.
var ready_to_go := false

## 1 up, -1 down, 0 let go.
var _wish := 0.0
## 1 if W takes him up.
var _forward := 1.0
var _called := -1
var _at_lever := 1.0
var _slip_in := 5.0
var _slipping := 0.0
var _jolt := 0.0
var _jolt_speed := 0.0
var _creaks := 1.0
var _arm := Node3D.new()
var _motor: AudioStreamPlayer3D


func _ready() -> void:
	super()
	# The lever of the other lifts sends it all the way by itself. This one is held.
	for child in get_children():
		if child is LiftLever:
			child.queue_free()
	_arm.position = LEVER + Vector3.UP * 0.55
	add_child(_arm)
	var post := TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.TIMBER)
		w.b.timber(LEVER + Vector3.DOWN * 0.1, LEVER + Vector3.UP * 0.62, 0.24)
		w.b.paint(ConceptWorks.RUST)
		w.b.box(Transform3D(Basis.IDENTITY, LEVER + Vector3.UP * 0.6), Vector3(0.32, 0.12, 0.4)), Node3D.new())
	add_child(post)
	_arm.add_child(TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.IRON)
		w.b.timber(Vector3.ZERO, Vector3.UP * 0.72, 0.08)
		w.b.paint(ConceptWorks.RED)
		w.b.box(Transform3D(Basis.IDENTITY, Vector3.UP * 0.78), Vector3(0.17, 0.2, 0.17)), Node3D.new()))
	Handle.make(self, LEVER + Vector3(-0.3, 0.5, 0), _offer, _take)
	_motor = BasinSounds.hum(self, Vector3.UP * hang, "wheel", -60.0, 6.0, 60.0)


func has_aboard(who: Player) -> bool:
	return _is_over_deck(to_local(who.global_position), 2.6)


func _offer(hands: Hands) -> String:
	return "E: take the lever" if ready_to_go and driver == null and has_aboard(hands.player) else ""


func _take(hands: Hands) -> void:
	driver = hands.player
	_called = -1
	_at_lever = 0.0
	var up := to_global_way(1.0)
	# Out of a dock there is one way to go. Elsewhere it is the way he looks.
	if share <= 0.0:
		_forward = 1.0
	elif share >= 1.0:
		_forward = -1.0
	else:
		_forward = 1.0 if up.dot(Vector3.FORWARD.rotated(Vector3.UP, hands.player.camera_yaw)) >= 0.0 else -1.0
	var ahead := up * _forward
	# Seen a little from the side.
	heading = atan2(-ahead.x, -ahead.z) - 0.55 * _forward
	hands.take_helm(self)


## Along the line on the ground, towards the top or away from it.
func to_global_way(way: float) -> Vector3:
	return ((far_dock - home_dock) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, get_parent_node_3d().global_rotation.y) * way


func helm_prompt() -> String:
	return "" if absf(_velocity) > 2.5 else "W/S: %s   E: let go" % ("up and down" if _forward > 0.0 else "down and up")


## Called instead of walking by whoever stands at the lever.
func steer(_hands: Hands, delta: float) -> void:
	var held := Input.get_axis(&"move_back", &"move_forward")
	_wish = held * _forward if absf(held) > 0.2 else 0.0
	_at_lever = minf(_at_lever + delta / 0.35, 1.0)


## Calls it to one of the docks.
func send(to: int) -> void:
	if driver == null:
		_called = to


func is_docked(at: int) -> bool:
	return not moving and goal == at


## At a dock at once, for a saved game or a skip.
func put_at(end: int) -> void:
	share = end
	goal = end
	moving = false
	_called = -1
	_velocity = 0.0
	_wish = 0.0
	if is_inside_tree():
		_place()
		reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if _posing:
		return
	_time += delta
	if driver and driver.hands.helm != self:
		driver = null
		_wish = 0.0
	_drive(delta)
	# A knock swings on for a while, like anything that hangs from a rope.
	_jolt_speed += (-_jolt * 38.0 - _jolt_speed * 2.6) * delta
	_jolt += _jolt_speed * delta
	_dip = dip - _jolt
	_balance(delta)
	_lean_speed += Vector2(sin(_time * 1.7) + sin(_time * 2.9), sin(_time * 1.3 + 1.0)) * 0.055 * _free() * delta
	_place()
	if driver:
		_hold_him(delta)
	_arm.rotation.x = lerpf(_arm.rotation.x, -0.55 * _wish, 1.0 - exp(-9.0 * delta))
	var loud := absf(_velocity) / DOWN_SPEED
	_motor.volume_db = lerpf(_motor.volume_db, linear_to_db(maxf(loud, 0.001)) - 2.0, 1.0 - exp(-6.0 * delta))
	_motor.pitch_scale = 0.55 + 0.5 * loud
	_catch_loose_ones(delta)


func _drive(delta: float) -> void:
	var length := home_dock.distance_to(far_dock)
	var wish := _wish
	var top := UP_SPEED if wish > 0.0 else DOWN_SPEED
	var coming_in := 0.0
	if driver == null and _called >= 0:
		wish = signf(_called - share)
		top = EMPTY_SPEED
		if wish == 0.0:
			_called = -1
	if wish == 0.0 and moving:
		for end: float in [0.0, 1.0]:
			if absf(end - share) * length < HOOK:
				coming_in = signf(end - share)
	if coming_in != 0.0:
		wish = coming_in
		top = 0.7
	if wish == 0.0 and _velocity == 0.0:
		return
	if not ready_to_go and driver == null and _called < 0:
		return
	var way := signf(wish) if wish != 0.0 else signf(_velocity)
	# Nothing further out than a dock, and nothing to do there.
	if (share <= 0.0 and way < 0.0) or (share >= 1.0 and way > 0.0):
		_velocity = 0.0
		return
	if not moving and wish != 0.0:
		moving = true
		goal = -1
		set_off.emit(way > 0.0)
		_knock(0.10, 0.6)
	# An old gear: it never runs evenly, and now and then it loses its grip.
	var uneven := 0.86 + 0.09 * sin(_time * 2.3) + 0.05 * sin(_time * 5.9 + 1.0)
	_slipping = maxf(_slipping - delta, 0.0)
	if absf(_velocity) > 2.0:
		_slip_in -= delta
		if _slip_in <= 0.0:
			_slip_in = randf_range(4.0, 8.0)
			_slipping = 0.35
			_velocity *= 0.5
			_knock(0.2, 1.0)
	var wanted := wish * top * uneven * (0.3 if _slipping > 0.0 else 1.0)
	var rate := PULL if wish != 0.0 else COAST
	if signf(wanted) != signf(_velocity) and wish != 0.0:
		rate *= 1.6
	_velocity = move_toward(_velocity, wanted, rate * delta)
	# Softly into the dock.
	var left := (1.0 - share if _velocity > 0.0 else share) * length
	var most := sqrt(2.0 * 1.1 * left) + 0.12
	_velocity = clampf(_velocity, -most, most)
	share = clampf(share + _velocity * delta / length, 0.0, 1.0)
	travelled += _velocity * delta
	_rumble += absf(_velocity) * delta
	if _rumble > 2.2:
		_rumble = 0.0
		Effects.play(get_parent(), _trolley.global_position, Effects.click(), 0.3 + absf(_velocity) * 0.03, -6.0)
	_creaks -= delta * absf(_velocity) / 3.0
	if _creaks <= 0.0:
		_creaks = randf_range(1.2, 3.4)
		Effects.play(get_parent(), _trolley.global_position, Effects.twang(), randf_range(0.28, 0.42), -9.0)
	if _velocity != 0.0 and (share <= 0.0 or share >= 1.0 or (left < 0.02 and wish != 0.0)):
		share = roundf(share)
		_velocity = 0.0
		moving = false
		goal = roundi(share)
		_called = -1
		_knock(0.06, 0.5)
		docked.emit(goal == 1)


## It drops a little, swings, and something in it complains.
func _knock(drop: float, loud: float) -> void:
	_jolt_speed -= drop * 7.0
	_lean_speed += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * drop * 1.6
	Effects.play(get_parent(), _trolley.global_position, Effects.clang(), randf_range(0.38, 0.5), -8.0 + loud * 5.0)
	Effects.dust(get_parent(), _trolley.global_position, Vector3.DOWN, 0.4, Color(0.46, 0.27, 0.18))
	if driver:
		var stage := driver.get_parent() as Segment
		if stage:
			stage.rig.shake(loud * 0.35)


## He walks the last step to the lever, and then goes where it goes.
func _hold_him(delta: float) -> void:
	var soft := 1.0 if _at_lever == 1.0 else 1.0 - exp(-12.0 * delta)
	driver.global_position = to_global(to_local(driver.global_position).lerp(STAND + Vector3.UP * (Player.HALF_HEIGHT + 0.03), soft))
	var ahead := to_global_way(_forward)
	driver.visual.rotation.y = lerp_angle(driver.visual.rotation.y, atan2(-ahead.x, -ahead.z), soft)
	driver.velocity = Vector3.ZERO
	driver.last_safe = driver.global_transform # Or going down counts as a fall.


# --- Building it ----------------------------------------------------------------------------

func _build_deck() -> void:
	var looks := TileKit.piece(func(w: ConceptWorks) -> void: w.ski_platform(), Node3D.new())
	add_child(looks)
	_solid(self, Vector3(0, -0.2, 0), Vector3(deck.x, 0.4, deck.y + 0.16))
	_rail.sync_to_physics = false
	_rail.collision_layer = RAIL_LAYER
	_rail.collision_mask = 0
	_rail.top_level = true
	_rail.add_to_group(&"no_climb")
	add_child(_rail)
	for x: float in [-1.0, 1.0]:
		_solid(_rail, Vector3(x * (deck.x / 2.0 - 0.06), 0.8, 0), Vector3(0.2, 1.6, deck.y))
	# A few boards on ropes at either end, for a gate: 0 faces home (+Z) and 1 the far side.
	for i in 2:
		var way := 1.0 if i == 0 else -1.0
		var hinge := Node3D.new()
		hinge.position = Vector3(0, 0.02, way * (deck.y / 2.0 + 0.02))
		add_child(hinge)
		_flaps.append(hinge)
		hinge.add_child(TileKit.piece(func(w: ConceptWorks) -> void:
			for k in 6:
				w.b.paint([ConceptWorks.GRAY_WOOD, ConceptWorks.TIMBER][k % 2] if k != 4 else ConceptWorks.FRESH)
				w.b.box(Transform3D(Basis(Vector3.BACK, (k % 3 - 1) * 0.03), Vector3((k - 2.5) * 0.62, 0.46, 0)), Vector3(0.52, 0.9 - 0.1 * (k % 2), 0.07))
			w.b.paint(ConceptWorks.TIMBER)
			w.b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.6, way * -0.07)), Vector3(3.8, 0.12, 0.08)), Node3D.new(), i + 3))
		_gates.append(_solid(_rail, Vector3(0, 0.8, way * deck.y / 2.0), Vector3(deck.x, 1.6, 0.14)))
	set_meta(&"light_height", 1.6)
	add_to_group(&"figures")


func _build_trolley() -> void:
	_trolley.top_level = true
	add_child(_trolley)
	_trolley.add_child(TileKit.piece(func(w: ConceptWorks) -> void: w.ski_trolley(), Node3D.new()))
	for i in 4:
		_cables.append(Drawbridge.link(self))
		var hanger := Drawbridge.link(self)
		hanger.hide() # The platform has its own chains.
		_hangers.append(hanger)
	for i in 4:
		(_cables[i].mesh as BoxMesh).size = Vector3(0.14, 0.14, 1.0) if i < 2 else Vector3(0.07, 0.07, 1.0)
