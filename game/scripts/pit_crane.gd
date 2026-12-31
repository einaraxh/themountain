extends Node3D
## The crane of the quarry. Gnorp works it from the cabin, as long as the blue wheel turns, and the
## dwarf hangs face down from the cable and takes hold of things himself. W and S run the hook out and
## in along the boom, A and D swing it, and it goes down for as long as the mouse is held. It only
## lowers into the pit: it never gets him up to a ledge. When he lets go of it, it goes back to the sheltered place
## where he hooks on.

const Works := preload("res://scripts/quarry_works.gd")
const MAST := Vector3(0, 36, -32)
const REACH := 32.0
const BOOM := 46.0
## How far in and out along the boom the hook goes.
const RUN := Vector2(15.0, 40.0)
## Of the middle of the dwarf. His boots stay well below the lower ledge.
const HIGHEST := 11.0
## Metres to the camera, and when he looks up.
const FAR := 21.0
const NEAR := 8.0
## Degrees either way from due south. The hook goes over the snake at 0.
const ARC := Vector2(-46.0, 52.0)

@export var swing_speed := 9.0
@export var run_speed := 9.0
@export var down_speed := 8.0
@export var up_speed := 7.0
@export var pull := 14.0

## For the camera, see camera_rig.gd.
var heading := 0.0
var view_distance := FAR
## Low, so that what lies under him can be seen above the words.
var view_height := -3.0

var quarry: Node3D
var angle := 0.0
var height := 0.0
## Metres from the mast.
var reach := REACH
var park := Vector2.ZERO
var rider: Player
var held: HookLoad

## Round, up and out, in metres a second.
var _speed := Vector3.ZERO
## Set when he has touched the controls: until then he stays down in the shelter.
var _started := false
## Seconds that he has steered it. After a few the keys are not shown any more.
var _known := 0.0
var _trolley: MeshInstance3D
var _ring := MeshInstance3D.new()
var _boom := Node3D.new()
var _cable: MeshInstance3D
var _harness := Node3D.new()
var _body := BoxShape3D.new()
var _snap := 0.0
## How far he leans over. Player straightens him up every tick, so it is set again for each picture.
var _tilt := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	const WOOD := Color(0.45, 0.32, 0.2)
	const BLUE := Color(0.25, 0.45, 0.8)
	const IRON := Color(0.33, 0.33, 0.36)
	Works.block(self, MAST + Vector3(0, 0.4, 0), Vector3(5, 0.8, 5), Color(0.42, 0.40, 0.38))
	Works.block(self, MAST + Vector3(0, 5.0, 0), Vector3(1.1, 10, 1.1), WOOD)
	_boom.position = Vector3(MAST.x, BOOM, MAST.z)
	add_child(_boom)
	# Two long timbers with rungs between them, and the trolley runs below.
	for x: float in [-0.42, 0.42]:
		for part in 3:
			var long := (RUN.y + 8.0) / 3.0
			Works.box(_boom, Vector3(x, 0, -7.5 + long * (part + 0.5)), Vector3(0.32, 0.6, long), WOOD)
	for i in 16:
		Works.box(_boom, Vector3(0, 0.12 * (i % 2), -6.0 + i * 3.0), Vector3(1.3, 0.24, 0.3), WOOD if i % 5 else BLUE)
	for z: float in [8.7, 24.7]:
		Works.box(_boom, Vector3(0, 0, z), Vector3(1.3, 0.75, 0.9), IRON)
	Works.box(_boom, Vector3(0, -1.2, -6), Vector3(2.2, 2.0, 2.2), Color(0.5, 0.49, 0.48))
	for z: float in [-6.6, -5.4]:
		Works.box(_boom, Vector3(0, -1.2, z), Vector3(2.3, 2.1, 0.2), IRON)
	Works.box(_boom, Vector3(0, 2, 0), Vector3(0.6, 4, 0.6), WOOD)
	Works.beam(_boom, Vector3(0, 4, 0), Vector3(0, 0.3, RUN.y), 0.15, IRON)
	Works.beam(_boom, Vector3(0, 4, 0), Vector3(0, 0.3, -6), 0.15, IRON)
	_trolley = Works.box(_boom, Vector3(0, -0.5, REACH), Vector3(0.9, 0.8, 0.9), BLUE)
	_cable = Works.cable(self)
	add_child(_harness)
	Works.box(_harness, Vector3(0, 0.62, 0), Vector3(0.9, 0.14, 0.14), BLUE)
	for x: float in [-0.4, 0.4]:
		Works.box(_harness, Vector3(x, 0.3, 0), Vector3(0.09, 0.7, 0.14), Color(0.3, 0.2, 0.14))
	_body.size = Vector3(0.7, 1.3, 0.7)
	# Where he, or what he holds, would come down.
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0
	torus.outer_radius = 1.2
	torus.rings = 20
	torus.ring_segments = 4
	_ring.mesh = torus
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.45, 0.75, 1.0)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = paint
	_ring.visible = false
	add_child(_ring)
	add_to_group(&"usable")
	_place()


func reset() -> void:
	release()
	angle = park.x
	height = park.y
	reach = REACH
	_speed = Vector3.ZERO
	_place()


static func on_arc(degrees: float, high: float, out := REACH) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(MAST.x + sin(a) * out, high, MAST.z + cos(a) * out)


func hook() -> Vector3:
	return on_arc(angle, height, reach)


func _process(_delta: float) -> void:
	if rider:
		rider.visual.rotation.x = _tilt
	_show_ring()


func _physics_process(delta: float) -> void:
	if rider == null and quarry.crane_runs():
		_go_back(delta)
	if rider and rider.hands.helm != self:
		if held:
			_drop()
		_stand_up(rider)
		rider = null


## Up over everything, round, and down again.
func _go_back(delta: float) -> void:
	if absf(angle - park.x) < 0.3 and absf(reach - REACH) < 0.1:
		angle = park.x
		reach = REACH
		height = move_toward(height, park.y, down_speed * delta)
	elif height < HIGHEST - 0.05:
		height = move_toward(height, HIGHEST, up_speed * delta)
	else:
		angle = move_toward(angle, park.x, rad_to_deg(swing_speed * delta / REACH))
		reach = move_toward(reach, REACH, run_speed * delta)
	_place()


# --- For Hands ------------------------------------------------------------------------------

func offer(hands: Hands) -> String:
	return "E: hook on to the crane" if rider == null and not hands.are_full() else ""


func use(hands: Hands) -> void:
	rider = hands.player
	hands.take_helm(self)
	_snap = 1.0
	_started = false
	Effects.play(quarry, hook(), Effects.click(), 0.6, 2.0)


func spot() -> Vector3:
	return hook()


func release() -> void:
	if held:
		_drop()
	if rider:
		var who := rider
		rider = null
		who.hands.stop_working()
		_stand_up(who)


func _stand_up(who: Player) -> void:
	_tilt = 0.0
	who.visual.rotation.x = 0.0


func helm_prompt() -> String:
	if held:
		if held == quarry.cog and quarry.over_lift(held.global_position):
			return "E: let go of the wheel"
		return "E: let go of the %s" % held.title() if _may_drop() else "Not here"
	var below := _load_below()
	if below:
		return "E: take hold of the %s" % below.title()
	if not _ground().is_empty():
		return "E: get off"
	if not quarry.crane_runs():
		return quarry.why_no_crane()
	if _known > 5.0:
		return ""
	return "W and S: out and in   A and D: sideways   Mouse: hold to go down"


## Called every tick by whoever hangs from it.
func steer(hands: Hands, delta: float) -> void:
	_snap = maxf(_snap - delta / 0.3, 0.0)
	if Input.is_action_just_pressed(&"grab") and _act():
		return
	var a := deg_to_rad(angle)
	var wish := Vector3.ZERO
	if quarry.crane_runs():
		# By the camera, so W is always away from it.
		var keys := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		var way := Vector3(keys.x, 0, keys.y).rotated(Vector3.UP, hands.player.camera_yaw)
		wish = Vector3(way.dot(Vector3(cos(a), 0, -sin(a))) * swing_speed, 0, way.dot(Vector3(sin(a), 0, cos(a))) * run_speed)
		var lowers := Input.is_action_pressed(&"fire")
		_known += delta if keys != Vector2.ZERO or lowers else 0.0
		_started = _started or lowers or keys != Vector2.ZERO
		if _started:
			wish.y = -down_speed if lowers else up_speed
	# Without power the brake takes hold.
	var rate := pull if quarry.crane_runs() else 30.0
	var flat := Vector2(_speed.x, _speed.z).move_toward(Vector2(wish.x, wish.z), rate * delta)
	_speed = Vector3(flat.x, move_toward(_speed.y, wish.y, 40.0 * delta), flat.y)
	_move(delta)
	_place()
	rider.global_position = rider.global_position.lerp(hook(), 1.0 if _snap <= 0.0 else 1.0 - exp(-14.0 * delta))
	rider.velocity = Vector3.ZERO
	rider.face(Vector3(sin(a), 0, cos(a)), delta, 4.0)
	# Face down, except with his boots near the ground.
	var lies := held != null or _load_below() != null or _ground().is_empty()
	_tilt = lerpf(_tilt, deg_to_rad(-78.0) if lies else 0.0, 1.0 - exp(-7.0 * delta))
	if held:
		held.global_transform = Transform3D(held.global_basis, held.global_position.lerp(_under_him(), 1.0 - exp(-14.0 * delta)))
	# Closer when he looks up, or the camera would be down among the rocks.
	view_distance = lerpf(FAR, NEAR, smoothstep(-0.25, 0.2, quarry.rig.pitch))
	heading = atan2(-sin(a), -cos(a))


func _under_him() -> Vector3:
	return hook() + Vector3.DOWN * (Player.HALF_HEIGHT + held.tall() + 0.05)


func _move(delta: float) -> void:
	var before := _is_free(angle, height, reach)
	var most := ARC.y if quarry.lift_is_down() else 36.0
	var next := clampf(angle + rad_to_deg(_speed.x * delta / reach), ARC.x, maxf(most, angle))
	if next == angle or not before or _is_free(next, height, reach):
		angle = next
	else:
		_speed.x = 0.0
	var out := clampf(reach + _speed.z * delta, RUN.x, RUN.y)
	if out == reach or not before or _is_free(angle, height, out):
		reach = out
	else:
		_speed.z = 0.0
	var up := minf(height + _speed.y * delta, HIGHEST)
	if up >= height or (before and _is_free(angle, up, reach)):
		height = up
		if height == HIGHEST:
			_speed.y = minf(_speed.y, 0.0)
	else:
		_speed.y = 0.0


func _is_free(at_angle: float, at_height: float, out: float) -> bool:
	var at := on_arc(at_angle, at_height, out)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _body
	query.transform.origin = at + Vector3.UP * 0.02
	query.collision_mask = 1 | Cargo.SOLID
	if rider:
		query.exclude = [rider.get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	return held == null or held.fits(at + _under_him() - hook() + Vector3.UP * 0.02)


func _place() -> void:
	_boom.rotation.y = deg_to_rad(angle)
	_trolley.position.z = reach
	_harness.position = hook()
	_harness.rotation.y = deg_to_rad(angle)
	Works.stretch(_cable, on_arc(angle, BOOM - 0.8, reach), hook() + Vector3.UP * 0.6, 0.1)


func _show_ring() -> void:
	_ring.visible = rider != null and _started
	if not _ring.visible:
		return
	var without: Array[RID] = [rider.get_rid()]
	if held:
		without.append(held.get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hook(), hook() + Vector3.DOWN * 40.0, 1 | Cargo.SOLID, without))
	if hit:
		_ring.global_position = hit.position + Vector3.UP * 0.12


## The ground close under his boots.
func _ground() -> Dictionary:
	if rider == null:
		return {}
	var ray := PhysicsRayQueryParameters3D.create(hook(), hook() + Vector3.DOWN * (Player.HALF_HEIGHT + 1.0), 1 | Cargo.SOLID, [rider.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return {} if hit.is_empty() or hit.collider is HookLoad or hit.normal.y < 0.7 else hit


func _load_below() -> HookLoad:
	for one: HookLoad in quarry.loads:
		var to := one.global_position - hook()
		if not one.stuck and Vector2(to.x, to.z).length() < 2.4 and to.y < 0.0 and -to.y - one.tall() - Player.HALF_HEIGHT < 1.6:
			return one
	return null


func _may_drop() -> bool:
	if held == quarry.vault.lid and quarry.over_snake(held.global_position):
		return false
	return held == quarry.cog or not quarry.over_lift(held.global_position)


## E. True if he is no longer on it.
func _act() -> bool:
	if held:
		if _may_drop():
			_drop()
		return false
	var below := _load_below()
	if below:
		quarry.took(below)
		if below.motion:
			below.motion.kill()
		below.be_solid(false)
		held = below
		# Room for it between him and the ground.
		height = maxf(height, below.global_position.y + below.tall() + Player.HALF_HEIGHT + 0.12)
		_speed = Vector3.ZERO
		Effects.play(quarry, hook(), Effects.bonk(), 0.6)
		return false
	var ground := _ground()
	if ground.is_empty():
		return false
	var who := rider
	release()
	who.global_position = ground.position + Vector3.UP * (Player.HALF_HEIGHT + 0.03)
	return true


## Straight down, or onto the snake.
func _drop() -> void:
	var one := held
	held = null
	if quarry.over_snake(one.global_position):
		quarry.drop_on_snake(one)
		return
	var hit := one.under(one.global_position, 100.0)
	var ground: Vector3 = hit.position if hit else one.global_position
	one.stuck = true
	var fall := one.moving()
	fall.tween_property(one, "global_position", ground + Vector3.UP * one.tall(), sqrt(maxf(one.global_position.y - one.tall() - ground.y, 0.02) / 10.0)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_callback(func() -> void:
		one.stuck = false
		one.be_solid(true)
		Effects.play(quarry, ground, Effects.rumble() if one.boulder else Effects.bonk(), 0.8, 4.0)
		Effects.burst(quarry, ground, Vector3.UP, 16, 4.0, 0.08, Color(0.6, 0.57, 0.52), 0.7)
		quarry.landed(one))
