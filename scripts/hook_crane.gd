class_name HookCrane
extends Node3D
## The crane on the bluff. Gnorp works it and the dwarf hangs from the cable as its hook: the player
## steers with WASD from far out. The boom has one length, so everything the crane is for lies on
## the same arc. A brake holds it where it is when the power goes.

signal called_boy

const REACH := 48.0
## Of the middle of the dwarf.
const HIGHEST := 35.0
const BOOM := 74.0
## Metres to the camera, and when he looks up.
const FAR := 26.0
const NEAR := 7.0
## The arc, in degrees from east by south.
const ARC := Vector2(17.0, 163.0)

@export var swing_speed := 9.0
@export var hoist_speed := 6.0
@export var pull := 7.0

## For the camera, see camera_rig.gd.
var heading := 0.0
var view_distance := FAR
var view_height := 2.0

var quarry: Node3D
var angle := 160.0
var height := 0.0
var park := Vector2.ZERO
var rider: Player
var held: HookLoad

var _speed := Vector2.ZERO
## Which way D goes: 1 is towards larger angles.
var _right := 1.0
var _boom := Node3D.new()
var _cable: MeshInstance3D
var _harness := Node3D.new()
var _body := BoxShape3D.new()
var _snap := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	const WOOD := Color(0.52, 0.36, 0.23)
	const BLUE := Color(0.24, 0.45, 0.78)
	HookWorks.block(self, Vector3(0, 64.6, 0), Vector3(4.4, 1.2, 4.4), Color(0.45, 0.44, 0.43))
	HookWorks.box(self, Vector3(0, 69.5, 0), Vector3(1.6, 9.0, 1.6), WOOD)
	HookWorks.drum(self, Vector3(0, 72.5, 0), 1.6, 1.2, BLUE)
	_boom.position.y = BOOM
	add_child(_boom)
	HookWorks.box(_boom, Vector3(REACH / 2.0 - 4.0, 0, 0), Vector3(REACH + 8.0, 1.0, 1.0), WOOD)
	HookWorks.box(_boom, Vector3(-7, -1, 0), Vector3(3.5, 3.0, 3.0), Color(0.4, 0.4, 0.42))
	HookWorks.beam(_boom, Vector3(0, 6, 0), Vector3(REACH, 0.5, 0), 0.25, WOOD)
	HookWorks.beam(_boom, Vector3(0, 6, 0), Vector3(-7, 0.5, 0), 0.25, WOOD)
	HookWorks.box(_boom, Vector3(0, 3, 0), Vector3(0.9, 6, 0.9), WOOD)
	HookWorks.box(_boom, Vector3(REACH, -0.6, 0), Vector3(1.2, 1.0, 1.2), BLUE)
	_cable = HookWorks.box(self, Vector3.ZERO, Vector3.ONE, Color(0.25, 0.22, 0.2))
	add_child(_harness)
	HookWorks.box(_harness, Vector3(0, 1.0, 0), Vector3(1.0, 0.16, 0.16), BLUE)
	for x: float in [-0.42, 0.42]:
		HookWorks.box(_harness, Vector3(x, 0.45, 0), Vector3(0.1, 1.1, 0.16), Color(0.3, 0.2, 0.14))
	HookWorks.box(_harness, Vector3(0, -0.08, 0), Vector3(0.94, 0.12, 0.4), Color(0.3, 0.2, 0.14))
	_body.size = Vector3(0.7, 1.3, 0.7)
	add_to_group(&"usable")
	_place()


func reset() -> void:
	release()
	angle = park.x
	height = park.y
	_speed = Vector2.ZERO
	_place()


static func on_arc(degrees: float, high: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(cos(a) * REACH, high, sin(a) * REACH)


func hook() -> Vector3:
	return on_arc(angle, height)


# --- For Hands ------------------------------------------------------------------------------

func offer(hands: Hands) -> String:
	return "E: hang from the crane" if rider == null and not hands.are_full() else ""


func use(hands: Hands) -> void:
	rider = hands.player
	hands.take_helm(self)
	rider.show_tool(true) # He can shoot from here.
	_snap = 1.0
	Effects.play(quarry, hook(), Effects.click(), 0.6, 2.0)


func spot() -> Vector3:
	return hook()


## Hands it back, wherever he is.
func release() -> void:
	if held:
		_drop()
	if rider:
		var who := rider
		rider = null
		who.hands.stop_working()


func helm_prompt() -> String:
	if held:
		return "E: let go of the %s" % held.title() if _may_drop() else "Not here"
	var below := _load_below()
	if below:
		return "E: take hold of the %s" % below.title() if below.boulder or below.mended else "The cog lacks a tooth. Mend it on foot"
	if not _ground().is_empty():
		return "E: get off"
	if not quarry.crane_runs():
		return quarry.why_no_crane()
	return ""


## Called every tick by whoever hangs from it.
func steer(hands: Hands, delta: float) -> void:
	_snap = maxf(_snap - delta / 0.3, 0.0)
	if Input.is_action_just_pressed(&"grab") and _act():
		return
	var wish := Vector2.ZERO
	if quarry.crane_runs():
		wish = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
	var a := deg_to_rad(angle)
	var tangent := Vector3(-sin(a), 0, cos(a))
	var seen := tangent.dot(Vector3.RIGHT.rotated(Vector3.UP, hands.player.camera_yaw))
	if absf(seen) > 0.25:
		_right = signf(seen)
	# Without power the brake takes hold.
	var rate := pull if quarry.crane_runs() else 30.0
	_speed = _speed.move_toward(Vector2(wish.x * _right * swing_speed, wish.y * hoist_speed), rate * delta)
	_move(delta)
	_place()
	var goal := hook()
	var soft := 1.0 if _snap <= 0.0 else 1.0 - exp(-14.0 * delta)
	rider.global_position = rider.global_position.lerp(goal, soft)
	rider.velocity = Vector3.ZERO
	if rider.tools[rider.tool_index] is HookBow and (rider.tools[rider.tool_index] as HookBow).wants_aim():
		pass
	else:
		rider.face(Vector3(cos(a), 0, sin(a)), delta, 4.0)
	if held:
		held.global_transform = Transform3D(held.global_basis, held.global_position.lerp(_under_him(), 1.0 - exp(-14.0 * delta)))
	# Closer when he looks up, or the camera would be down among the rocks.
	view_distance = lerpf(FAR, NEAR, smoothstep(-0.25, 0.2, quarry.rig.pitch))
	# Outwards, with the cliff behind the camera.
	heading = atan2(-cos(a), -sin(a))


func _under_him() -> Vector3:
	return hook() + Vector3.DOWN * (Player.HALF_HEIGHT + held.tall() + 0.05)


func _move(delta: float) -> void:
	var before := _is_free(angle, height)
	var next := angle + rad_to_deg(_speed.x * delta / REACH)
	var least := ARC.x if quarry.freight_is_down() else 45.0
	next = clampf(next, minf(least, angle), ARC.y)
	if next == angle or (before and _is_free(next, height)):
		angle = next
	else:
		_speed.x = 0.0
	var up := minf(height + _speed.y * delta, HIGHEST)
	if up > height or (before and _is_free(angle, up)):
		if up > height and before and not _is_free(angle, up):
			_speed.y = 0.0
		else:
			height = up
	else:
		_speed.y = 0.0


func _is_free(at_angle: float, at_height: float) -> bool:
	var at := on_arc(at_angle, at_height)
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
	_boom.rotation.y = -deg_to_rad(angle)
	_harness.position = hook()
	_harness.rotation.y = -deg_to_rad(angle) + PI / 2.0
	HookWorks.stretch(_cable, on_arc(angle, BOOM - 1.0), hook() + Vector3.UP * 1.0, 0.12)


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
	return not (held.boulder and quarry.over_freight(held.global_position))


## E. True if he is no longer on it.
func _act() -> bool:
	if held:
		if _may_drop():
			_drop()
		return false
	var below := _load_below()
	if below:
		if below.boulder or below.mended:
			quarry.took(below)
			if below.motion:
				below.motion.kill()
			below.be_solid(false)
			below.reparent(quarry)
			held = below
			# Room for it between him and the ground.
			height = maxf(height, below.global_position.y + below.tall() + Player.HALF_HEIGHT + 0.12)
			_speed = Vector2.ZERO
			Effects.play(quarry, hook(), Effects.bonk(), 0.6)
		return false
	var ground := _ground()
	if ground.is_empty():
		return false
	var who := rider
	release()
	who.global_position = ground.position + Vector3.UP * (Player.HALF_HEIGHT + 0.03)
	return true


## Straight down, however far.
func _drop() -> void:
	var one := held
	held = null
	var hit := one.under(one.global_position, 100.0)
	var ground: Vector3 = hit.position if hit else one.global_position
	one.stuck = true
	var time := sqrt(maxf(one.global_position.y - one.tall() - ground.y, 0.02) * 2.0 / 20.0)
	var fall := one.moving()
	fall.tween_property(one, "global_position", ground + Vector3.UP * one.tall(), time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_callback(func() -> void:
		one.stuck = false
		one.be_solid(true)
		Effects.play(quarry, ground, Effects.rumble() if one.boulder else Effects.bonk(), 0.8, 4.0)
		Effects.burst(quarry, ground, Vector3.UP, 16, 4.0, 0.08, Color(0.6, 0.57, 0.52), 0.7)
		quarry.landed(one))
