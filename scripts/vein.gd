class_name Vein
extends StaticBody3D
## A lump in the rock face with a few heavy blocks in it. Enough blows with the
## pickaxe free one block; once empty it slowly fills up again.

@export var kind := Cargo.Kind.STONE
@export_range(1, 5) var blocks := 3
@export_range(1, 10) var blows := 4
## Seconds until an empty vein has new blocks. 0 is never.
@export var refill := 40.0
@export var radius := 1.1

## Blocks still in the rock.
var left := 0

var _blows := 0
var _lumps: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group(&"veins")
	add_to_group(&"no_climb")
	collision_layer = Cargo.SOLID
	var bed := MeshInstance3D.new()
	bed.mesh = Cargo.lump(int(global_position.x * 7.0 + global_position.z), Vector3(radius * 1.9, 1.5, radius * 1.9))
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.30, 0.36, 0.50)
	bed.material_override = rock
	add_child(bed)
	var ball := CylinderShape3D.new()
	ball.radius = radius * 0.95
	ball.height = 2.4
	var shape := CollisionShape3D.new()
	shape.shape = ball
	add_child(shape)
	for i in blocks:
		var block := MeshInstance3D.new()
		block.mesh = Cargo.lump(i * 31 + 5, Vector3.ONE * Cargo.SIZE * 1.1)
		block.material_override = Cargo.material(kind)
		var a := lerpf(-0.9, 0.9, (i + 0.5) / blocks)
		block.position = Vector3(sin(a) * radius * 0.85, 0.35 + 0.5 * (i % 2), cos(a) * radius * 0.85)
		add_child(block)
		_lumps.append(block)
	left = blocks


func strike(player: Player) -> void:
	if left == 0:
		return
	_blows += 1
	var block := _lumps[left - 1]
	var at := block.global_position
	var out := (player.global_position - at) * Vector3(1, 0, 1)
	out = out.normalized()
	var stage := player.get_parent() as Node3D
	Effects.burst(stage, at + out * 0.4, out + Vector3.UP * 0.6, 9, 5.0, 0.045, Cargo.COLORS[kind], 0.5)
	Effects.star(stage, at + out * 0.45, 0.35)
	# Every blow sounds a little higher, so you hear that it is about to come loose.
	Effects.play(stage, at, Effects.clang(), 0.7 + 0.14 * _blows, -3.0)
	player.jolted.emit(0.2)
	block.position += to_local(at + out * 0.07) - to_local(at)
	block.rotation += Vector3(0.05, 0.12, -0.08)
	if _blows >= blows:
		_free(block, out, stage, player)


func _free(block: MeshInstance3D, out: Vector3, stage: Node3D, player: Player) -> void:
	_blows = 0
	left -= 1
	block.visible = false
	var cargo := Cargo.create(kind)
	stage.add_child(cargo)
	var aside := out.rotated(Vector3.UP, [-0.9, 0.9].pick_random())
	cargo.break_loose(stage, block.global_position + out * 0.5 + Vector3.UP * 0.3, aside * 2.4 + Vector3.UP * 2.2)
	Effects.play(stage, block.global_position, Effects.boom(), 1.7, -8.0)
	player.jolted.emit(0.4)
	if left == 0 and refill > 0.0:
		get_tree().create_timer(refill, false).timeout.connect(_fill)


func _fill() -> void:
	left = blocks
	for block in _lumps:
		block.visible = true
		block.scale = Vector3.ONE * 0.1
		create_tween().tween_property(block, "scale", Vector3.ONE, 0.6)
