class_name MillAcid
extends Node3D
## What a green egg leaves: a splash that hurts everything near it at once, and a pool that
## goes on burning for a while. Both are drawn as wide as they reach.

const LASTS := 6.0
const POOL := 2.7
## The pool bites him this often, and takes this much.
const EVERY := 1.1
const STING := 12.0
const COLOR := Color(0.62, 0.90, 0.12)

var player: Player
var _age := 0.0
var _next := EVERY
var _pool: MeshInstance3D


## A flat, uneven spot on the ground.
static func puddle(radius: float, seeded := 0) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 16
	for ring: Array in [[1.0, 0.05, COLOR.darkened(0.3)], [0.8, 0.06, COLOR]]:
		for i in SIDES:
			tool.set_color(ring[2])
			tool.add_vertex(Vector3(0, ring[1], 0))
			for k: int in [i, i + 1]:
				var out: float = radius * ring[0] * (0.88 + 0.12 * sin(k % SIDES * 2.4 + seeded))
				tool.add_vertex(Vector3(cos(TAU * k / SIDES) * out, ring[1], sin(TAU * k / SIDES) * out))
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.vertex_color_use_as_albedo = true
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	part.material_override = wet
	part.set_meta(&"no_look", true)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _ready() -> void:
	_pool = puddle(POOL, 5)
	_pool.scale = Vector3(0.2, 1, 0.2)
	add_child(_pool)
	create_tween().tween_property(_pool, "scale", Vector3.ONE, 0.14)
	var stage := get_parent() as Node3D
	for i in 10:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 10.0)
		Effects.burst(stage, global_position + Vector3.UP * 0.6, out + Vector3.UP * 0.9, 9, 6.5, 0.13, [COLOR, COLOR.darkened(0.25)][i % 2], 0.8)
	Effects.play(stage, global_position, DuelSounds.spit(), 0.5, 5.0)
	Effects.play(stage, global_position, Effects.splat(), 0.6, 5.0)
	if _reaches(player, MillEgg.SPLASH, Player.HALF_HEIGHT):
		player.take_bite(global_position, MillEgg.BURN)
	for other: Node in stage.get_children():
		if other is MillEgg and (other as MillEgg).is_whole() and _reaches(other, MillEgg.SPLASH, 0.0):
			(other as MillEgg).take_hit(global_position, 1, 0.0)
	_burn_spiders(MillEgg.SPLASH, 3)


## Not through a floor.
func _reaches(who: Node3D, far: float, foot: float) -> bool:
	var to := who.global_position - global_position
	return Vector2(to.x, to.z).length() < far and absf(to.y - foot) < 1.6


func _burn_spiders(far: float, legs: int) -> void:
	for spider: Node in get_tree().get_nodes_in_group(&"enemies"):
		if spider is DuelSpider and _reaches(spider, far, 0.0):
			(spider as DuelSpider).take_hit(global_position, legs * (spider as DuelSpider).leg_worth, 0.0)


func _physics_process(delta: float) -> void:
	_age += delta
	_next -= delta
	if randf() < delta * 9.0:
		var at := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf() * POOL * 0.8
		Effects.burst(get_parent() as Node3D, global_position + at, Vector3.UP, 3, 1.4, 0.07, COLOR, 0.5)
	if _next <= 0.0 and _reaches(player, POOL, Player.HALF_HEIGHT) and player.is_on_floor():
		_next = EVERY
		player.take_bite(global_position, STING)
	if _age > LASTS:
		set_physics_process(false)
		var end := create_tween()
		end.tween_property(_pool, "scale", Vector3(0.01, 1, 0.01), 0.6)
		end.tween_callback(queue_free)
