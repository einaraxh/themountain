@tool
extends Node3D
## An apple tree. The apples hang too high for the dwarf, so he throws his son into the crown:
## the boy shakes them loose and falls out after them. New ones grow after a while.

const Food := preload("res://scripts/food.gd")
const Lumps := preload("res://scripts/lump_mesh.gd")
const Drop := preload("res://scripts/food_drop.gd")
const Target := preload("res://scripts/boy_target.gd")

@export_range(1, 8) var apples := 5
## Seconds until there are new apples.
@export var regrow := 180.0

const BARK := Color(0.40, 0.29, 0.21)
const LEAF := Color(0.36, 0.52, 0.20)
const CROWN := 3.5

var _crown := Node3D.new()
var _fruit: Array[Node3D] = []
var _wait := 0.0
var _shaking := false


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		set_process(false)
		return
	var body := StaticBody3D.new()
	body.add_to_group(&"no_climb")
	var shape := CollisionShape3D.new()
	var pole := CylinderShape3D.new()
	pole.radius = 0.3
	pole.height = 2.6
	shape.shape = pole
	shape.position.y = 1.3
	body.add_child(shape)
	add_child(body)
	Target.make(self, Vector3(0, CROWN + 0.2, 0), _offer, _catch, CROWN - 0.6)


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(position.x), roundi(position.z)))
	var made := Lumps.new(rng.randi())
	var fork := Vector3(rng.randf_range(-0.2, 0.2), 1.75, rng.randf_range(-0.2, 0.2))
	made.bar(Vector3(0, -0.3, 0), fork, 0.30, 0.20, BARK, 7)
	var leaves := Lumps.new(rng.randi())
	leaves.lump(Transform3D(Basis.IDENTITY, Vector3(0, CROWN + 0.35, 0)), Vector3(1.35, 0.95, 1.35), LEAF.lightened(0.06), 0.09, 9, 6)
	var turn := rng.randf() * TAU
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / 5.0)
		var at := out * rng.randf_range(1.15, 1.4) + Vector3.UP * (CROWN - rng.randf_range(0.15, 0.5))
		made.bar(fork - Vector3.UP * 0.1, at, 0.12, 0.05, BARK, 5)
		leaves.lump(Transform3D(Basis(Vector3.UP, i), at), Vector3(1.0, 0.72, 1.0) * rng.randf_range(0.9, 1.12), LEAF.darkened(0.03 * i), 0.1, 8, 5)
	made.add_to(self)
	leaves.add_to(_crown)
	add_child(_crown)
	for i in apples:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (i + 0.5) / apples)
		var fruit := Food.model(Food.APPLE)
		fruit.scale = Vector3.ONE * 1.35
		fruit.position = out * rng.randf_range(1.45, 1.8) + Vector3.UP * (CROWN - rng.randf_range(0.7, 0.95))
		_crown.add_child(fruit)
		_fruit.append(fruit)


func _process(delta: float) -> void:
	if _wait <= 0.0:
		return
	_wait -= delta
	if _wait <= 0.0:
		for fruit in _fruit:
			fruit.show()
			var full := fruit.scale
			fruit.scale = full * 0.05
			fruit.create_tween().tween_property(fruit, "scale", full, 1.5)


func has_apples() -> bool:
	return _wait <= 0.0 and not _shaking


func _offer() -> String:
	return "throw him into the apple tree" if has_apples() else ""


func _catch(boy: Son) -> void:
	_shaking = true
	boy.hang_in(_crown, Vector3(0, CROWN + 0.95, 0))
	Effects.play(self, boy.global_position, Effects.swish(), 0.5, 6.0)
	var shake := create_tween()
	for i in 6:
		shake.tween_property(_crown, "rotation", Vector3(0.05, 0, 0.08) * (1.0 if i % 2 == 0 else -1.0), 0.09)
		if i % 2 == 1:
			shake.tween_callback(_let_fall.bind(i / 2))
	shake.tween_property(_crown, "rotation", Vector3.ZERO, 0.12)
	shake.tween_callback(_done.bind(boy))


## A third of them at a time.
func _let_fall(turn: int) -> void:
	Effects.play(self, to_global(Vector3(0, CROWN, 0)), Effects.swish(), 0.6, 4.0)
	Effects.burst(get_parent() as Node3D, to_global(Vector3(0, CROWN - 0.4, 0)), Vector3.DOWN, 9, 1.6, 0.05, LEAF, 0.9)
	for i in range(turn, _fruit.size(), 3):
		var fruit := _fruit[i]
		fruit.hide()
		var at := fruit.global_position
		var out := (at - global_position) * Vector3(1, 0, 1)
		Drop.drop(get_parent() as Node3D, Food.APPLE, at, global_position + out.normalized() * randf_range(1.7, 2.4))


func _done(boy: Son) -> void:
	_shaking = false
	_wait = regrow
	# On the side his father stands on, clear of the trunk.
	var side := (boy.player.global_position - global_position) * Vector3(1, 0, 1)
	side = side.normalized() if side.length() > 0.2 else Vector3.BACK
	boy.fall_from(global_position + side * 1.1 + Vector3.UP * (CROWN - 0.9))
