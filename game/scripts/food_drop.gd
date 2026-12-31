extends Area3D
## Something small on the ground. Walk over it to pick it up.

const Food := preload("res://scripts/food.gd")

var title := ""
var amount := 1
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 0.0
var _said := 0.0
var _model: Node3D


## Falls from `from` to the ground near `to`.
static func drop(stage: Node3D, what: String, from: Vector3, to: Vector3) -> void:
	var made: Area3D = new()
	made.title = what
	made._from = from
	var space := stage.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 1.2, to + Vector3.DOWN * 30.0, 1))
	made._to = hit.position if hit else to
	stage.add_child(made)
	made.global_position = from


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.0
	shape.shape = ball
	shape.position.y = 0.5
	add_child(shape)
	_model = Food.model(title)
	_model.scale = Vector3.ONE * (1.3 if title == Food.APPLE else 1.7)
	_model.rotation.y = randf() * TAU
	add_child(_model)


func _physics_process(delta: float) -> void:
	var before := _time
	_time += delta
	_said -= delta
	var t := minf(_time / 0.6, 1.0)
	global_position = _from.lerp(_to, t)
	global_position.y = lerpf(_from.y, _to.y, t * t) + 1.6 * t * (1.0 - t)
	_model.rotation.y += delta * 1.2
	_model.position.y = 0.3 + sin(_time * 2.4) * 0.05
	if t < 1.0:
		return
	if before < 0.6:
		Effects.play(get_parent() as Node3D, global_position, Effects.bonk(), 2.2, -14.0)
	for body in get_overlapping_bodies():
		if body is Player:
			_give(body)
			return


func _give(player: Player) -> void:
	if Food.give(player, title, amount) == 0:
		if _said <= 0.0:
			player.notice.emit("No room for more %s" % title)
		_said = 1.5
		return
	player.notice.emit("+%d %s" % [amount, title])
	Effects.play(get_parent() as Node3D, global_position, Effects.click(), 0.8, 2.0)
	queue_free()
