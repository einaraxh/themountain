class_name CameraRig
extends Node3D
## Conventional third-person orbit camera. The spring arm shortens when rock is
## in the way. On a wall it pulls back and drifts behind the climber, unless you
## are steering it yourself. While placing a nail and hammering it stands still.

@export var player: Player
@export var mouse_sensitivity := 0.0025
@export var stick_speed := 2.6
@export var ground_distance := 5.5
@export var climb_distance := 7.5
@export var height := 0.8
## How far the camera moves sideways and up while a zipline is being built, to look
## past the dwarf and over the edge.
@export var aim_shift := Vector2(1.7, 0.9)
@export var follow_speed := 14.0
@export var pitch_limits := Vector2(-80.0, 55.0)
## How strongly the camera swings behind you while climbing. 0 turns it off.
@export var climb_recenter := 1.2
## Seconds after your last camera input before it swings by itself.
@export var recenter_delay := 1.2

@export_group("Aiming, with the bait")
@export var gun_distance := 3.4
## Sideways and up, so the dwarf is not in front of the crosshair.
@export var gun_shift := Vector2(0.75, 0.25)
## Share of the normal mouse and stick speed.
@export var gun_sensitivity := 0.7

var yaw := 0.0
var pitch := -0.2
var _idle := 10.0
var _shake := 0.0
var _shoulder := 0.0
var _kick := 0.0
var _lift := 0.0

@onready var arm: SpringArm3D = $Arm
@onready var camera: Camera3D = $Arm/Camera


func _ready() -> void:
	arm.add_excluded_object(player.get_rid())
	arm.spring_length = ground_distance
	player.jolted.connect(shake)
	player.view_kicked.connect(func(angle: float) -> void: _kick = angle)
	yaw = player.visual.rotation.y
	global_position = player.global_position + Vector3.UP * height


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := (event as InputEventMouseMotion).screen_relative
		if player.hammer.holds_view():
			# The view stands still, and the mouse steers the hammer instead.
			player.hammer.steer(motion * player.hammer.steering * mouse_sensitivity / 0.0025)
			return
		if player.hammer.is_pointing():
			player.hammer.move_marker((event as InputEventMouseMotion).relative * mouse_sensitivity / 0.0025)
			return
		var speed := mouse_sensitivity * (gun_sensitivity if player.zooming else 1.0)
		yaw -= motion.x * speed
		pitch -= motion.y * speed
		_idle = 0.0


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_down", &"look_up")
	if player.hammer.is_pointing():
		# What the player points at must not move by itself.
		player.hammer.move_marker(Vector2(stick.x, -stick.y) * player.hammer.stick_steering * delta)
		_idle = 0.0
		_shake = 0.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	if player.hammer.holds_view():
		player.hammer.steer(Vector2(stick.x, -stick.y) * player.hammer.stick_steering * delta)
		_idle = 0.0
	elif stick != Vector2.ZERO:
		var speed := stick_speed * (gun_sensitivity if player.zooming else 1.0)
		yaw -= stick.x * speed * delta
		pitch += stick.y * speed * delta
		_idle = 0.0
	_idle += delta

	var climbing := player.state == Player.State.CLIMB
	var zipping := player.zipline != null
	if climbing and not player.zooming and _idle > recenter_delay:
		var behind := atan2(player.wall_normal.x, player.wall_normal.z)
		yaw = lerp_angle(yaw, behind, 1.0 - exp(-climb_recenter * delta))
	elif zipping and not player.zooming and _idle > recenter_delay:
		var along := player.zipline.slope_at(0.5)
		yaw = lerp_angle(yaw, atan2(-along.x, -along.z), 1.0 - exp(-climb_recenter * 2.0 * delta))
	var helm := player.hands.helm
	if helm and _idle > recenter_delay * 2.0:
		yaw = lerp_angle(yaw, helm.heading, 1.0 - exp(-climb_recenter * 0.6 * delta))
	pitch = clampf(pitch, deg_to_rad(pitch_limits.x), deg_to_rad(pitch_limits.y))

	var target := player.get_global_transform_interpolated().origin + Vector3.UP * height
	_lift = lerpf(_lift, float(helm.view_height) if helm else 0.0, 1.0 - exp(-3.0 * delta))
	target += Vector3.UP * _lift
	var building := player.zip_tool.is_aiming() or player.son.is_busy()
	if building or player.zooming:
		var shift := gun_shift if player.zooming else aim_shift
		if _shoulder == 0.0:
			_shoulder = _free_side()
		target += Vector3.RIGHT.rotated(Vector3.UP, yaw) * shift.x * _shoulder + Vector3.UP * shift.y
	else:
		_shoulder = 0.0
	if global_position.distance_to(target) > 15.0:
		global_position = target
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))
	# A gun throws the view up. It sinks back by itself.
	_kick *= exp(-7.0 * delta)
	rotation = Vector3(minf(pitch + _kick, deg_to_rad(pitch_limits.y)), yaw, 0.0)
	var distance: float = helm.view_distance if helm else gun_distance if player.zooming else climb_distance if climbing or zipping else ground_distance
	arm.spring_length = lerpf(arm.spring_length, distance, 1.0 - exp(-(9.0 if player.zooming else 3.0) * delta))
	player.camera_yaw = yaw
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	camera.h_offset = randf_range(-1.0, 1.0) * _shake * _shake
	camera.v_offset = randf_range(-1.0, 1.0) * _shake * _shake
	# Hide the pill when the camera is squeezed right up against it.
	player.visual.visible = arm.get_hit_length() > 1.1


## 1 to look past the dwarf's right shoulder, -1 for the left when rock is in the way.
func _free_side() -> float:
	var side := Vector3.RIGHT.rotated(Vector3.UP, yaw) * (aim_shift.x + 1.0)
	var from := player.global_position + Vector3.UP * height
	var ray := PhysicsRayQueryParameters3D.create(from, from + side, 1, [player.get_rid()])
	return 1.0 if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else -1.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Jump straight to the player, facing the same way, after a move between places.
func snap_behind() -> void:
	yaw = player.visual.rotation.y
	_idle = 0.0
	global_position = player.global_position + Vector3.UP * height
