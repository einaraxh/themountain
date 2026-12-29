class_name SmallEgg
extends Node3D
## A small white egg on the ground, in a rag of silk. It snaps when he hits it or comes
## within reach of it, or when a soldier charges through it, and a small spider is there at once.
## The axe goes for it only while no spider is near him. The wide slash takes it anyway.

## Its middle, and which way the spider is thrown: away from him.
signal hatched(at: Vector3, away: Vector3)

const SHELL := Color(0.90, 0.89, 0.85)
const SILK := Color(0.80, 0.82, 0.85)
const GROUP := &"small_eggs"
## It hatches when he is this near, about an arm's length.
const TOUCH := 1.2
## Seconds the silk is left lying after it.
const SILK_STAYS := 5.0
## Nearer than this, a spider is more important to the axe.
const SPIDER_NEAR := 5.0

var player: Player
var health := 1
var toughness := 1
var extra_height := -0.45
var _shell: Node3D
var _size := 1.0
var _sunk := 0.0
var _time := randf() * 9.0
var _silk: MeshInstance3D


func _ready() -> void:
	add_to_group(GROUP)
	_shell = Node3D.new()
	add_child(_shell)
	# No two alike: size, how it leans, and how deep it has sunk in.
	_size = randf_range(0.72, 1.08)
	_sunk = randf_range(-0.02, 0.09)
	_shell.rotation = Vector3(randf_range(-0.42, 0.42), randf() * TAU, randf_range(-0.42, 0.42))
	var ball := SphereMesh.new()
	ball.radius = 0.25
	ball.height = 0.56
	ball.radial_segments = 8
	ball.rings = 4
	_part(_shell, ball, Vector3.UP * 0.24, Vector3.ZERO, SHELL)
	_silk = _rag()
	add_child(_silk)
	_shell.scale = Vector3.ONE * 0.1
	create_tween().tween_property(_shell, "scale", Vector3.ONE * _size, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Torn silk round its foot, draped from the shell down to the ground.
func _rag() -> MeshInstance3D:
	const SIDES := 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for ring in 3:
		var points := PackedVector3Array()
		for i in SIDES:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SIDES)
			var out: float = [0.20, 0.27, randf_range(0.29, 0.40)][ring] * _size
			var high: float = [randf_range(0.10, 0.17), randf_range(0.03, 0.07), 0.012][ring]
			points.append(way * out + Vector3.UP * high)
		rings.append(points)
	for ring in 2:
		for i in SIDES:
			var j := (i + 1) % SIDES
			for v: Vector3 in [rings[ring][i], rings[ring + 1][i], rings[ring + 1][j], rings[ring][i], rings[ring + 1][j], rings[ring][j]]:
				tool.add_vertex(v)
	tool.generate_normals()
	var rag := MeshInstance3D.new()
	rag.mesh = tool.commit()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = SILK
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	rag.material_override = paint
	return rag


func _part(on: Node3D, mesh: Mesh, at: Vector3, turn: Vector3, color: Color) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.08
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	part.rotation = turn
	on.add_child(part)


func is_whole() -> bool:
	return health > 0


func _physics_process(delta: float) -> void:
	_time += delta
	_shell.position.y = -_sunk + 0.012 * sin(_time * 3.0)
	var to := player.global_position + Vector3.DOWN * Player.HALF_HEIGHT - global_position
	if Vector2(to.x, to.z).length() < TOUCH and absf(to.y) < 0.6 and not player.busy:
		crack(player.global_position)
		return
	var alone := true
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		if enemy.global_position.distance_to(player.global_position) < SPIDER_NEAR:
			alone = false
	if alone:
		add_to_group(&"choppable")
	else:
		remove_from_group(&"choppable")


func take_hit(from: Vector3, _damage: int, _knockback: float, _swing := 0.0, _kind := 0) -> void:
	crack(from)


func take_blast(from: Vector3, _kind := 0, _swing := 0.0) -> void:
	crack(from)


func crack(_from: Vector3) -> void:
	if not is_whole():
		return
	health = 0
	remove_from_group(&"choppable")
	remove_from_group(GROUP)
	var stage := get_parent() as Node3D
	var at := global_position + Vector3.UP * 0.25
	var away := (global_position - player.global_position) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.05 else Vector3.BACK.rotated(Vector3.UP, player.visual.rotation.y + PI)
	Effects.burst(stage, at, away + Vector3.UP, 16, 7.0, 0.05, SHELL, 0.55)
	Effects.burst(stage, at, Vector3.UP, 6, 3.0, 0.09, SHELL, 0.7)
	Effects.play(stage, at, DuelSounds.snap(), randf_range(0.94, 1.1), 5.0)
	_silk.reparent(stage)
	var end := _silk.create_tween()
	end.tween_interval(SILK_STAYS)
	end.tween_property(_silk, "position:y", -0.3, 1.0)
	end.tween_callback(_silk.queue_free)
	queue_free()
	hatched.emit(global_position, away)
