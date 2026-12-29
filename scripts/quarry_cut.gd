extends "res://scripts/quarry_round.gd"
## The quarry with straight cut faces. Up on the bluff a line lift has no power, and its
## water wheel rolls down into the pit (quarry_base.gd builds that part). Boards and chains hold the
## funnel still until he takes the beam away up there. Then the wheel has to get onto the red lift
## with the crane, and a bolt has to turn the funnel to red, from a ledge. White floods the pit. Blue drains it and
## drives the crane (pit_crane.gd). Red drains it and raises the lift. In the middle lives the fire
## snake (fire_snake.gd): the wheel buys time, and only the boulder gets both the wheel and him out. The
## boulder sits in the wall beside a climb: he plants the dynamite, that lies where the elevator goes,
## while he hangs there.

const Works := preload("res://scripts/quarry_works.gd")
const Crane := preload("res://scripts/pit_crane.gd")
const Snake := preload("res://scripts/fire_snake.gd")
const Load := preload("res://scripts/pit_load.gd")
const Vault := preload("res://scripts/pit_vault.gd")

enum Water { MIDDLE, BLUE, RED }

const LEDGE := 12.0
const DECK_TRAVEL := 8.0
const FUNNEL := Vector3(4.5, 27, -25.5)
## Along the wall behind the funnel, towards the red wheel, and out from it. The wheels hang equally
## far from it on either side.
const ALONG := Vector3.RIGHT
const OUT := Vector3.BACK
const BLUE_WHEEL := Vector3(-3.3, 22.0, -26.8)
const RED_WHEEL := Vector3(12.3, 22.0, -26.8)
## Where the wooden channel ends that brings the stream over the edge, and how wide the gutters are.
const BRINK := Vector3(4.5, 35.55, -28.0)
const GUTTER := 2.0
const BUOY := Vector3(-20.06, LEDGE, 17.4)
const ELEVATOR := Vector3(21.3, LEDGE, 16.9)
## High over the floor: only the crane gets anything onto it.
const LIFT := Vector3(23.74, 8.0, -10.55)
const LIFT_TOP := 36.0
const PULLEYS := 31.0
const BOULDER := Vector3(-26.5, 28.6, -12.5)
## Into the rock, and how near he has to hang to plant the dynamite.
const INTO := Vector3(-0.25, 0, -0.97)
const ARM := 4.0
## Where the boulder comes down, rolls and stops: x and z.
const ROLL: Array[Vector2] = [Vector2(-18.6, -9.8), Vector2(-15.4, -6.4), Vector2(-14.03, -3.24)]
## Where the wheel jumps to from the snake's head: far from the lift, in the crane's reach.
const BOUNCE := -14.0
## Where the wheel lies at the bottom.
const COG := 22.0
## Degrees along the crane's arc where he hooks on, behind a wall.
const SHELTER := -40.0
const DYNAMITE_AT := Vector3(21.4, 20, 24.3)
const ROPE := Vector3(-25.0, 0, 5.0)
## No bolt reaches the funnel from lower down than this.
const BOW_FROM := 11.0
const BANKS: Array[Vector3] = [Vector3(0, 12, 26), Vector3(-24, 12, -6), Vector3(-27, 12, 4), Vector3(24.4, 12, -4), Vector3(27.4, 12, 5)]

@export var fill_time := 6.0
## Seconds from E to the blast.
@export var fuse := 7.0

var water := Water.MIDDLE
## How full the pit is, 0 to 1.
var full := 1.0
var charged := false
var loosened := false
var has_dynamite := false
## Boards and chains hold the funnel and both wheels.
var locked := true
var finished := false
var pit_crane := Crane.new()
var snake := Snake.new()
var vault := Vault.new()
var cog: HookLoad
var boulder: HookLoad
var loads: Array[HookLoad] = []
@export var lift_speed := 11.0

const PLANT := &"plant"

var _plant_hint := Hint.new()
var _bow: HookBow
var _sight := Crosshair.new()
var _pool := MeshInstance3D.new()
var _falls: Array[MeshInstance3D] = []
var _funnel := Node3D.new()
var _wheels: Array[Node3D] = []
var _buoy: AnimatableBody3D
var _elevator: AnimatableBody3D
var _cables: Array[MeshInstance3D] = []
var _lift: AnimatableBody3D
var _lift_cable: MeshInstance3D
## Its height. The body itself follows a moment later.
var _lifted := LIFT.y
var _seat := Node3D.new()
var _bundle := Node3D.new()
var _sticks: Node3D
var _burning: Tween


func _init() -> void:
	crane = Vector3(0, 36, -32)
	line_shown = false
	line_lift = Vector3(33, 36, -42)
	stops = [
		_stop_at(0, 38, 12, "The way in"),
		_stop_at(-24, -8, 12, "Lower ledge, west, under the first climb"),
		_stop_at(-31, 1, 20, "Upper ledge, west: up to the bluff, or on to the boulder"),
		_stop_at(-30, -8.5, 20, "Upper ledge, west: the climb beside the boulder"),
		_stop_at(19.5, -44, 36, "The base: water wheel and line lift"),
		_stop_at(3.4, -32.5, 36, "The rim: the crane's cabin, and the beam that holds the chains"),
		_stop_at(25.5, 20.5, 20, "Upper ledge, east, where the dynamite is"),
		_stop_at(24.5, -4, 12, "Lower ledge, east, over the red lift"),
		_stop_at(-21.8, -5.6, 2.9, "The bottom, where he hooks on to the crane"),
	]


static func _stop_at(x: float, z: float, height: float, title: String) -> Array:
	return [rad_to_deg(atan2(z, x)), Vector2(x, z).length(), height, title]


func _ready() -> void:
	super()
	# Only what he needs here.
	var hammer := player.hammer
	player.leave_tools()
	_bow = HookBow.new()
	player.learn(_bow)
	hammer.only_pitons = true
	player.learn(hammer)
	player.equip(player.tools.find(_bow))
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_sight)
	if not InputMap.has_action(PLANT):
		InputMap.add_action(PLANT)
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F
		InputMap.action_add_event(PLANT, key)
	layer.add_child(_plant_hint)
	_sight.set_anchors_preset(Control.PRESET_CENTER)
	_show_water()
	_move_decks()
	_build_puzzle()
	hud.say("The line lift up on the bluff has no power", 6.0)


func _process(delta: float) -> void:
	super(delta)
	_sight.visible = not _outside and _bow != null and _bow.equipped and _bow.can_aim()
	if _sight.visible:
		_sight.show_state(_bow.rounds > 0)
	_plant_hint.follow({} if _outside else _what_to_plant(), rig.camera, delta)


func _physics_process(delta: float) -> void:
	_run_water(delta)
	_run_lift(delta)
	super(delta)
	if Input.is_action_just_pressed(PLANT) and _can_plant():
		_light()
	if not (_outside or _busy or player.state == Player.State.FLY):
		_watch_water()


# --- Water --------------------------------------------------------------------------------------

## What the funnel is turned to. Between blue and red the pit stays dry.
func turn_funnel(to: Water) -> void:
	if locked:
		Effects.play(self, FUNNEL, Effects.clang(), 0.8, 8.0)
		hud.say("Nailed shut. The chains go up to the bluff", 3.0)
		return
	if to == water:
		return
	water = to
	Effects.play(self, FUNNEL, Effects.rumble(), 1.0, 10.0)
	_show_water()
	hud.say(["The pit fills", "Blue: the crane has power", "Red: the lift goes up"][to], 2.5)


func level() -> float:
	return smoothstep(0.0, 1.0, full) * WATER


func _run_water(delta: float) -> void:
	full = move_toward(full, 1.0 if water == Water.MIDDLE else 0.0, delta / fill_time)
	_pool.position.y = level()
	_pool.visible = full > 0.0
	_funnel.rotation.z = lerp_angle(_funnel.rotation.z, [0.0, 0.5, -0.5][water], 1.0 - exp(-5.0 * delta))
	_wheels[0].rotate_object_local(Vector3.UP, delta * 1.4 if water == Water.BLUE else 0.0)
	_wheels[1].rotate_object_local(Vector3.UP, -delta * 1.4 if water == Water.RED else 0.0)
	_float_wheel()
	_move_decks()


## Of wood, so it lies on the water, and goes down with it.
func _float_wheel() -> void:
	if wheel_is_down and cog.place == "" and pit_crane.held != cog and full > 0.0:
		cog.position.y = maxf(_floor_at(cog.position) + cog.tall() + 0.1, level() - 0.1 + sin(Time.get_ticks_msec() * 0.0015) * 0.12)


func _move_decks() -> void:
	var down := (1.0 - smoothstep(0.0, 1.0, full)) * DECK_TRAVEL
	_buoy.position.y = LEDGE - down
	_elevator.position.y = LEDGE + down
	for i in 2:
		var top: Vector3 = [BUOY, ELEVATOR][i]
		Works.stretch(_cables[i], Vector3(top.x, PULLEYS, top.z), Vector3(top.x, LEDGE + [-down, down][i], top.z), 0.12)


## The water carries him up to a ledge.
func _watch_water() -> void:
	if full < 0.03 or player.global_position.y - Player.HALF_HEIGHT > level() - 0.9 or _is_on(_buoy):
		return
	pit_crane.release()
	player.hands.empty()
	hud.say("The water carries you up to the ledge", 3.0)
	_put_back(func() -> void: player.place(Transform3D(Basis.IDENTITY, _nearest_bank() + Vector3.UP * 0.8)))


func _nearest_bank() -> Vector3:
	var best := BANKS[0]
	for one in BANKS:
		if one.distance_to(player.global_position) < best.distance_to(player.global_position):
			best = one
	return best


func _is_on(deck: Node3D) -> bool:
	var off := player.global_position - deck.global_position
	return Vector2(off.x, off.z).length() < 4.0 and off.y > 0.0 and off.y < 3.0


func _show_water() -> void:
	for old in _falls:
		old.queue_free()
	_falls.assign([Works.fall(self, BRINK + Vector3(0, 0.25, 0.1), FUNNEL + Vector3(0, 0.8, 0), 2.3)])
	if water == Water.MIDDLE:
		_falls.append(Works.fall(self, FUNNEL + Vector3(0, -0.6, 0.3), Vector3(FUNNEL.x, 0.2, FUNNEL.z + 2.0), 2.4))
		return
	# Off the wheel into the gutter, and through that into the clan's old drain.
	var i := 0 if water == Water.BLUE else 1
	var away: float = [-1.0, 1.0][i]
	var wheel: Vector3 = [BLUE_WHEEL, RED_WHEEL][i]
	_falls.append(Works.fall(self, _flume(i) + Vector3(0, 0.1, 0), wheel + Vector3(-1.0 * away, 2.2, 0.1), 1.1))
	_falls.append(Works.fall(self, wheel + Vector3(1.9 * away, -1.0, 0.1), wheel + Vector3(2.2 * away, -3.3, 0.1), 1.2))
	var way := _gutter(i)
	_falls.append(Works.run(self, way[0] + Vector3.UP * 0.3, way[1] + Vector3.UP * 0.3, GUTTER))


## Where the channel to a wheel ends.
func _flume(which: int) -> Vector3:
	return [BLUE_WHEEL + Vector3(1.4, 3.4, 0.6), RED_WHEEL + Vector3(-1.4, 3.4, 0.6)][which]


## The floor of the gutter under a wheel: from its inner end to the drain in the side wall.
func _gutter(which: int) -> Array[Vector3]:
	if which == 0:
		return [BLUE_WHEEL + Vector3(2.6, -3.5, 0.1), Vector3(-8.5, 18.0, -29.0)]
	return [RED_WHEEL + Vector3(-2.6, -3.5, 0.1), Vector3(17.6, 18.0, -29.0)]


func _build_water() -> void:
	_pool.mesh = Works.pool(Vector2(62, 60))
	_pool.material_override = Works.water()
	_pool.set_meta(&"no_look", true)
	add_child(_pool)
	_funnel.transform = Transform3D(Basis(ALONG, Vector3.UP, OUT), FUNNEL)
	add_child(_funnel)
	for x: float in [-1.5, 1.5]:
		Works.box(_funnel, Vector3(x, 0.4, 0), Vector3(0.3, 1.7, 2.6), WOOD)
	Works.box(_funnel, Vector3(0, -0.4, 0), Vector3(3.2, 0.3, 2.6), WOOD)
	Works.beam(self, FUNNEL + Vector3.DOWN * 0.7, FUNNEL - OUT * 3.5 + Vector3.DOWN * 1.5, 0.5, WOOD)
	# A paddle for each place it can stand in.
	for one: Array in [[-ALONG * 4.0 + Vector3.UP * 2.2, BLUE, Water.BLUE], [ALONG * 4.0 + Vector3.UP * 2.2, RED, Water.RED], [Vector3.DOWN * 3.4, Color(0.9, 0.88, 0.8), Water.MIDDLE]]:
		var spot: Vector3 = FUNNEL + one[0] + OUT * 1.6
		Works.beam(self, FUNNEL + Vector3.DOWN * 0.6 + OUT * 1.2, spot - OUT * 0.2, 0.22, WOOD)
		Works.target(self, spot, 1.2, one[1])
		var to: Water = one[2]
		HookTarget.make(self, spot + OUT * 0.2, func(_who: Player) -> bool: return water != to and _is_high(), turn_funnel.bind(to))
	for i in 2:
		var color: Color = [BLUE, RED][i]
		Works.flume(self, FUNNEL + ALONG * [-1.8, 1.8][i] + Vector3.DOWN * 0.4, _flume(i) + Vector3.DOWN * 0.25, 1.0, color, false)
		var way := _gutter(i)
		Works.flume(self, way[0], way[1], GUTTER, color, false)
		var along := (way[1] - way[0]).normalized()
		var back := Vector3(along.x, 0, along.z).normalized()
		Works.box(self, way[0] + Vector3.UP * 0.2, Vector3(0.14, 0.7, GUTTER + 0.2), WOOD)
		Works.drain(self, Transform3D(Basis(Vector3.UP.cross(-back), Vector3.UP, -back), way[1] + back * 0.4))
		for t: float in [0.12, 0.55]:
			var under := way[0].lerp(way[1], t) + Vector3.DOWN * 0.3
			Works.beam(self, under + Vector3.BACK * 1.2, Vector3(under.x, under.y, -30.6), 0.3, WOOD)
			Works.beam(self, under + Vector3.BACK * 0.9, Vector3(under.x, under.y - 2.6, -30.4), 0.24, WOOD)
		var wheel := Node3D.new()
		var out := OUT
		wheel.transform = Transform3D(Basis(out.cross(Vector3.UP), out, Vector3.UP).orthonormalized(), [BLUE_WHEEL, RED_WHEEL][i])
		add_child(wheel)
		Works.cog(wheel, 2.5, 1.0, color)
		_wheels.append(wheel)
	# What the wheels drive: blue the crane right above it, red the freight lift beside it.
	Works.shaft(self, [BLUE_WHEEL + Vector3(0, 0, -1.2), BLUE_WHEEL + Vector3(0, 0, -2.0), Vector3(-3.3, 36.6, -28.8), crane + Vector3(-1.0, 0.9, 1.0)] as Array[Vector3], BLUE)
	Works.shaft(self, [RED_WHEEL + Vector3(0, 0, -1.2), RED_WHEEL + Vector3(0, 0, -2.0), Vector3(12.3, 41.5, -28.8), Vector3(24.6, 41.5, -14.2), Vector3(25.6, 41.5, -12.6)] as Array[Vector3], RED)
	# The channel over the edge.
	Works.flume(self, BRINK + Vector3(0, 0.1, -6.5), BRINK, 2.8)


# --- Decks ----------------------------------------------------------------------------------------

func _build_decks() -> void:
	_buoy = _deck(BUOY, Vector2(0.731, 0.682), WOOD)
	for x: float in [-2.2, 2.2]:
		Works.drum(_buoy, Vector3(x, -1.1, 0), 0.9, 1.0, Color(0.8, 0.5, 0.2), 10)
	_elevator = _deck(ELEVATOR, Vector2(0.634, -0.773), WOOD)
	for one in [BUOY, ELEVATOR]:
		var wheel := Vector3(one.x, PULLEYS, one.z)
		Works.beam(self, wheel, wheel + Vector3(one.x, 0, one.z).normalized() * 7.5, 0.5, WOOD)
		_cables.append(Works.cable(self))
	Works.beam(self, Vector3(BUOY.x, PULLEYS, BUOY.z), Vector3(ELEVATOR.x, PULLEYS, ELEVATOR.z), 0.12, IRON)
	_lift = Works.deck(self, LIFT, Vector2(4.2, 4.2), RED)
	for z: float in [-2.3, 2.3]:
		Works.beam(self, Vector3(LIFT.x + 2.4, 3, LIFT.z + z), Vector3(LIFT.x + 2.4, 41.5, LIFT.z + z), 0.35, IRON)
	Works.beam(self, Vector3(LIFT.x + 2.4, 41.5, LIFT.z - 2.6), Vector3(LIFT.x + 2.4, 41.5, LIFT.z + 2.6), 0.5, RED)
	Works.beam(self, Vector3(LIFT.x, 41.5, LIFT.z), Vector3(LIFT.x + 2.4, 41.5, LIFT.z), 0.3, IRON)
	_lift_cable = Works.cable(self)


## Its long side goes `along` the ledge.
func _deck(where: Vector3, along: Vector2, color: Color) -> AnimatableBody3D:
	# Turned by what it hangs in: a body that is moved by its position forgets a turn of its own.
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(Vector3(along.x, 0, along.y), Vector3.UP, Vector3(-along.y, 0, along.x)), Vector3(where.x, 0, where.z))
	add_child(holder)
	return Works.deck(holder, Vector3.UP * where.y, Vector2(7.2, 4.0), color)


# --- The red lift --------------------------------------------------------------------------------

## Red raises it at once. Empty, it comes down again when red stops.
func _run_lift(delta: float) -> void:
	var before := _lifted
	if not _rolls_off:
		_lifted = move_toward(_lifted, LIFT_TOP if water == Water.RED else LIFT.y, lift_speed * delta)
	_lift.position.y = _lifted
	Works.stretch(_lift_cable, Vector3(LIFT.x, 41.5, LIFT.z), Vector3(LIFT.x, _lifted, LIFT.z), 0.12)
	if cog.place == "lift":
		cog.global_position = Vector3(cog.global_position.x, _lifted + cog.tall(), cog.global_position.z)
		cog.stuck = _lifted > LIFT.y + 0.05
		if _lifted == LIFT_TOP:
			_roll_off()
	if floorf(before / 3.0) != floorf(_lifted / 3.0):
		Effects.play(self, _lift.position, Effects.clack(), 0.6, 4.0)


var _rolls_off := false


## Up on the bluff it goes off the lift by itself, to where he can take hold of it.
func _roll_off() -> void:
	_rolls_off = true
	cog.place = "top"
	Effects.play(self, cog.global_position, Effects.clang(), 0.6, 8.0)
	hud.say("The wheel is up on the bluff", 4.0)
	var off := cog.moving()
	off.tween_property(cog, "global_position", Vector3(29.0, LIFT_TOP + cog.tall() + 0.05, LIFT.z), 0.8)
	off.tween_callback(func() -> void:
		cog.stuck = false
		_rolls_off = false
		_thud(cog.global_position))


func lift_is_down() -> bool:
	return _lifted < LIFT.y + 0.05


func over_lift(p: Vector3) -> bool:
	return maxf(absf(p.x - LIFT.x), absf(p.z - LIFT.z)) < 2.4


# --- The crane, the snake and the loads -------------------------------------------------------------

## The turning one is pit_crane.gd. Gnorp works it from a cabin up on the mast, too high for his
## father, who throws him up there.
func _build_crane() -> void:
	var floor_at := crane + Vector3(0, 4.7, 2.0)
	Works.block(self, floor_at, Vector3(3.2, 0.3, 3.0), WOOD)
	Works.block(self, floor_at + Vector3(0, 2.9, 0), Vector3(3.6, 0.25, 3.4), BLUE)
	Works.block(self, floor_at + Vector3(0, 0.55, 1.4), Vector3(3.2, 0.8, 0.2), WOOD)
	for x: float in [-1.5, 1.5]:
		Works.block(self, floor_at + Vector3(x, 0.55, 0), Vector3(0.2, 0.8, 3.0), WOOD)
		for z: float in [-1.4, 1.4]:
			Works.box(self, floor_at + Vector3(x, 1.5, z), Vector3(0.2, 2.8, 0.2), WOOD)
		Works.beam(self, floor_at + Vector3(x, -0.1, 1.2), crane + Vector3(x * 0.3, 2.0, 0.4), 0.25, WOOD)
	Works.box(self, floor_at + Vector3(0, 0.5, 0), Vector3(1.0, 0.8, 0.9), WOOD.darkened(0.2))
	for x: float in [-0.5, 0.5]:
		Works.beam(self, floor_at + Vector3(x, 0.6, 1.0), floor_at + Vector3(x * 1.2, 1.5, 0.8), 0.1, IRON)
	_seat.position = floor_at + Vector3(0, 0.9, 0)
	_seat.rotation.y = PI
	add_child(_seat)
	Handle.make(self, crane + Vector3(3.6, 0.6, 1.2), _offer_seat, _use_seat)
	preload("res://scripts/boy_target.gd").make(_seat, Vector3.UP * Son.SIT, func() -> String: return "throw him up into the cabin", func(boy: Son) -> void:
		boy.perch(_seat)
		hud.say("Gnorp has the levers", 2.5), 1.5)


## The snake is here instead.
func _build_plant() -> void:
	pass


func _look_at_him() -> void:
	in_sight = snake.is_awake()


func _build_puzzle() -> void:
	var where := Crane.on_arc(COG, 0.0)
	where.y = _floor_at(where) + Load.THICK + 0.1
	cog = _load(false, where)
	_hang_wheel()
	boulder = _load(true, BOULDER)
	boulder.stuck = true
	loads.assign([cog, boulder])
	pit_crane.quarry = self
	var hooks_on := Crane.on_arc(SHELTER, 0.0)
	pit_crane.park = Vector2(SHELTER, _floor_at(hooks_on) + Player.HALF_HEIGHT + 0.35)
	pit_crane.angle = pit_crane.park.x
	pit_crane.height = pit_crane.park.y
	add_child(pit_crane)
	snake.quarry = self
	add_child(snake)
	vault.quarry = self
	add_child(vault)
	# The shelter: a slab between the snake and the place where he hooks on. And one on each ledge.
	_slab(Vector3(-17.7, _floor_at(Vector3(-17.7, 0, -6.4)), -6.4), Vector3(5.4, 4.4, 1.0))
	for spot: Vector3 in [Vector3(-22.7, 12, -6.5), Vector3(-25.7, 12, 7.6), Vector3(7.0, 12, 23.7), Vector3(26.3, 12, 2.2), Vector3(19.6, 20, 22.7), Vector3(-26.8, 20, -4.0)]:
		_slab(spot, Vector3(2.2, 2.0, 0.8))
	_hang_rope()


func _load(is_boulder: bool, where: Vector3) -> HookLoad:
	var one: HookLoad = Load.new()
	one.boulder = is_boulder
	one.quarry = self
	one.home = where
	one.position = where
	add_child(one)
	return one


func _floor_at(p: Vector3) -> float:
	return land.surface(p.x, p.z)


## Broad side to the snake.
func _slab(foot: Vector3, size: Vector3) -> void:
	Works.block(self, foot + Vector3.UP * (size.y / 2.0 - 0.3), size + Vector3.UP * 0.6, ROCK).rotation.y = atan2(foot.x, foot.z)


## An old rope from the bottom up to the western ledge. The quarrymen left it.
func _hang_rope() -> void:
	# The rock needs a moment before rays can find it.
	for i in 6:
		await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var ring := func(height: float) -> Vector3:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(ROPE.x + 2.0, height, ROPE.z), Vector3(ROPE.x - 2.0, height, ROPE.z), 1))
		return hit.position if hit else Vector3(ROPE.x, height, ROPE.z)
	var foot := _floor_at(Vector3(ROPE.x + 0.6, 0, ROPE.z))
	var line := RopeBase.place(self, AnchorPost.place_at(ring.call(foot + 1.0) + Vector3.RIGHT * AnchorPost.FROM_ROCK, Vector3.RIGHT, false))
	await get_tree().physics_frame
	for height: float in [foot + 4.6, foot + 7.4]:
		line.add_nail(ring.call(height), Vector3.RIGHT)
	line.add_anchor(AnchorPost.place_at(Vector3((ring.call(LEDGE - 0.6) as Vector3).x + AnchorPost.FROM_ROCK, LEDGE - AnchorPost.BELOW_EDGE, ROPE.z), Vector3.RIGHT, true))


func _is_high() -> bool:
	return player.global_position.y - Player.HALF_HEIGHT > BOW_FROM


func crane_runs() -> bool:
	return water == Water.BLUE and full < 0.05 and player.son.state == Son.State.PERCHED


func why_no_crane() -> String:
	return "Nobody in the cabin up on the bluff" if player.son.state != Son.State.PERCHED else "No power. Blue drives the crane"


func _offer_seat(hands: Hands) -> String:
	match hands.player.son.state:
		Son.State.CARRIED: return "E: throw Gnorp up into the cabin"
		Son.State.PERCHED: return "E: call Gnorp down" if not _in_flight else ""
	return ""


var _in_flight := false


func _use_seat(hands: Hands) -> void:
	var boy := hands.player.son
	if boy.state == Son.State.PERCHED:
		boy.leave_perch()
		return
	if boy.state != Son.State.CARRIED:
		return
	var from := boy.global_position
	boy._leave_father()
	boy._go(Son.State.PERCHED)
	boy.reparent(_seat)
	_in_flight = true
	Effects.play(self, from, Effects.whee(), 1.0)
	var to := _seat.global_position + Vector3.UP * Son.SIT
	# In from the front, over the rail, with a somersault.
	var over := to + Vector3(1.0, 3.2, 3.6)
	var flight := create_tween()
	flight.tween_method(func(t: float) -> void:
		boy.global_position = from.lerp(over, t).lerp(over.lerp(to, t), t)
		boy.global_basis = _seat.global_basis * Basis(Vector3.RIGHT, -TAU * 2.0 * t), 0.0, 1.0, 1.0)
	flight.tween_callback(func() -> void:
		_in_flight = false
		boy.transform = Transform3D(Basis.IDENTITY, Vector3.UP * Son.SIT)
		Effects.play(self, to, Effects.bonk(), 1.2)
		hud.say("Gnorp has the levers", 2.5))


func took(one: HookLoad) -> void:
	one.place = ""


## The base on the bluff has it.
func _hang_wheel() -> void:
	pass


## Whether it lies in the pit, or has done so.
var wheel_is_down := false


## It lies still on the ground now.
func landed(one: HookLoad) -> void:
	one.place = "top" if one == cog and one.global_position.y > 35.0 else ""
	if one == cog and over_lift(one.global_position) and absf(one.global_position.y - one.tall() - _lifted) < 1.0:
		one.place = "lift"
		hud.say("The wheel is on the lift. Now red, from a ledge", 3.5)


func over_snake(p: Vector3) -> bool:
	return Vector2(p.x, p.z).length() < 3.4


## The wheel knocks it out and jumps away. The boulder shoves it down its hole and stays there.
func drop_on_snake(one: HookLoad) -> void:
	one.stuck = true
	var fall := one.moving()
	if one == boulder:
		fall.tween_property(one, "global_position", snake.top(), 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fall.tween_callback(snake.shove_in)
		fall.tween_property(one, "global_position", Vector3(0, HookLoad.TALL[true] * 0.75, 0), 0.25)
		fall.tween_callback(func() -> void:
			one.place = "hole"
			one.be_solid(true)
			_thud(one.global_position)
			hud.say("The snake is shut in", 3.0))
		return
	var goal := Crane.on_arc(BOUNCE, 0.0)
	goal.y = _floor_at(goal) + one.tall() + 0.05
	var top := snake.top() if not snake.shut else Vector3(0, 3.0, 0)
	fall.tween_property(one, "global_position", top, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_callback(func() -> void:
		Effects.play(self, one.global_position, Effects.clang(), 0.7, 8.0)
		if snake.up > 0.5 and not snake.shut:
			snake.knock_out()
			hud.say("Out cold, but not for long", 2.5))
	fall.tween_method(func(t: float) -> void: one.global_position = top.lerp(goal, t) + Vector3.UP * 4.0 * 3.0 * t * (1.0 - t), 0.0, 1.0, 1.0)
	fall.tween_callback(func() -> void:
		one.stuck = false
		one.be_solid(true)
		_thud(one.global_position))


func _thud(where: Vector3) -> void:
	Effects.play(self, where, Effects.rumble(), 0.8, 8.0)
	Effects.dust(self, where + Vector3.DOWN, Vector3.UP, 7.0, ROCK.lightened(0.3))


# --- Killed -----------------------------------------------------------------------------------------

## His ropes stay, and Gnorp if he is at the crane.
func _on_died() -> void:
	_put_back(reset_puzzle)


func reset_puzzle() -> void:
	pit_crane.reset()
	player.hands.empty()
	player.unhook()
	snake.reset()
	if _burning:
		_burning.kill()
	if _sticks:
		_sticks.queue_free()
		_sticks = null
	charged = false
	loosened = false
	has_dynamite = false
	_bundle.show()
	if wheel_is_down and cog.place != "top" and not finished:
		cog.go_home()
	boulder.go_home()
	boulder.stuck = true
	water = Water.MIDDLE
	full = 1.0
	_lifted = LIFT.y
	_show_water()
	_move_decks()
	player.health = player.max_health
	player.place(Transform3D(Basis(Vector3.UP, deg_to_rad(start_turn)), Vector3(0, 12.8, 30)))
	player.state = Player.State.AIR
	rig.snap_behind()
	hud.say("Burnt. The quarry is as it was", 4.0)


# --- The boulder ----------------------------------------------------------------------------------

func _build_loads() -> void:
	# The hole it leaves in the wall.
	var hollow := SphereMesh.new()
	hollow.radius = HookLoad.RADIUS * 1.2
	hollow.height = HookLoad.RADIUS * 2.4
	hollow.radial_segments = 9
	hollow.rings = 4
	var hole := HookWorks._put(self, hollow, BOULDER - INTO * 0.35, Color(0.13, 0.12, 0.12))
	hole.basis = Basis(INTO.cross(Vector3.UP), Vector3.UP, -INTO) * Basis.from_scale(Vector3(1, 1, 0.3))
	# The dynamite, where the elevator goes.
	Works.block(self, DYNAMITE_AT + Vector3.UP * 0.4, Vector3(1.6, 0.8, 1.1), WOOD)
	_bundle.position = DYNAMITE_AT + Vector3.UP * 1.4
	add_child(_bundle)
	for x: float in [-0.35, 0.0, 0.35]:
		Works.drum(_bundle, Vector3(x, 0, 0), 0.17, 1.2, RED, 8)
	Works.box(_bundle, Vector3(0, 0, 0), Vector3(1.1, 0.16, 0.4), IRON)
	Handle.make(self, _bundle.position + Vector3.DOWN * 0.6, func(_hands: Hands) -> String: return "" if has_dynamite else "E: take the dynamite", func(_hands: Hands) -> void:
		has_dynamite = true
		_bundle.hide()
		Effects.play(self, DYNAMITE_AT, Effects.click(), 0.8, 4.0)
		hud.say("Dynamite. The boulder in the west wall could do with some", 3.5))


## In the crack between the boulder and the climb.
func _charge_spot() -> Vector3:
	return BOULDER + Vector3(-1.45, -0.3, 0.75)


func _can_plant() -> bool:
	return has_dynamite and not charged and _hangs_by_it()


func _hangs_by_it() -> bool:
	return player.is_on_wall_side() and player.global_position.distance_to(_charge_spot()) < ARM


## Over the boulder, for as long as he hangs beside it.
func _what_to_plant() -> Dictionary:
	if charged or not _hangs_by_it():
		return {}
	return {"at": _charge_spot() + Vector3.UP * 0.8, "key": PLANT if has_dynamite else &"", "text": "plant the dynamite" if has_dynamite else "It would take dynamite to get this out"}


func _light() -> void:
	charged = true
	var sticks := Node3D.new()
	_sticks = sticks
	sticks.position = _charge_spot()
	add_child(sticks)
	for x: float in [-0.2, 0.0, 0.2]:
		Works.drum(sticks, Vector3(x, 0, 0), 0.1, 0.7, RED, 8)
	Works.box(sticks, Vector3.ZERO, Vector3(0.7, 0.1, 0.26), IRON)
	hud.say("Climb away from it!", 2.5)
	var burning := create_tween()
	_burning = burning
	for i in 24:
		burning.tween_callback(func() -> void:
			Effects.play(self, sticks.position, Effects.click(), 1.4, 4.0)
			Effects.burst(self, sticks.position + Vector3.UP * 0.5, Vector3.UP, 5, 2.0, 0.03, Color(1.0, 0.75, 0.3), 0.3))
		burning.tween_interval(fuse / 24.0)
	burning.tween_callback(func() -> void:
		sticks.queue_free()
		_sticks = null
		_blast())


func _blast() -> void:
	var out := Vector3(0.7, 0.3, 0.65)
	Effects.play(self, BOULDER, Effects.boom(), 0.7, 12.0)
	Effects.flash(self, BOULDER + out * 2.5, Color(1.0, 0.7, 0.35), 8.0)
	Effects.burst(self, BOULDER, out, 40, 11.0, 0.16, ROCK, 1.6)
	for i in 3:
		Effects.dust(self, BOULDER + out * (i + 1.0), out, 7.0, ROCK.lightened(0.3))
	loosened = true
	if player.is_on_wall_side() and player.global_position.distance_to(BOULDER) < 5.0:
		hud.say("Too close", 2.0)
		player.knock_loose(Vector3(-2.0, 1.5, 5.0))
	var way: Array[Vector3] = []
	for spot in ROLL:
		way.append(Vector3(spot.x, land.surface(spot.x, spot.y) + HookLoad.RADIUS, spot.y))
	var fall := boulder.moving()
	var time := sqrt(2.0 * (BOULDER.y - way[0].y) / 14.0)
	# Out at an even speed, and down faster and faster.
	fall.tween_property(boulder, "position:x", way[0].x, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fall.parallel().tween_property(boulder, "position:z", way[0].z, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fall.parallel().tween_property(boulder, "position:y", way[0].y, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(boulder, "rotation:x", 1.5, time)
	fall.tween_callback(func() -> void:
		Effects.play(self, way[0], Effects.rumble(), 0.8, 12.0)
		Effects.dust(self, way[0] + Vector3.DOWN, Vector3.UP, 8.0, ROCK.lightened(0.3)))
	fall.tween_property(boulder, "position", way[1], 0.9)
	fall.parallel().tween_property(boulder, "rotation:x", 5.5, 0.9)
	fall.tween_property(boulder, "position", way[2], 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.parallel().tween_property(boulder, "rotation:x", 8.3, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_callback(func() -> void: boulder.stuck = false)


## Seen from outside, with the names: the way of the boulder and of the hook.
func _build_guides() -> void:
	var last := BOULDER
	for spot in ROLL:
		var next := Vector3(spot.x, land.surface(spot.x, spot.y) + 1.0, spot.y)
		_dots(last, next, Color(1.0, 0.75, 0.2))
		last = next
	last = Vector3.INF
	for k in 30:
		var spot := crane + Basis(Vector3.UP, deg_to_rad(-40.0 + 3.0 * k)) * Vector3(0, 0, 32.0)
		spot.y = Crane.HIGHEST
		if last != Vector3.INF:
			_dots(last, spot, Color(0.4, 0.75, 1.0))
		last = spot
