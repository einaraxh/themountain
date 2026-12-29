extends Segment
## The cloud harbour. Three great horns are blown by the wind through the mountain, and the
## clouds stand lower for every one of the first two that sounds. When all three sound the
## sea gate opens, the clouds outside pour in, and the barge rides up on them and out.

const TOWER_FLOOR := Vector3(-28.6, 1.4, 8.4)
const STREET := Vector3(-37.4, -23.0, -80.5)
## How far from a valve the boy can sit and still reach it.
const BOYS_REACH := 5.0

@export_group("Tide")
## Metres per second.
@export var tide_speed := 1.5
@export var flood_speed := 1.75

@onready var land: HarbourLand = $Land
@onready var sea: CloudSea = $Sea
@onready var gate: SeaGate = $Gate
@onready var barge: CloudBarge = $Barge
@onready var peaks: FarPeaks = $FarPeaks
@onready var shape: CliffShape = $CliffShape
@onready var birds: Node3D = $Birds
@onready var sun: DirectionalLight3D = $Sun

var horns: Array[HarbourHorn] = []
var air := HarbourAir.new()
var music := HarbourMusic.new()
var tide := 0.0
var _tide_speed := 0.0
var _tongue: Cargo
var _tongue_lost := 0.0
var _was_aboard := false
var _open := false
var _answered := false
var _out := 0.0
var _started := false
var _most_horns := 0
var _told_boy := false
var _shape_ready := false
var _told_tongue := false


func _ready() -> void:
	_make_horns()
	super()
	player.fall_limit = 400.0 # The clouds catch him first, see _swallow().
	_empty_his_hands()
	air.land = land
	air.sea = sea
	air.gate = gate
	air.barge = barge
	air.sky = $WorldEnvironment.environment.sky.sky_material
	air.far = peaks.paint
	air.environment = $WorldEnvironment.environment
	air.sun = sun
	add_child(air)
	add_child(music)
	barge.put_at(HarbourLand.BERTHS[0])
	barge.called_boy.connect(_call_boy)
	for at: Array in [[Vector3(1.6, 1, 85.2), "harbour"], [Vector3(-35, -11, 83.5), "harbour"], [Vector3(-37, -23, 50.4), "harbour"], [Vector3(-23.4, 1, 10.9), "tower"],
			[Vector3(18, -11, -11), "rock"], [Vector3(18, -23, 26), "rock"], [Vector3(-34.9, -23, -63), "town"]]:
		_add_bell(at[0], at[1])
	birds.hide()
	_cover_until_lit()


## No tools here: nothing to shoot, and nothing to hit.
func _empty_his_hands() -> void:
	player.collision_mask |= CargoLift.RAIL_LAYER # The smooth slopes over the stairs.
	player.floor_constant_speed = true # As quick up them as down.
	player.leave_tools()
	hud.toolbar.hide()


func _make_horns() -> void:
	var first := HarbourHorn.new()
	first.position = Vector3(12.6, 1.0, 97.0)
	first.path = [Vector3(0, 0.7, 0), Vector3(0, 0.9, -4), Vector3(-0.3, 3.2, -9.5), Vector3(-1.2, 7.4, -15.5)]
	first.foot = 0.42
	first.bell = 1.9
	first.lever_at = Vector3(-1.8, 0, 0.2)
	var second := HarbourHorn.new()
	second.position = Vector3(33.4, -11.0, -5.0)
	second.path = [Vector3(0, 0.8, 0), Vector3(0.2, 2.2, -4.2), Vector3(-0.6, 7.5, -7.0), Vector3(-3.4, 13.4, -7.6), Vector3(-9.0, 17.8, -6.0)]
	second.foot = 0.55
	second.bell = 2.7
	second.lever_at = Vector3(-2.6, 0, 0.6)
	second.trouble = HarbourHorn.Trouble.NO_TONGUE
	var third := HarbourHorn.new()
	third.position = Vector3(-40.0, -23.0, -91.5)
	third.path = [Vector3(0, 1.0, 0), Vector3(-2.6, 3.6, -3.2), Vector3(-3.0, 13.0, -4.2), Vector3(-1.4, 24.0, -2.6), Vector3(5.0, 32.5, 3.6)]
	third.foot = 0.8
	third.bell = 4.0
	third.lever_at = Vector3(2.2, 0, 1.4)
	third.trouble = HarbourHorn.Trouble.BLOCKED
	for horn: HarbourHorn in [first, second, third]:
		horn.number = horns.size()
		horn.land = land
		horn.changed.connect(_on_horn.bind(horn))
		horn.boy_wanted.connect(_send_boy)
		horns.append(horn)
		add_child(horn)


func _add_bell(at: Vector3, dock: String) -> void:
	var bell := BargeBell.new()
	bell.barge = barge
	bell.dock = dock
	bell.position = at
	bell.rung.connect(_bring_barge)
	add_child(bell)


func _bring_barge(berth: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	await hud.fade_to_white().finished
	_busy = false
	barge.put_at(berth)
	hud.fade_from_white()


## The light is worked out behind a cover, with the gate and the barge out of the way.
func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	player.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	land.bake(HarbourAir.SUNWARD, gate.bodies)
	if not _look.is_lit():
		await _look.dressed
	_new_tongue()
	player.set_physics_process(true)
	await get_tree().process_frame
	await get_tree().process_frame
	cover.queue_free()
	_started = true
	hud.fade_from_white()
	music.play()


func _new_tongue() -> void:
	_tongue = Cargo.create(Cargo.Kind.TONGUE)
	_tongue.position = TOWER_FLOOR
	add_child(_tongue)


# --- Every moment -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_move_tide(delta)
	barge.tide = tide
	sea.level = tide
	if not _started:
		return
	_watch_feet()
	_watch_tongue(delta)
	_watch_gate(delta)


func _process(_delta: float) -> void:
	for i in 3:
		var mouth := horns[i].mouth()
		sea.horns[i] = Vector4(mouth.x, mouth.z, horns[i].strength, horns[i].time)
	_look.relight(air.figure_light, sun.light_color, sun.light_energy)
	barge.light_up(air.figure_light.lerp(sun.light_color, clampf(sun.light_energy * 0.5, 0.0, 0.5)) * (1.0 + 0.3 * sun.light_energy))
	var beside := _boys_horn()
	barge.boy_listens = beside != null and not _open
	if beside and not _told_boy and _started:
		_told_boy = true
		hud.say("He looks at the valve, then at you.", 4.0)


func sounding() -> int:
	return int(horns[0].sounding) + int(horns[1].sounding)


func _move_tide(delta: float) -> void:
	var step := 0 if _open else sounding()
	barge.tide_step = step
	var goal: float = HarbourLand.TIDES[step]
	if _open and gate.open < 0.22:
		goal = tide # The first clouds are only on their way down.
	var left := absf(goal - tide)
	if left < 0.005:
		tide = goal
		_tide_speed = 0.0
		barge.tide_way = 0
		return
	barge.tide_way = int(signf(goal - tide))
	var top := minf(flood_speed if _open else tide_speed, sqrt(0.7 * left) + 0.05)
	_tide_speed = move_toward(_tide_speed, top, 0.45 * delta) if _tide_speed < top else top
	tide = move_toward(tide, goal, _tide_speed * delta)


# --- The horns ----------------------------------------------------------------------

func _on_horn(horn: HarbourHorn) -> void:
	gate.draw_bar(horn.number, horn.sounding)
	if horn.number < 2:
		HarbourSounds.play(self, Vector3(0, tide, 0), "tide", 1.0 if horn.sounding else 1.12, 2.0, 80.0)
	var all := horns.filter(func(other: HarbourHorn) -> bool: return other.sounding).size()
	music.wanted[1] = 1.0 if all >= 1 else 0.0
	music.wanted[2] = 1.0 if all >= 2 else 0.0
	if horn.sounding:
		player.jolted.emit(0.3 + 0.12 * horn.number)
	if all <= _most_horns:
		return
	# The night only ever gets shorter.
	_most_horns = all
	air.goal = [0.0, 1.0, 1.7, 2.25][all]
	match all:
		1:
			birds.show()
		3:
			_wake_town()


## The lamps have been filled all along. They catch one after another, from the gate southwards.
func _wake_town() -> void:
	air.lamp_front = 130.0
	create_tween().tween_property(air, "lamp_front", -125.0, 26.0).set_delay(2.0)
	hud.say("All three. The gate is waiting.", 5.0)


func _boys_horn() -> HarbourHorn:
	if player.son.state != Son.State.WAITING:
		return null
	for horn in horns:
		if horn.trouble == HarbourHorn.Trouble.NONE and horn.spot().distance_to(player.son.global_position) < BOYS_REACH:
			return horn
	return null


func _call_boy() -> void:
	var horn := _boys_horn()
	if horn == null or _open:
		return
	Effects.play(self, player.global_position, Effects.twang(), 0.6, -4.0)
	await get_tree().create_timer(0.9).timeout
	horn.toggle()


## How he gets there if he is on the other side of the clouds is not explained.
func _send_boy(horn: HarbourHorn) -> void:
	player.hands.empty()
	var hole := horn.to_global(horn.path[0] + Vector3(0, 0.3, 0.9))
	player.son.crawl_into(hole)
	for wait: float in [1.6, 0.5, 0.35, 1.0]:
		await get_tree().create_timer(wait).timeout
		Effects.play(self, horn.to_global(horn.path[2]), Effects.bonk(), randf_range(0.5, 0.8), 4.0)
	await get_tree().create_timer(0.9).timeout
	horn.mend()
	horn.toggle()
	await get_tree().create_timer(0.8).timeout
	player.son.shoot_out(horn.mouth(), STREET)


# --- What can go wrong -----------------------------------------------------------------

func _watch_feet() -> void:
	if player.state == Player.State.FLY or _busy:
		return
	if barge.has_aboard(player):
		_was_aboard = true
		return
	if player.is_on_floor():
		_was_aboard = false
	if player.global_position.y - Player.HALF_HEIGHT < tide - 1.1:
		player.last_safe = Transform3D(Basis.IDENTITY, _dry_place())
		player.fell.emit()


func _dry_place() -> Vector3:
	if _was_aboard:
		return barge.to_global(Vector3(0, CloudBarge.DECK + 0.75, 1.9))
	var best := Vector3.ZERO
	var nearest := INF
	for place in land.refuges:
		var to := place - player.global_position
		to.y *= 0.3
		if place.y > HarbourLand.TIDES[barge.tide_step] and place.y > tide - 0.2 and to.length() < nearest:
			nearest = to.length()
			best = place
	return best + Vector3.UP * 0.75


func _put_back(how: Callable) -> void:
	# The barge may have moved on while the screen went white.
	super(func() -> void:
		player.last_safe = Transform3D(Basis.IDENTITY, _dry_place())
		how.call())


func _watch_tongue(delta: float) -> void:
	if horns[1].trouble == HarbourHorn.Trouble.NONE:
		return
	if is_instance_valid(_tongue):
		if player.hands.cargo == _tongue and not _told_tongue:
			_told_tongue = true
			hud.say("A tongue of bronze, from something very large.", 4.0)
		if not _tongue.is_loose() or _tongue.global_position.y > tide - 1.5:
			return
		_tongue.queue_free()
		_tongue = null
	_tongue_lost += delta
	if _tongue_lost > 2.0:
		_tongue_lost = 0.0
		_new_tongue()
		hud.say("The boy has carried it back up the tower. He does not look tired.", 4.0)


func _watch_gate(delta: float) -> void:
	# The pale thing on the wall, once the clouds have uncovered it.
	if not _shape_ready and barge.tide_step == 2 and barge.tide_way == 0:
		_shape_ready = true
		var from := Vector3(0, 6, -70)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.RIGHT * 80.0, PaintedBuilder.ROCK_LAYER))
		if hit:
			shape.settle(hit.position, Vector3(-1, 0, 0.35))
			shape.fled.connect(func() -> void: music.hush = 5.0)
	var all := horns.all(func(horn: HarbourHorn) -> bool: return horn.sounding)
	if not _open and all and tide == HarbourLand.TIDES[2] and barge.has_aboard(player) and barge.global_position.z < -64.0 and barge.berth.is_empty():
		_open_gate()
	if not _open:
		return
	sea.show_fall(smoothstep(0.03, 0.2, gate.open) * (1.0 - smoothstep(-2.5, -0.3, tide)))
	if tide < -0.5:
		barge.drift_to(Vector2(0, -66), delta)
	if gate.open > 0.85:
		land.open_gate()
	if barge.global_position.z < -185.0:
		_out += delta
		if _out > 1.5 and not _answered:
			_answered = true
			_answer()


func _open_gate() -> void:
	_open = true
	barge.free_of_berths = true
	for horn in horns:
		horn.locked = true
	gate.start_opening()
	air.pace = 13.0
	air.goal = 3.0
	music.wanted = [1.0, 1.0, 1.0, 1.0]
	player.jolted.emit(0.6)


## Forty-six years of silence.
func _answer() -> void:
	music.hush = 11.0
	for horn in horns:
		if horn.sounding:
			horn.locked = false
			horn.toggle()
			horn.locked = true
	await get_tree().create_timer(4.5).timeout
	HarbourSounds.play(self, FarPeaks.ANSWER, "answer", 1.0, 6.0, 400.0)
	peaks.answer()
	await get_tree().create_timer(3.0).timeout
	hud.say("Something out there answers.", 7.0)
