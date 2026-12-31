extends "res://scripts/shore.gd"
## The quarry hook, stage 1: a flooded pit under a bluff. A bolt turns the funnel under the waterfall:
## in the middle it floods the pit, to the left it drains it and drives the crane, to the right it
## drains it and drives the freight lift. The way through is in README.md.

enum Water { MIDDLE, BLUE, RED }

const BLUE := Color(0.24, 0.45, 0.78)
const RED := Color(0.78, 0.25, 0.2)
const GRAY := Color(0.56, 0.55, 0.52)
const WOOD := Color(0.55, 0.39, 0.25)
## Height of the water when the pit is full, and of the decks: the buoy floats 4 to 24 m, and the
## elevator on the other end of its cable goes the other way.
const FULL := 23.4
const LOW := 4.0
const HIGH := 24.0
const FUNNEL := Vector3(0, 53, 8.5)
const BLUE_WHEEL := Vector3(-24, 44, 8.0)
const RED_WHEEL := Vector3(22, 44, 8.0)
const FREIGHT := 25.0
const FREIGHT_LOW := 0.6
const FREIGHT_HIGH := 64.0
const LINE_LIFT := Vector3(18, 64, -14)
const PATH: Array[Vector3] = [Vector3(-53.5, 27.5, 38.5), Vector3(-50.0, 27.3, 38.4), Vector3(-36.0, 12.3, 37.5), Vector3(-31.0, 11.5, 36.9)]

@export var fill_time := 6.0
## A fall further than this onto the ground puts him back where he stood.
@export var worst_fall := 12.0
@export var freight_speed := 4.0
## Degrees from the red axle he may stand and still get a bolt through both flanges.
@export var pin_angle := 12.0

var crane := HookCrane.new()
var plant := HookPlant.new()
var cog: HookLoad
var boulder: HookLoad
var loads: Array[HookLoad] = []
var water := Water.MIDDLE
## How full the pit is, 0 to 1.
var full := 1.0
var pinned := false
var wedged := true
var finished := false

var _bow: HookBow
var _sight := Crosshair.new()
var _pool: MeshInstance3D
var _falls: Array[MeshInstance3D] = []
var _funnel := Node3D.new()
var _buoy: AnimatableBody3D
var _elevator: AnimatableBody3D
var _cables: Array[MeshInstance3D] = []
var _freight: AnimatableBody3D
## Its height. The body itself follows a moment later.
var _lifted := FREIGHT_LOW
var _wheels: Array[Node3D] = []
var _bolt_pin: Node3D
var _wedge: Node3D
var _seat := Node3D.new()
var _line_wheels: Array[Node3D] = []
var _line_cog := Node3D.new()
var _fell_from := -INF


func _ready() -> void:
	super()
	_build_water()
	_build_decks()
	_build_freight()
	_build_chute()
	_build_line_lift()
	cog = HookLoad.new_load(false, self, HookCrane.on_arc(70.0, 0.35))
	boulder = HookLoad.new_load(true, self, PATH[0])
	loads.assign([cog, boulder])
	for one in loads:
		add_child(one)
	boulder.stuck = true
	plant.quarry = self
	plant.position = HookCrane.on_arc(100.0, 0.0)
	add_child(plant)
	crane.quarry = self
	crane.park = Vector2(160.0, 32.0 + Player.HALF_HEIGHT + 0.05)
	crane.angle = crane.park.x
	crane.height = crane.park.y
	add_child(crane)
	_seat.position = Vector3(-4.6, 65.0, 1.0)
	_seat.rotation.y = PI
	HookWorks.block(self, _seat.position + Vector3.DOWN * 0.5, Vector3(1.0, 1.0, 1.0), WOOD)
	for x: float in [-0.35, 0.35]:
		HookWorks.beam(self, _seat.position + Vector3(x, -0.9, 1.0), _seat.position + Vector3(x, 0.5, 0.75), 0.08, BLUE)
	add_child(_seat)
	Handle.make(self, _seat.position, _offer_seat, _use_seat)
	# Only what he needs here.
	var hammer := player.hammer
	player.leave_tools()
	_bow = HookBow.new()
	player.learn(hammer)
	hammer.only_pitons = true
	player.learn(_bow)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_sight)
	_sight.set_anchors_preset(Control.PRESET_CENTER)
	_show_water()


# --- Every tick ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	_sight.visible = not _outside and _bow != null and _bow.equipped and _bow.can_aim() and _sight.get_viewport_rect().size.x > 0.0
	if _sight.visible:
		_sight.show_state(_bow.rounds > 0)


func _physics_process(delta: float) -> void:
	_run_water(delta)
	_run_freight(delta)
	if _outside or _busy or player.state == Player.State.FLY:
		return
	_watch_falls()
	_watch_water()


## Too far down, and he is put back where he last stood.
func _watch_falls() -> void:
	if player.state == Player.State.AIR:
		_fell_from = maxf(_fell_from, player.global_position.y)
		return
	if player.state == Player.State.GROUND and _fell_from - player.global_position.y > worst_fall:
		hud.say("That was too far down", 2.5)
		_put_back(player.respawn)
	_fell_from = -INF


## The water lifts him out, without anything in his hands.
func _watch_water() -> void:
	if full < 0.03 or player.global_position.y - Player.HALF_HEIGHT > _level() - 0.9 or _is_on(_buoy) or _is_on(_elevator):
		return
	if crane.rider:
		crane.release()
	player.hands.empty()
	hud.say("The water carries you up to the walkway", 3.0)
	_put_back(func() -> void: player.place(Transform3D(Basis.IDENTITY, _nearest_bank() + Vector3.UP * 0.8)))


func _nearest_bank() -> Vector3:
	var best := Vector3(0, 24, 68)
	for one: Vector3 in [Vector3(-38, 24, 68), Vector3(38, 24, 68), Vector3(-67, 24, 40)]:
		if one.distance_to(player.global_position) < best.distance_to(player.global_position):
			best = one
	return best


func _is_on(deck: Node3D) -> bool:
	var off := player.global_position - deck.global_position
	return maxf(absf(off.x), absf(off.z)) < 5.0 and off.y > 0.0 and off.y < 3.0


## A dart too many: the puzzle starts over. His ropes and Gnorp at the crane stay.
func _on_died() -> void:
	_put_back(reset_puzzle)


func reset_puzzle() -> void:
	crane.reset()
	player.hands.empty()
	player.unhook()
	plant.reset()
	pinned = false
	_bolt_pin.hide()
	if not finished:
		for one in loads:
			one.go_home()
	wedged = true
	_wedge.show()
	boulder.stuck = true
	_lifted = FREIGHT_LOW
	_freight.position.y = _lifted
	water = Water.MIDDLE
	full = 1.0
	_show_water()
	_move_decks()
	player.health = player.max_health
	_fell_from = -INF
	var at := Vector3(-62, 32, 17) if player.son.state == Son.State.PERCHED else start_place
	player.place(Transform3D(Basis(Vector3.UP, deg_to_rad(start_turn)), at + Vector3.UP * 0.8))
	player.state = Player.State.AIR
	rig.snap_behind()
	hud.say("The poison was too much. The quarry is as it was", 4.0)


# --- Water ----------------------------------------------------------------------------------

## What the funnel is turned to. Between blue and red the pit stays dry.
func turn_funnel(to: Water) -> void:
	if to == water:
		return
	water = to
	Effects.play(self, FUNNEL, Effects.rumble(), 1.0, 10.0)
	_show_water()
	hud.say(["The pit fills. Both wheels stop", "Blue: the crane has power", "Red: the freight wheel turns"][to], 2.5)


func is_dry() -> bool:
	return full < 0.06


func _level() -> float:
	return smoothstep(0.0, 1.0, full) * FULL


func _run_water(delta: float) -> void:
	full = move_toward(full, 1.0 if water == Water.MIDDLE else 0.0, delta / fill_time)
	_pool.position.y = _level()
	_pool.visible = full > 0.0
	_funnel.rotation.z = lerp_angle(_funnel.rotation.z, [0.0, 0.5, -0.5][water], 1.0 - exp(-5.0 * delta))
	_wheels[0].rotate_z(delta * 1.4 if water == Water.BLUE else 0.0)
	_wheels[1].rotate_z(-delta * 1.4 if water == Water.RED else 0.0)
	_move_decks()
	if finished:
		for one in _line_wheels:
			one.rotate_y(delta * 1.2)


func _move_decks() -> void:
	var up := smoothstep(0.0, 1.0, full) * (HIGH - LOW)
	_buoy.position.y = LOW + up
	_elevator.position.y = LOW + 2.0 * (HIGH - LOW) - up
	for i in 2:
		var deck: Node3D = [_buoy, _elevator][i]
		HookWorks.stretch(_cables[i], Vector3(deck.position.x, 62.5, 73.0), deck.position + Vector3(0, 0, 4.6), 0.12)


func _show_water() -> void:
	for old in _falls:
		old.queue_free()
	_falls.assign([HookWorks.fall(self, Vector3(0, 63.5, 4.6), FUNNEL + Vector3(0, 1.0, -1.5), 4.0)])
	match water:
		Water.MIDDLE: _falls.append(HookWorks.fall(self, FUNNEL + Vector3(0, -1.5, 0), Vector3(0, 0, 9.5), 4.0))
		Water.BLUE:
			_falls.append(HookWorks.fall(self, FUNNEL + Vector3(-2.5, -0.5, 0), BLUE_WHEEL + Vector3(3.0, 5.2, 0), 2.4))
			_falls.append(HookWorks.fall(self, BLUE_WHEEL + Vector3(-1.0, -4.5, 0.3), Vector3(-26, 0, 9), 2.4))
		Water.RED:
			_falls.append(HookWorks.fall(self, FUNNEL + Vector3(2.5, -0.5, 0), RED_WHEEL + Vector3(-3.0, 5.2, 0), 2.4))
			_falls.append(HookWorks.fall(self, RED_WHEEL + Vector3(1.0, -4.5, 0.3), Vector3(24, 0, 9), 2.4))


func _build_water() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(136, 72)
	_pool = MeshInstance3D.new()
	_pool.mesh = sheet
	_pool.position = Vector3(0, FULL, 37)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.25, 0.47, 0.53, 0.86)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pool.material_override = paint
	_pool.set_meta(&"no_look", true)
	add_child(_pool)
	_funnel.position = FUNNEL
	add_child(_funnel)
	for x: float in [-2.2, 2.2]:
		HookWorks.box(_funnel, Vector3(x, 0.6, 0), Vector3(0.4, 2.4, 4.0), WOOD)
	HookWorks.box(_funnel, Vector3(0, -0.6, 0), Vector3(4.6, 0.4, 4.0), WOOD)
	HookWorks.beam(self, FUNNEL + Vector3(0, -1, 1.0), Vector3(0, 50, 3.0), 0.7, WOOD)
	# A paddle for each place it can stand in.
	for one: Array in [[Vector3(-5.0, 0.4, 2.0), BLUE, Water.BLUE], [Vector3(5.0, 0.4, 2.0), RED, Water.RED], [Vector3(0, -4.0, 2.0), Color(0.86, 0.84, 0.76), Water.MIDDLE]]:
		HookWorks.beam(self, FUNNEL + Vector3(0, -0.8, 1.6), FUNNEL + one[0], 0.3, WOOD)
		HookWorks.box(self, FUNNEL + one[0], Vector3(2.4, 2.8, 0.3), one[1])
		var to: Water = one[2]
		HookTarget.make(self, FUNNEL + one[0] + Vector3(0, 0, 0.2), func(_who: Player) -> bool: return water != to, turn_funnel.bind(to))
	for i in 2:
		var at: Vector3 = [BLUE_WHEEL, RED_WHEEL][i]
		var color: Color = [BLUE, RED][i]
		var wheel := Node3D.new()
		wheel.position = at
		add_child(wheel)
		_wheels.append(wheel)
		for k in 12:
			var turn := Basis(Vector3.BACK, TAU * k / 12.0)
			var arm := HookWorks.box(wheel, turn * Vector3(2.4, 0, 0), Vector3(4.8, 0.3, 0.5), WOOD)
			arm.basis = turn
			var paddle := HookWorks.box(wheel, turn * Vector3(4.7, 0, 0), Vector3(0.9, 0.2, 2.6), color)
			paddle.basis = turn
		var hub := HookWorks.drum(wheel, Vector3.ZERO, 0.9, 3.4, color)
		hub.rotation.x = PI / 2.0
		HookWorks.box(self, at + Vector3(0, 0, -2.6), Vector3(0.8, 0.8, 3.0), Color(0.35, 0.33, 0.32))
	# What the wheels drive, in their own colours along the cliff.
	HookWorks.beam(self, Vector3(-24, 44, 4.7), Vector3(-24, 64.6, 4.7), 0.6, BLUE)
	HookWorks.beam(self, Vector3(-24, 64.6, 4.7), Vector3(-2, 64.6, 1.8), 0.6, BLUE)
	HookWorks.beam(self, Vector3(22, 44, 4.7), Vector3(36.6, 44, 4.7), 0.6, RED)
	HookWorks.beam(self, Vector3(36.6, 44, 4.7), Vector3(36.6, 65, 16.0), 0.6, RED)
	# Two loose flanges on the red axle, for one bolt.
	for z: float in [1.9, 2.5]:
		var flange := HookWorks.drum(self, RED_WHEEL + Vector3(0, 0, z), 1.3, 0.25, Color(0.9, 0.6, 0.3) if z > 2.0 else RED)
		flange.rotation.x = PI / 2.0
	_bolt_pin = HookWorks.beam(self, RED_WHEEL + Vector3(0.5, 0.2, 4.0), RED_WHEEL + Vector3(0.3, 0.1, 1.0), 0.2, Color(0.95, 0.95, 0.9))
	_bolt_pin.hide()
	HookTarget.make(self, RED_WHEEL + Vector3(0, 0, 2.8), _can_pin, _put_pin)


## Straight enough in front of the axle.
func _can_pin(who: Player) -> bool:
	var to := who.global_position - RED_WHEEL
	return not pinned and rad_to_deg(to.angle_to(Vector3.BACK)) <= pin_angle


func _put_pin() -> void:
	pinned = true
	_bolt_pin.show()
	hud.say("The bolt holds the red wheel to the freight lift", 3.0)


# --- Decks, freight lift and chute -------------------------------------------------------------

func _build_decks() -> void:
	_buoy = HookWorks.deck(self, Vector3(-22, HIGH, 67), Vector2(7.7, 9.6), WOOD)
	for x: float in [-2.4, 2.4]:
		var barrel := HookWorks.drum(_buoy, Vector3(x, -1.4, 0), 0.9, 8.0, Color(0.62, 0.38, 0.19))
		barrel.rotation.x = PI / 2.0
	_elevator = HookWorks.deck(self, Vector3(22, HIGH, 67), Vector2(7.7, 9.6), WOOD.lightened(0.15))
	for i in 2:
		_cables.append(HookWorks.box(self, Vector3.ZERO, Vector3.ONE, Color(0.25, 0.22, 0.2)))
	HookWorks.beam(self, Vector3(-22, 62.5, 73.0), Vector3(22, 62.5, 73.0), 0.12, Color(0.25, 0.22, 0.2))
	for x: float in [-22.0, 22.0]:
		var wheel := HookWorks.drum(self, Vector3(x, 62.0, 73.0), 1.0, 0.4, GRAY)
		wheel.rotation.x = PI / 2.0
	HookWorks.beam(self, Vector3(22, 59, 84), Vector3(22, 62, 73.0), 0.5, WOOD)
	HookWorks.beam(self, Vector3(-22, 60, 76), Vector3(-22, 62, 73.0), 0.5, WOOD)


func _build_freight() -> void:
	var at := HookCrane.on_arc(FREIGHT, FREIGHT_LOW)
	_freight = HookWorks.deck(self, at, Vector2(7.8, 7.8), Color(0.62, 0.36, 0.27))
	for x: float in [-4.2, 4.2]:
		HookWorks.beam(self, Vector3(at.x + x, 0, 16.6), Vector3(at.x + x, 67, 16.6), 0.35, RED)


func freight_is_down() -> bool:
	return _lifted < FREIGHT_LOW + 0.05


func over_freight(p: Vector3) -> bool:
	var off := p - _freight.position
	return maxf(absf(off.x), absf(off.z)) < 4.6


func _run_freight(delta: float) -> void:
	# The ratchet: it only ever goes up, and only with the cog on it.
	if water != Water.RED or not pinned or not is_dry() or cog.place != "lift" or _lifted >= FREIGHT_HIGH:
		return
	if crane.rider and over_freight(crane.hook()):
		return
	var before := _lifted
	_lifted = minf(before + freight_speed * delta, FREIGHT_HIGH)
	_freight.position.y = _lifted
	cog.global_position = Vector3(_freight.position.x, _lifted + cog.tall(), _freight.position.z)
	cog.stuck = _lifted < FREIGHT_HIGH
	if floorf(before / 2.0) != floorf(_lifted / 2.0):
		Effects.play(self, _freight.position, Effects.clack(), 0.6, 6.0)
	if not cog.stuck:
		hud.say("The cog is up on the bluff", 3.0)


func _build_chute() -> void:
	var from := Vector3(-49.5, 25.6, 38.4)
	var to := Vector3(-36.5, 10.6, 37.6)
	for side: Array in [[0.0, 0.0, 3.6, 0.4], [-1.9, 0.6, 0.4, 1.4], [1.9, 0.6, 0.4, 1.4]]:
		var part := HookWorks.box(self, Vector3.ZERO, Vector3(side[2], side[3], from.distance_to(to)), GRAY)
		var turn := Basis.looking_at((to - from).normalized(), Vector3.UP)
		part.transform = Transform3D(turn, (from + to) / 2.0 + turn * Vector3(side[0], side[1] - 0.2, 0))
	_wedge = HookWorks.box(self, PATH[0] + Vector3(2.1, -0.7, 0), Vector3(0.7, 1.7, 2.6), Color(0.95, 0.75, 0.3))
	HookTarget.make(self, PATH[0] + Vector3(2.5, -0.3, 0), func(_who: Player) -> bool: return wedged, _knock_wedge)


func _knock_wedge() -> void:
	wedged = false
	_wedge.hide()
	var roll := boulder.moving()
	for i in range(1, PATH.size()):
		roll.tween_property(boulder, "global_position", PATH[i], [0.0, 0.9, 1.3, 0.7][i]).set_ease(Tween.EASE_IN if i == 1 else Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD if i == 1 else Tween.TRANS_LINEAR)
		roll.parallel().tween_property(boulder, "rotation:z", -[0.0, 1.2, 14.0, 17.0][i], [0.0, 0.9, 1.3, 0.7][i])
	roll.tween_callback(func() -> void:
		boulder.stuck = false
		Effects.play(self, boulder.global_position, Effects.rumble(), 1.0, 6.0))


# --- What the loads tell -------------------------------------------------------------------------

## Somebody has taken hold of it.
func took(one: HookLoad) -> void:
	if one.place == "burrow":
		plant.contain(false)
	one.place = ""


## It lies still on the ground now.
func landed(one: HookLoad) -> void:
	one.place = ""
	var goal := Vector3.INF
	if one == cog and over_freight(one.global_position) and absf(one.global_position.y - one.tall() - _freight.position.y) < 1.0:
		one.place = "lift"
		goal = _freight.position + Vector3.UP * one.tall()
	elif one == boulder and one.global_position.y < 6.0 and Vector2(one.global_position.x - plant.position.x, one.global_position.z - plant.position.z).length() < 3.2:
		one.place = "burrow"
		goal = plant.position + Vector3.UP * (one.tall() + 0.2)
		plant.contain(true)
		hud.say("The plant is shut in", 3.0)
	if goal != Vector3.INF:
		one.moving().tween_property(one, "global_position", goal, 0.2)


# --- Gnorp at the crane ------------------------------------------------------------------------------

func crane_runs() -> bool:
	return water == Water.BLUE and player.son.state == Son.State.PERCHED


func why_no_crane() -> String:
	return "Nobody at the controls" if player.son.state != Son.State.PERCHED else "No power. Blue drives the crane"


func _offer_seat(hands: Hands) -> String:
	match hands.player.son.state:
		Son.State.CARRIED: return "E: put Gnorp at the controls"
		Son.State.PERCHED: return "E: take Gnorp on your back"
	return ""


func _use_seat(hands: Hands) -> void:
	if hands.player.son.state == Son.State.CARRIED:
		hands.player.son.perch(_seat)
	else:
		hands.player.son.leave_perch()


# --- The line lift --------------------------------------------------------------------------------------

func _build_line_lift() -> void:
	HookWorks.block(self, LINE_LIFT + Vector3(0, 0.4, -1.5), Vector3(7, 0.8, 4), GRAY)
	for x: float in [-3.0, 3.0]:
		HookWorks.block(self, LINE_LIFT + Vector3(x, 3.5, -1.5), Vector3(0.7, 7, 0.7), WOOD)
	HookWorks.box(self, LINE_LIFT + Vector3(0, 7.2, -1.5), Vector3(8, 0.7, 1.0), WOOD)
	for x: float in [-2.6, 2.6]:
		var wheel := Node3D.new()
		wheel.position = LINE_LIFT + Vector3(x * 0.98, 1.3, -1.5)
		add_child(wheel)
		_line_wheels.append(wheel)
		HookWorks.cog(wheel, 0.95, 0.4, Color(0.4, 0.38, 0.37), 12)
	_line_cog.position = LINE_LIFT + Vector3(0, 1.3, -1.5)
	add_child(_line_cog)
	_line_wheels.append(_line_cog)
	HookWorks.drum(self, LINE_LIFT + Vector3(0, 1.1, -1.5), 0.25, 1.2, Color(0.3, 0.3, 0.32))
	HookWorks.beam(self, LINE_LIFT + Vector3(0, 7.8, -1.5), LINE_LIFT + Vector3(0, 40, -46), 0.2, Color(0.25, 0.22, 0.2))
	var use := HookUse.new()
	use.words = func(hands: Hands) -> String: return "E: fit the cog" if hands.cargo == cog and not finished else ""
	use.action = _fit_cog
	use.position = LINE_LIFT + Vector3(0, 0.7, 1.2)
	add_child(use)


func _fit_cog(hands: Hands) -> void:
	hands.give()
	finished = true
	cog.stuck = true
	cog.reparent(_line_cog)
	cog.moving().tween_property(cog, "transform", Transform3D.IDENTITY, 0.4)
	Effects.play(self, _line_cog.global_position, Effects.clang(), 0.6, 6.0)
	hud.title("The line lift runs", "Stage 1 ends here", 4.0)
