class_name HookPlant
extends Node3D
## A plant in a burrow on the floor of the pit. It never moves, and spits a dart at the dwarf now and
## then, at where he is at that moment: whoever keeps moving is hard to hit. Under water it is
## quiet, and with the boulder on it. Whatever he carries stops a dart that hits it.

const MOUTH := Vector3(0, 2.6, 0)

@export var sight := 47.0
@export var pause := 1.5
@export var dart_speed := 26.0
## Health is 5 and comes back when nothing has hit him for a while.
@export var damage := 15.0
## Up here on foot he is out of its reach.
@export var safe_height := 22.0

var quarry: Node3D
var contained := false

var _wait := 1.0
var _head := Node3D.new()
var _darts: Array[Dictionary] = []


func _ready() -> void:
	const GREEN := Color(0.33, 0.47, 0.22)
	HookWorks.drum(self, Vector3(0, 0.08, 0), 2.3, 0.16, Color(0.22, 0.17, 0.13), 10)
	for i in 6:
		var leaf := HookWorks.box(self, Vector3.ZERO, Vector3(0.5, 0.12, 2.0), GREEN.darkened(0.15 * (i % 2)))
		leaf.transform = Transform3D(Basis(Vector3.UP, TAU * i / 6.0) * Basis(Vector3.RIGHT, -0.45), Basis(Vector3.UP, TAU * i / 6.0) * Vector3(0, 0.6, 1.3))
	HookWorks.drum(self, Vector3(0, 1.2, 0), 0.22, 2.4, GREEN, 6)
	_head.position = MOUTH
	add_child(_head)
	HookWorks.box(_head, Vector3.ZERO, Vector3(1.1, 1.0, 1.2), Color(0.62, 0.24, 0.42))
	HookWorks.box(_head, Vector3(0, 0, -0.75), Vector3(0.5, 0.5, 0.5), Color(0.85, 0.75, 0.35))


func reset() -> void:
	contained = false
	scale = Vector3.ONE
	_wait = pause
	for dart in _darts:
		dart.node.queue_free()
	_darts.clear()


func contain(value: bool) -> void:
	contained = value
	_wait = pause
	# Pressed flat, but still there.
	create_tween().tween_property(self, "scale", Vector3(1, 0.12, 1) if value else Vector3.ONE, 0.15)


func _physics_process(delta: float) -> void:
	_fly(delta)
	if not is_awake():
		_wait = pause
		return
	var player: Player = quarry.player
	var mouth := global_position + MOUTH
	if not _sees(player, mouth):
		_wait = maxf(_wait, pause * 0.5)
		return
	var to := player.global_position - mouth
	_head.global_basis = Basis.looking_at(to.normalized(), Vector3.RIGHT if absf(to.normalized().y) > 0.97 else Vector3.UP)
	_wait -= delta
	# It swells up before it spits.
	_head.scale = Vector3.ONE * (1.0 + 0.45 * clampf(1.0 - _wait / 0.4, 0.0, 1.0))
	if _wait <= 0.0:
		_wait = pause
		_spit(mouth, to.normalized())


func is_awake() -> bool:
	return not contained and quarry.is_dry() and quarry.player.health > 0.0


func _sees(player: Player, mouth: Vector3) -> bool:
	var hanging: bool = quarry.crane.rider != null
	if player.state == Player.State.FLY or mouth.distance_to(player.global_position) > sight \
			or (not hanging and player.global_position.y - Player.HALF_HEIGHT > safe_height):
		return false
	var ray := PhysicsRayQueryParameters3D.create(mouth, player.global_position, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _spit(from: Vector3, way: Vector3) -> void:
	var node := Node3D.new()
	quarry.add_child(node)
	HookWorks.box(node, Vector3.ZERO, Vector3(0.14, 0.14, 1.1), Color(0.75, 0.9, 0.25))
	node.global_transform = Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.97 else Vector3.UP), from + way)
	_darts.append({"node": node, "way": way, "left": 70.0})
	Effects.play(quarry, from, Effects.swish(), 1.7, 6.0)


func _fly(delta: float) -> void:
	var player: Player = quarry.player
	for dart: Dictionary in _darts.duplicate():
		var node: Node3D = dart.node
		var from := node.global_position
		var to: Vector3 = from + dart.way * dart_speed * delta
		dart.left -= dart_speed * delta
		var blocked := false
		for one: HookLoad in quarry.loads:
			var near := Geometry3D.get_closest_point_to_segment(one.global_position, from, to)
			var off := near - one.global_position
			if off.length() < HookLoad.RADIUS and absf(off.y) < one.tall() + 0.1:
				blocked = true
				Effects.play(quarry, near, Effects.crack(), 1.5, 2.0)
				Effects.burst(quarry, near, -dart.way, 6, 3.0, 0.05, Color(0.75, 0.9, 0.25), 0.4)
		if not blocked and Geometry3D.get_closest_point_to_segment(player.global_position, from, to).distance_to(player.global_position) < 0.6:
			blocked = true
			player.take_bite(from, damage)
		if not blocked:
			var ray := PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid()])
			blocked = not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		node.global_position = to
		if blocked or dart.left <= 0.0:
			node.queue_free()
			_darts.erase(dart)
