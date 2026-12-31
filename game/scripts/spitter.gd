class_name Spitter
extends DuelSpider
## The gray one. It sits high up and shoots web at the dwarf, which costs him the rolls he
## needs for the others. It doesn't fight back when he gets to it, and is soft: every blow
## takes two legs. A bolt throws it on its back, and a second one kills it.

@export var web_time := 1.9
@export var aim_time := 0.8
@export var web_range := 24.0

const GRAY := Color(0.74, 0.75, 0.78)

var webbing: Webbing
var _aiming := false
var _fallen := false


func mob_state_name() -> String:
	if mode == Mode.STALK:
		return "Aiming Web" if _aiming else "Idle"
	return super()


func _own_size() -> float:
	return 1.5


func _ready() -> void:
	super()
	_go(Mode.STALK, randf_range(1.2, 2.2))


func _part(parent: Node3D, mesh: Mesh, at: Transform3D, color: Color, glowing := false) -> MeshInstance3D:
	return super(parent, mesh, at, color if glowing else GRAY.lerp(color, 0.12), glowing)


func is_attacking() -> bool:
	return false # The others don't wait for it.


func legs_for(damage: int, _hard: bool) -> int:
	return maxi(damage, 2)


func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, kind := Splatter.Kind.CHOP) -> void:
	super(from, damage, knockback, swing, kind)
	if is_pinned():
		return
	_aiming = false
	_left = maxf(_left, 0.8)
	if is_in_group(&"enemies") and legs_worth(damage) > 1:
		_knock_down()


## Thrown back and onto its back, but not off its perch.
func _knock_down() -> void:
	if _fallen:
		return
	_fallen = true
	_go(Mode.FLIPPED, flipped_time)
	var away := -_flat_to(prey.global_position).normalized()
	var space := get_world_3d().direct_space_state
	var far := 0.0
	for step in 5:
		var over := global_position + away * 0.5 * (step + 1) + Vector3.UP * 0.8
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 1.3, 5)).is_empty():
			break
		far = 0.5 * (step + 1)
	# In the air for as long as it takes to come down again, and a short slide after that.
	velocity = Vector3.UP * 5.0 + away * maxf(far - 0.4, 0.0) / (2.0 * 5.0 / PULL + 0.1)
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.screech(), 1.4, 1.0)


func _pin_to(at: Vector3, out: Vector3) -> void:
	_aiming = false
	super(at, out)


func _thrown_by_bolt(_level: Vector3) -> void:
	_fallen = false
	_knock_down()


func _physics_process(delta: float) -> void:
	if mode in [Mode.ASLEEP, Mode.HOMEWARD]:
		_go(Mode.STALK, 1.0) # It never leaves its place. `web_range` says who it sees.
	if mode != Mode.STALK:
		super(delta)
		return
	_left -= delta
	_age += delta
	var to := _flat_to(prey.global_position)
	_turn(to.normalized() if to.length() > 0.1 else _heading, delta, 6.0)
	if not _aiming and _left <= 0.0:
		if to.length() < web_range and prey.health > 0.0 and _sees_him():
			_aiming = true
			_left = aim_time
			Effects.play(get_parent() as Node3D, global_position, DuelSounds.hiss(), 1.6, -3.0)
		else:
			_left = 0.4
	elif _aiming and _left <= 0.0:
		_aiming = false
		_left = web_time * randf_range(0.85, 1.25)
		_spit()
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, (6.0 if not is_on_floor() else 20.0) * delta)
	velocity = Vector3(flat.x, velocity.y - PULL * delta, flat.z)
	move_and_slide()
	_pose_body(delta, 0.0)
	if _aiming:
		# Up on its front legs, and swelling.
		var swell := 1.0 - _left / aim_time
		visual.rotation.x += 0.5 * swell
		_body.scale = Vector3.ONE * (1.0 + 0.35 * swell)
	else:
		_body.scale = _body.scale.lerp(Vector3.ONE, 1.0 - exp(-14.0 * delta))


func _sees_him() -> bool:
	var from := global_position + Vector3.UP * 0.8
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, prey.global_position, 5, [prey.get_rid()])).is_empty()


func _spit() -> void:
	var shot := WebShot.new()
	shot.prey = prey
	shot.webbing = webbing
	get_parent().add_child(shot)
	shot.throw_from(global_position + Vector3.UP * 0.75 + _heading * 0.5)
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.spit(), 1.0, 2.0)
