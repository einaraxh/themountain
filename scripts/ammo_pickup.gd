class_name AmmoPickup
extends Area3D
## Shells or powder lying around. Walk over it to pick it up.

signal taken

const Food := preload("res://scripts/food.gd")

enum Kind { SHELLS, POWDER }

@export var kind := Kind.SHELLS
@export var amount := 4

var _time := randf() * TAU
var _full_said := 0.0

@onready var _goods := Node3D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.1
	shape.shape = ball
	shape.position.y = 0.6
	add_child(shape)
	add_child(_goods)
	if kind == Kind.SHELLS:
		_build_shells(_goods)
	else:
		_build_keg(_goods)
	_build_ring()


func _physics_process(delta: float) -> void:
	_full_said -= delta
	for body in get_overlapping_bodies():
		if body is Player:
			_give(body)
			return


func _process(delta: float) -> void:
	_time += delta
	_goods.rotation.y = _time * 1.2
	_goods.position.y = 0.45 + sin(_time * 2.5) * 0.08


func _give(player: Player) -> void:
	var gun: Gun = player.shotgun if kind == Kind.SHELLS else player.gun
	var got := gun.add_ammo(amount)
	if got == 0:
		if _full_said <= 0.0:
			player.notice.emit("No room for more %s" % gun.ammo_name)
		_full_said = 1.0
		return
	player.notice.emit("+%d %s" % [got, gun.ammo_name])
	Effects.play(get_parent(), global_position, Effects.clang(), 1.7, -8.0)
	taken.emit()
	queue_free()


## What a kind of ammo looks like, for its picture in the pack.
static func model(ammo_name: String) -> Node3D:
	if Food.has(ammo_name):
		return Food.model(ammo_name)
	if BasinGoods.has(ammo_name):
		return BasinGoods.model(ammo_name)
	var goods := Node3D.new()
	if ammo_name == "powder":
		_build_keg(goods)
	else:
		_build_shells(goods)
	return goods


static func _build_shells(goods: Node3D) -> void:
	for i in 4:
		var x := (i % 2 - 0.5) * 0.24
		var z := (i / 2 - 0.5) * 0.24
		_can(goods, Vector3(x, 0.08, z), 0.09, 0.36, Color(0.82, 0.16, 0.13))
		_can(goods, Vector3(x, -0.13, z), 0.1, 0.1, Color(0.95, 0.7, 0.25))


static func _build_keg(goods: Node3D) -> void:
	_can(goods, Vector3.ZERO, 0.24, 0.5, Color(0.5, 0.32, 0.18))
	for y: float in [-0.17, 0.17]:
		_can(goods, Vector3(0, y, 0), 0.255, 0.07, Color(0.2, 0.2, 0.24))
	_can(goods, Vector3(0, 0.28, 0), 0.06, 0.08, Color(0.95, 0.7, 0.25))


static func _can(goods: Node3D, at: Vector3, radius: float, height: float, color: Color) -> void:
	var can := CylinderMesh.new()
	can.top_radius = radius
	can.bottom_radius = radius
	can.height = height
	can.radial_segments = 9
	can.rings = 0
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.35
	var part := MeshInstance3D.new()
	part.mesh = can
	part.material_override = paint
	part.position = at
	goods.add_child(part)


## A warm ring on the ground, so it can be spotted from the other side of the cavern.
func _build_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.64
	torus.rings = 20
	torus.ring_segments = 4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.35, 0.25) if kind == Kind.SHELLS else Color(1.0, 0.75, 0.3)
	glow.disable_fog = true
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = glow
	ring.scale.y = 0.3
	ring.position.y = 0.05
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
