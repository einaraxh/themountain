extends CharacterBody3D
## A wild boar. Roots about round its home and minds its own business until the dwarf comes
## close or hurts it. Then it scrapes the ground, and charges in a straight line: step aside.
## Leaves meat and lard. No class_name: use preload.

signal died

enum State { ROOT, WALK, SCRAPE, CHARGE, REST, KNOCKED }

const Food := preload("res://scripts/food.gd")
const Lumps := preload("res://scripts/lump_mesh.gd")
const Drop := preload("res://scripts/food_drop.gd")
const RoundShadow := preload("res://scripts/round_shadow.gd")

const HIDE := Color(0.36, 0.25, 0.18)
const MANE := Color(0.21, 0.15, 0.12)
const SNOUT := Color(0.60, 0.42, 0.36)
const TUSK := Color(0.93, 0.89, 0.78)

@export var full_health := 50
@export var walk_speed := 1.5
@export var charge_speed := 8.5
## Metres. It lets him go again beyond the second.
@export var notices := 6.0
@export var forgets := 15.0
## How long it scrapes the ground first, and how long it goes on once it runs.
@export var scrape_time := 0.9
@export var charge_time := 1.25
@export var rest_time := 1.6
@export var damage := 12.0

var home := Vector3.ZERO
var roam := 12.0
var health := 0
var extra_height := 0.25
var state := State.ROOT

var _left := 1.0
var _interrupt_wait := 0.0
var _way := Vector3.FORWARD
var _angry := false
var _hit_him := false
var _step := 0.0
var _legs: Array[Node3D] = []
var _head: Node3D
var _body: Node3D
var _prey: Player


func _init() -> void:
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.5


func mob_state_name() -> String:
	return State.find_key(state).capitalize()


func is_pressuring_melee(target: Player) -> bool:
	return _prey == target and health > 0 and (state == State.SCRAPE or (state == State.CHARGE and not _hit_him))


func _ready() -> void:
	add_to_group(&"enemies")
	health = full_health
	if home == Vector3.ZERO:
		home = global_position
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	shape.shape = ball
	shape.position.y = 0.47
	add_child(shape)
	_build()
	var shadow := MeshInstance3D.new()
	shadow.set_script(RoundShadow)
	shadow.size = 1.9
	add_child(shadow)
	_prey = get_tree().get_first_node_in_group(&"player") as Player
	_left = randf_range(0.5, 4.0)
	_way = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	rotation.y = atan2(-_way.x, -_way.z)


func _build() -> void:
	_body = Node3D.new()
	_head = Node3D.new()
	add_child(_body)
	var made := Lumps.new(7)
	made.lump(Transform3D(Basis.IDENTITY, Vector3(0, 0.56, 0.10)), Vector3(0.32, 0.33, 0.60), HIDE, 0.04, 9, 6)
	made.lump(Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, 0.66, -0.20)), Vector3(0.31, 0.34, 0.38), HIDE.darkened(0.08), 0.04, 9, 6)
	for i in 6:
		var z := -0.42 + i * 0.17
		var y := 0.98 - absf(z + 0.2) * 0.16
		made.bar(Vector3(0, y - 0.13, z), Vector3(0, y + 0.08, z + 0.09), 0.06, 0.01, MANE, 4)
	made.bar(Vector3(0, 0.66, 0.66), Vector3(0.04, 0.50, 0.80), 0.02, 0.012, MANE, 4)
	made.add_to(_body)
	_head.position = Vector3(0, 0.62, -0.48)
	_body.add_child(_head)
	var face := Lumps.new(9)
	face.lump(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.02, -0.12)), Vector3(0.21, 0.22, 0.28), HIDE.darkened(0.05), 0.03)
	face.bar(Vector3(0, -0.06, -0.26), Vector3(0, -0.11, -0.54), 0.13, 0.085, HIDE.lightened(0.05), 7)
	face.bar(Vector3(0, -0.11, -0.53), Vector3(0, -0.115, -0.57), 0.092, 0.088, SNOUT, 7)
	for side: float in [-1.0, 1.0]:
		face.bar(Vector3(side * 0.085, -0.13, -0.42), Vector3(side * 0.15, -0.08, -0.48), 0.026, 0.02, TUSK, 5)
		face.bar(Vector3(side * 0.15, -0.08, -0.48), Vector3(side * 0.155, 0.04, -0.49), 0.02, 0.004, TUSK, 5)
		face.bar(Vector3(side * 0.13, 0.10, -0.02), Vector3(side * 0.20, 0.27, 0.0), 0.06, 0.008, MANE, 4)
		face.lump(Transform3D(Basis.IDENTITY, Vector3(side * 0.145, 0.045, -0.27)), Vector3.ONE * 0.026, Color(0.05, 0.04, 0.04), 0.0, 5, 4)
	face.add_to(_head)
	for spot: Vector3 in [Vector3(-0.17, 0.42, -0.30), Vector3(0.17, 0.42, -0.30), Vector3(-0.17, 0.42, 0.42), Vector3(0.17, 0.42, 0.42)]:
		var leg := Node3D.new()
		leg.position = spot
		var bone := Lumps.new(4)
		bone.bar(Vector3.ZERO, Vector3(0, -0.32, 0), 0.10, 0.05, HIDE.darkened(0.15), 6)
		bone.bar(Vector3(0, -0.32, 0), Vector3(0, -0.42, -0.02), 0.055, 0.06, Color(0.14, 0.11, 0.10), 6)
		bone.add_to(leg)
		_body.add_child(leg)
		_legs.append(leg)


func _physics_process(delta: float) -> void:
	_left -= delta
	_interrupt_wait -= delta
	var to := _prey.global_position - global_position if _prey else Vector3.INF
	var flat := to * Vector3(1, 0, 1)
	var far := flat.length()
	var same_level := absf(to.y) < 2.2
	if far > 90.0 and not _angry:
		return # Nobody sees it.
	var hunted := _prey.health > 0.0 and _prey.state != Player.State.FLY and _prey.can_process()
	if _angry and (far > forgets or not same_level or not hunted):
		_angry = false
	elif not _angry and hunted and same_level and far < notices and _sees_him():
		_angry = true
		_enter(State.SCRAPE, scrape_time)
	var speed := 0.0
	match state:
		State.ROOT:
			if _angry:
				_enter(State.SCRAPE, scrape_time)
			elif _left <= 0.0:
				_pick_way()
				_enter(State.WALK, randf_range(1.5, 4.0))
		State.WALK:
			speed = walk_speed
			if _angry:
				_enter(State.SCRAPE, scrape_time)
			elif _left <= 0.0:
				_enter(State.ROOT, randf_range(2.0, 6.0))
			elif not _can_go(1.0):
				_way = _way.rotated(Vector3.UP, 2.2)
		State.SCRAPE:
			_way = flat.normalized() if far > 0.1 else _way
			if not _angry:
				_enter(State.ROOT, 1.0)
			elif _left <= 0.0:
				_hit_him = false
				_enter(State.CHARGE, charge_time)
				_grunt(1.25)
		State.CHARGE:
			speed = charge_speed
			_try_to_hit(to)
			if _left <= 0.0 or not _can_go(1.3):
				_enter(State.REST, rest_time)
		State.REST:
			if _left <= 0.0:
				_enter(State.SCRAPE if _angry else State.ROOT, scrape_time if _angry else 2.0)
		State.KNOCKED:
			if _left <= 0.0:
				_angry = hunted
				_enter(State.SCRAPE, scrape_time * 0.7)
	if state != State.KNOCKED:
		var wanted := _way * speed
		var now := Vector3(velocity.x, 0, velocity.z).move_toward(wanted, delta * (30.0 if state == State.CHARGE else 14.0))
		velocity = Vector3(now.x, velocity.y, now.z)
		if speed > 0.0 or state == State.SCRAPE:
			rotation.y = lerp_angle(rotation.y, atan2(-_way.x, -_way.z), 1.0 - exp(-(9.0 if _angry else 4.0) * delta))
	velocity.y = 0.0 if is_on_floor() and velocity.y < 0.0 else velocity.y - 20.0 * delta
	move_and_slide()
	if global_position.y < home.y - 60.0:
		_leave()
	_animate(delta)


func _enter(next: State, time: float) -> void:
	state = next
	_left = time
	if next == State.SCRAPE:
		_grunt(0.9)


## Somewhere near home, or back to it.
func _pick_way() -> void:
	var back := (home - global_position) * Vector3(1, 0, 1)
	_way = back.normalized() if back.length() > roam else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)


## No wall, no water and no edge in the way.
func _can_go(ahead: float) -> bool:
	var from := global_position + Vector3.UP * 0.55
	var over := from + _way * ahead
	if not _ray(from, over).is_empty() and _ray(from, over).normal.y < 0.6:
		return false
	var ground := _ray(over + Vector3.UP * 0.6, over + Vector3.DOWN * 1.9)
	return not ground.is_empty() and ground.position.y > 0.05


func _sees_him() -> bool:
	return _ray(global_position + Vector3.UP * 0.7, _prey.global_position + Vector3.UP * 0.3).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid(), _prey.get_rid()]))


func _try_to_hit(to: Vector3) -> void:
	if _hit_him or absf(to.y - Player.HALF_HEIGHT) > 0.95 or (to * Vector3(1, 0, 1)).length() > 1.15 or to.dot(_way) < 0.0:
		return
	_hit_him = true
	_prey.take_bite(global_position, damage)
	_prey.push(_way * 5.0)
	Effects.play(get_parent() as Node3D, global_position, Effects.bonk(), 0.7, 3.0)
	_enter(State.REST, rest_time)


func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_step += delta * (4.0 + speed * 2.2)
	var stride := clampf(speed / 3.0, 0.0, 1.0) * (0.75 if state == State.CHARGE else 0.45)
	for i in 4:
		var turn := sin(_step + (PI if i in [1, 2] else 0.0)) * stride
		if state == State.SCRAPE and i == 0:
			turn = sin(_step * 3.2) * 0.7 - 0.3
		_legs[i].rotation.x = turn
	var nod := 0.0
	match state:
		State.ROOT: nod = -0.75 + 0.12 * sin(_step * 1.7)
		State.SCRAPE, State.CHARGE: nod = -0.42
		State.REST: nod = -0.15 + 0.1 * sin(_step * 2.0)
	_head.rotation.x = lerpf(_head.rotation.x, nod, 1.0 - exp(-8.0 * delta))
	_body.position.y = absf(sin(_step)) * 0.05 * stride


# --- Harm ---------------------------------------------------------------------

func interrupt_windup() -> void:
	if state == State.SCRAPE and _interrupt_wait <= 0.0:
		_interrupt_wait = 3.0
		_enter(State.REST, rest_time)


func take_hit(from: Vector3, hurt: int, knockback: float, _swing := 0.0, _kind := Splatter.Kind.CHOP) -> void:
	if not is_in_group(&"enemies"):
		return
	health -= hurt
	var away := ((global_position - from) * Vector3(1, 0, 1)).normalized()
	if health <= 0:
		_die(away)
		return
	if state not in [State.SCRAPE, State.CHARGE, State.REST]:
		velocity = away * knockback * 0.55 + Vector3.UP * 2.0
		_enter(State.KNOCKED, 0.4)
	_grunt(1.5)
	_body.scale = Vector3(1.15, 0.8, 1.15)
	create_tween().tween_property(_body, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func take_blast(from: Vector3, _kind := Splatter.Kind.SHOT, _swing := 0.0) -> void:
	if is_in_group(&"enemies"):
		_die(((global_position - from) * Vector3(1, 0, 1)).normalized())


## Over on its side, and then there is only what he can use.
func _die(away: Vector3) -> void:
	health = 0
	remove_from_group(&"enemies")
	add_to_group(&"figures")
	died.emit()
	set_physics_process(false)
	collision_layer = 0
	_grunt(1.8)
	var side := 1.0 if away.dot(global_basis.x) > 0.0 else -1.0
	var end := create_tween()
	end.tween_property(_body, "rotation:z", -side * PI / 2.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	end.parallel().tween_property(_body, "position", Vector3(side * 0.3, 0.28, 0), 0.35)
	end.tween_interval(0.7)
	end.tween_callback(_leave_goods)
	end.tween_property(_body, "scale", Vector3.ONE * 0.02, 0.25)
	end.tween_callback(queue_free)


func _leave_goods() -> void:
	var stage := get_parent() as Node3D
	var from := global_position + Vector3.UP * 0.4
	Effects.burst(stage, from, Vector3.UP, 14, 2.4, 0.06, HIDE, 0.6)
	var goods := [Food.MEAT, Food.MEAT, Food.LARD]
	for i in goods.size():
		Drop.drop(stage, goods[i], from, global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / goods.size() + 0.6) * 0.9)


## Fell somewhere: a new one comes instead.
func _leave() -> void:
	remove_from_group(&"enemies")
	died.emit()
	queue_free()


func _grunt(pitch: float) -> void:
	Effects.play(get_parent() as Node3D, global_position, grunt(), pitch, 2.0)


static func grunt() -> AudioStream:
	return Effects._sound(&"boar_grunt", 0.34, func(t: float) -> float:
		var throat := fposmod(t * (74.0 + 40.0 * sin(PI * t / 0.34)), 1.0) * 2.0 - 1.0
		return (throat * 0.55 + randf_range(-1.0, 1.0) * 0.3) * pow(sin(PI * t / 0.34), 0.7) * (0.65 + 0.35 * sin(TAU * 24.0 * t)))
