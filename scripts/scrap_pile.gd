class_name ScrapPile
extends Area3D
## Rusty iron that lies about. Walk over it to pick it up.

const GOODS := BasinGoods.SCRAP

var amount := 1

var _glint: MeshInstance3D
var _time := randf() * 5.0
var _said := 0.0


func _init(at := Vector3.ZERO, how_much := 1) -> void:
	position = at
	amount = how_much


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	(shape.shape as SphereShape3D).radius = 1.15
	shape.position.y = 0.6
	add_child(shape)
	for i in mini(amount, 6):
		var piece := BasinGoods.builder(GOODS).part(self)
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		piece.position = way * (0.0 if i == 0 else 0.26 + 0.06 * i) + Vector3.UP * 0.02
		piece.rotation.y = i * 1.9
		piece.scale = Vector3.ONE * 1.35
	_glint = BasinBuildings.glow(self, Vector3(0.1, 0.42, 0.05), Vector3.ONE * 0.1, Color(1.0, 0.8, 0.45))


func _process(delta: float) -> void:
	_time += delta
	# A spark now and then, to be seen from far away.
	var spark := pow(maxf(sin(_time * 2.2), 0.0), 8.0)
	_glint.scale = Vector3.ONE * maxf(spark * 1.8, 0.001)
	_glint.rotation = Vector3(_time, _time * 1.3, 0.8)


func _physics_process(delta: float) -> void:
	_said -= delta
	for body in get_overlapping_bodies():
		if body is Player:
			_give(body)
			return


func _give(player: Player) -> void:
	var got := BasinGoods.give(player, GOODS, amount)
	if got == 0:
		if _said <= 0.0:
			player.notice.emit("No room for more %s" % GOODS)
			_said = 1.5
		return
	player.notice.emit("+%d %s" % [got, GOODS])
	Effects.play(get_parent(), global_position, Effects.clang(), 1.5, -6.0)
	amount -= got
	if amount <= 0:
		queue_free()
