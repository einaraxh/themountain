class_name Rebar
extends Node3D
## A heavy bolt for the crossbow of the duel: a length of rusty reinforcing bar, sharpened
## at one end. It flies fast but not at once, and never misses what it was shot at. After
## that it stays where it went in, and he can pull it out by walking up to it.

## The bolts, and what they have nailed to the ground.
const GROUP := &"rebar"
const LENGTH := 1.05
const RUST := Color(0.47, 0.24, 0.13)
const FLAKES := Color(0.62, 0.36, 0.20)
const SPEED := 62.0
## How near he must come to pull one out, sideways and up or down.
const NEAR := 1.25
const HIGH := 1.9

enum State { FLYING, SITS, STUCK }

var player: Player
var target: Node3D = null

var _state := State.FLYING
var _way := Vector3.FORWARD
var _end := Vector3.ZERO
## What it holds fast. As long as that lives, he can't have it back.
var _holds: Node3D = null
var _age := 0.0
var _streak: MeshInstance3D


## Points along -Z, with its middle at 0.
static func shape() -> MeshInstance3D:
	var made := BasinBuilder.new(3).use(BasinPaint.PALE, RUST)
	const HALF := LENGTH / 2.0
	made.round_beam(Vector3(0.012, 0, HALF), Vector3(0, 0.008, 0.0), 0.03, 0.03, 6)
	made.round_beam(Vector3(0, 0.008, 0.0), Vector3(0, 0, -HALF + 0.16), 0.03, 0.03, 6)
	made.use(BasinPaint.PALE, FLAKES)
	for i in 9:
		var at := HALF - 0.05 - i * 0.092
		made.round_beam(Vector3(0, 0.004, at), Vector3(0, 0.004, at - 0.028), 0.041, 0.041, 6)
	made.use(BasinPaint.PALE, BasinGoods.STEEL)
	made.round_beam(Vector3(0, 0, -HALF + 0.17), Vector3(0, 0, -HALF), 0.034, 0.003, 5)
	var part := MeshInstance3D.new()
	part.mesh = made.to_mesh()
	part.material_override = made.material()
	return part


static func shoot(who: Player, from: Vector3, to: Vector3, at: Node3D) -> Rebar:
	var bolt := Rebar.new()
	bolt.player = who
	bolt.target = at
	bolt._end = to
	who.get_parent().add_child(bolt)
	bolt.global_position = from
	bolt._point((to - from).normalized())
	return bolt


## All of them, and what they hold to the ground.
static func clear(tree: SceneTree) -> void:
	for one in tree.get_nodes_in_group(GROUP):
		one.queue_free()


func _ready() -> void:
	add_to_group(GROUP)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(shape())
	# Where it has been a moment ago.
	_streak = MeshInstance3D.new()
	var line := BoxMesh.new()
	line.size = Vector3(0.03, 0.03, 2.4)
	_streak.mesh = line
	_streak.position.z = 1.6
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(1.0, 0.93, 0.8, 0.4)
	_streak.material_override = paint
	_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streak.set_meta(&"no_look", true)
	add_child(_streak)


func _point(way: Vector3) -> void:
	_way = way
	global_basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)


func _physics_process(delta: float) -> void:
	_age += delta
	if _state == State.FLYING:
		_fly(delta)
	elif _state == State.STUCK and _age > 0.5:
		_wait_for_him()


func _fly(delta: float) -> void:
	var alive := is_instance_valid(target) and not target.is_queued_for_deletion() and target.is_in_group(&"enemies")
	if alive:
		_end = target.global_position + Vector3.UP * 0.35
	var to := _end - global_position
	if to.length() > SPEED * delta:
		_point(to.normalized())
		global_position += _way * SPEED * delta
		return
	if alive and target.has_method(&"take_bolt"):
		target.call(&"take_bolt", self, _way)
		ActOneMediumSpider.hear_combat(player, [target], false)
		return
	# Into the rock or the ground, a little further on, or nowhere at all.
	var from := global_position - _way * 0.5
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, _end + _way * 8.0, 5, [player.get_rid()]))
	if hit.is_empty():
		queue_free()
		return
	Effects.play(get_parent() as Node3D, hit.position, Effects.clang(), 0.75, -2.0)
	Effects.burst(get_parent() as Node3D, hit.position, hit.normal, 10, 5.0, 0.03, Color(1.0, 0.8, 0.4), 0.3)
	Effects.dust(get_parent() as Node3D, hit.position, hit.normal, 0.4, Color(0.62, 0.6, 0.55))
	stick(hit.position, _way)


## Fast in something solid at that place, pointing `into` it, through what it `holds`.
func stick(at: Vector3, into: Vector3, holds: Node3D = null) -> void:
	_set_state(State.STUCK)
	_holds = holds
	global_position = at - into * (LENGTH / 2.0 - 0.3)
	_point(into)
	# It quivers.
	var still := basis
	var quiver := create_tween()
	quiver.tween_method(func(left: float) -> void:
		basis = still * Basis(Vector3.RIGHT, 0.09 * left * sin(left * 45.0)), 1.0, 0.0, 0.5)


## In a part of somebody, half of it outside, and goes where that goes.
func sit(part: Node3D, at: Vector3, way: Vector3) -> void:
	_set_state(State.SITS)
	global_position = at - way * (LENGTH / 2.0 - 0.22)
	_point(way)
	reparent(part)


## Out of whoever it sat in, and down on the ground.
func fall(from: Vector3) -> void:
	if _state != State.STUCK:
		if get_parent() != player.get_parent():
			reparent(player.get_parent())
		global_basis = global_basis.orthonormalized()
		_set_state(State.STUCK)
		global_position = from + Vector3.UP * 0.2
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 12.0, 5, [player.get_rid()]))
		if hit.is_empty():
			queue_free()
			return
		var flat := Basis(Vector3.UP, randf() * TAU)
		var drop := create_tween().set_parallel()
		drop.tween_property(self, "global_position", hit.position + Vector3.UP * 0.04, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		drop.tween_property(self, "quaternion", flat.get_rotation_quaternion(), 0.3)
		drop.chain().tween_callback(Effects.play.bind(get_parent() as Node3D, hit.position, Effects.clang(), 1.5, -10.0))


func _set_state(state: State) -> void:
	_state = state
	_age = 0.0
	_streak.visible = false


func _wait_for_him() -> void:
	var to := player.global_position - global_position
	if Vector2(to.x, to.z).length() > NEAR or absf(to.y) > HIGH or player.health <= 0.0:
		return
	if is_instance_valid(_holds) and _holds.is_in_group(&"enemies"):
		return
	if BasinGoods.give(player, BasinGoods.BOLTS, 1) == 0:
		return
	var stage := get_parent() as Node3D
	Effects.play(stage, global_position, Effects.clang(), 1.25, -6.0)
	if is_instance_valid(_holds):
		if _holds is DuelSpider:
			_let_down(_holds)
		else:
			Effects.play(stage, global_position, Effects.splat(), 1.2, -6.0)
	queue_free()


## A dead one that hung from it.
func _let_down(body: Node3D) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(body.global_position + body.global_basis.y * 0.6, body.global_position + body.global_basis.y * 0.6 + Vector3.DOWN * 12.0, 5, [player.get_rid()]))
	if hit.is_empty():
		body.queue_free()
		return
	var down := body.create_tween()
	down.tween_property(body, "global_transform", Transform3D(Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI), hit.position + Vector3.UP * 0.45), 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	down.tween_callback(Effects.play.bind(body.get_parent(), hit.position, DuelSounds.thud(), 1.2, 0.0))
	down.tween_interval(4.0)
	down.tween_property(body, "global_position", hit.position + Vector3.DOWN * 0.8, 1.5)
	down.tween_callback(body.queue_free)
