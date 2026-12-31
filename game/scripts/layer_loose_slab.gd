class_name LayerLooseSlab
extends Node
## A platform that gives way when the dwarf stands on it (Loose on MapPlatform). It shakes and
## drops dust at once, falls after a moment, and comes back when nobody is in its place.
## layer_land.gd makes one for each.

## Seconds on it until it falls. Off it again in time, and it settles.
const PATIENCE := 1.5
const FALLING := 2.0
const AWAY := 4.0
const RETURNING := 0.6
const SHAKE := 0.05
const GRAVITY := 20.0

var platform: MapPlatform
var strain := 0.0

var _gone := 0.0
var _home := Transform3D.IDENTITY
var _dust := CPUParticles3D.new()
var _line := PackedVector2Array()
var _player: Player


func _init(which: MapPlatform) -> void:
	platform = which


func _ready() -> void:
	_home = platform.skin.transform
	_line = platform.outline()
	var middle := Vector2.ZERO
	for p in _line:
		middle += p / _line.size()
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE * 0.09
	var paint := StandardMaterial3D.new()
	paint.albedo_color = MapPlatform.WALLS[platform.kind]
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grain.material = paint
	_dust.mesh = grain
	_dust.amount = 24
	_dust.lifetime = 0.9
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 1.2
	_dust.direction = Vector3.DOWN
	_dust.spread = 20.0
	_dust.gravity = Vector3.DOWN * 9.0
	_dust.initial_velocity_max = 0.6
	_dust.emitting = false
	_dust.set_meta(&"no_look", true)
	add_child(_dust)
	_dust.global_position = platform.get_parent().global_transform * Vector3(middle.x, platform.foot, middle.y)


func _physics_process(delta: float) -> void:
	# He comes into the place after the land.
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
	if _gone > 0.0:
		_fall(delta)
		return
	strain = minf(strain + delta, PATIENCE) if _is_stood_on() else maxf(strain - delta, 0.0)
	_dust.emitting = strain > 0.0
	platform.skin.transform = _home.translated(_somewhere() * SHAKE * strain / PATIENCE)
	if strain >= PATIENCE:
		_gone = delta
		_set_solid(false)


func _fall(delta: float) -> void:
	_gone += delta
	_dust.emitting = _gone < 0.3
	platform.skin.visible = _gone < FALLING or _gone > AWAY
	if _gone < AWAY:
		platform.skin.transform = _home.translated(Vector3.DOWN * GRAVITY * _gone * _gone / 2.0)
		return
	# It grows out of the rock again, but never into him.
	if _is_in_the_way():
		_gone = AWAY
		platform.skin.visible = false
		return
	var share := minf((_gone - AWAY) / RETURNING, 1.0)
	platform.skin.transform = _home.translated(Vector3.DOWN * (1.0 - share) * (platform.top - platform.foot))
	if share >= 1.0:
		_gone = 0.0
		strain = 0.0
		_set_solid(true)


func _set_solid(on: bool) -> void:
	(platform.body.get_child(0) as CollisionShape3D).set_deferred(&"disabled", not on)


func _somewhere() -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5), randf_range(-1.0, 1.0))


## Where his feet are on the map.
func _feet() -> Vector3:
	return platform.get_parent().global_transform.affine_inverse() * (_player.global_position + Vector3.DOWN * Player.HALF_HEIGHT)


func _is_stood_on() -> bool:
	if _player == null or not _player.is_on_floor():
		return false
	var feet := _feet()
	return absf(feet.y - platform.top) < 0.3 and _is_near(feet, 0.3)


func _is_in_the_way() -> bool:
	if _player == null:
		return false
	var feet := _feet()
	return feet.y < platform.top and feet.y > platform.foot - 2.5 and _is_near(feet, 0.6)


func _is_near(at: Vector3, margin: float) -> bool:
	for grown in Geometry2D.offset_polygon(_line, margin):
		if Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), grown):
			return true
	return false
