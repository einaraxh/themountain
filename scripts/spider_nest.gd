class_name SpiderNest
extends Choppable
## A sack of eggs in a cradle of web. As long as it stands, new spiders crawl out of it
## when the dwarf is near. It is worth emptying: spiders collect iron.

signal gone

## How far from the nest its spiders will follow him.
const LEASH := 24.0
const SPIDER := preload("res://scenes/spider.tscn")

var player: Player
## How many of its own are about at most, and the pause between them.
var most := 3
var pause := 7.0
## Every so many are big ones.
var big_every := 4
var iron := 2
var wake_range := 15.0

var _wait := 1.0
var _count := 0
var _brood: Array[Spider] = []
var _time := randf() * 9.0


func _ready() -> void:
	full_health = 30
	soft = true
	chips = Color(0.62, 0.78, 0.30)
	super()
	remove_from_group(&"choppable")
	add_to_group(&"enemies")
	extra_height = 0.9
	var sack := BasinBuilder.new(roundi(absf(position.x)) + 1).use(BasinPaint.SNOW, Color(0.80, 0.80, 0.72), Color(0.92, 0.92, 0.86))
	sack.lump(Vector3(0, 0.62, 0), Vector3(0.95, 1.0, 0.95))
	for i in 7:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0 + 0.2)
		sack.beam(way * 0.6 + Vector3.UP * 1.0, way * 1.9 + Vector3.DOWN * 0.1, 0.07)
		sack.use(BasinPaint.SNOW, Color(0.78, 0.74, 0.58))
		sack.lump(way * randf_range(0.85, 1.05) + Vector3.UP * 0.2, Vector3.ONE * randf_range(0.3, 0.42), i)
		sack.use(BasinPaint.SNOW, Color(0.80, 0.80, 0.72), Color(0.92, 0.92, 0.86))
	shaky = sack.part(self)
	for spot: Vector3 in [Vector3(0.5, 0.95, 0.62), Vector3(-0.55, 0.7, 0.68), Vector3(0.1, 0.55, 0.92), Vector3(-0.8, 0.8, -0.3), Vector3(0.75, 0.6, -0.5)]:
		BasinBuildings.glow(shaky, spot, Vector3.ONE * 0.14, Color(0.70, 0.95, 0.35))
	var holder := Node3D.new()
	add_child(holder)
	BasinBuilder.solid(holder, [[Vector3(0, 0.7, 0), Vector3(1.3, 1.4, 1.3)]])


func _physics_process(delta: float) -> void:
	_time += delta
	var pulse := 1.0 + 0.03 * sin(_time * 2.6)
	shaky.scale = Vector3(pulse, 2.0 - pulse, pulse)
	if health <= 0 or player.health <= 0.0 or player.global_position.distance_to(global_position) > wake_range or absf(player.global_position.y - global_position.y) > 6.0:
		return
	_wait -= delta
	_brood = _brood.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_in_group(&"enemies"))
	if _wait <= 0.0 and _brood.size() < most:
		_wait = pause
		_hatch()


func _hatch() -> void:
	_count += 1
	var spider := SPIDER.instantiate() as Spider
	var big := big_every > 0 and _count % big_every == 0
	spider.toughness = 4 if big else 2
	spider.hit_points = 20 if big else 10
	spider.prey = player
	spider.notice_range = 17.0
	spider.home = global_position
	spider.leash = LEASH
	var way := (player.global_position - global_position) * Vector3(1, 0, 1)
	way = way.normalized().rotated(Vector3.UP, randf_range(-0.9, 0.9))
	spider.position = global_position + way * 1.7 + Vector3.UP * 0.4
	get_tree().current_scene.add_child(spider)
	_brood.append(spider)
	Effects.burst(get_tree().current_scene, global_position + way + Vector3.UP * 0.5, way + Vector3.UP, 8, 2.5, 0.06, chips, 0.6)
	Effects.play(get_tree().current_scene, global_position, Effects.splat(), 1.7, -8.0)


## After a defeat it has had time to heal.
func recover() -> void:
	if health > 0:
		health = full_health
	for spider in _brood:
		if is_instance_valid(spider):
			spider.queue_free()
	_brood.clear()
	_wait = 2.5


func take_blast(from: Vector3, _kind := 0, _swing := 0.0) -> void:
	take_hit(from, health, 0.0)


func _come_apart(from: Vector3) -> void:
	var stage := get_tree().current_scene as Node3D
	for i in 4:
		Effects.burst(stage, global_position + Vector3(randf_range(-0.5, 0.5), 0.4 + i * 0.25, randf_range(-0.5, 0.5)), global_position - from + Vector3.UP * 2.0, 16, 4.5, 0.1, [chips, Color(0.86, 0.86, 0.78)][i % 2], 1.1)
	Effects.play(stage, global_position, Effects.splat(), 0.6, 3.0)
	if iron > 0:
		stage.add_child(ScrapPile.new(global_position, iron))
	# Without the nest they do not last long.
	for spider: Variant in _brood:
		if is_instance_valid(spider) and spider.is_in_group(&"enemies"):
			var end := (spider as Spider).create_tween()
			end.tween_interval(randf_range(0.3, 1.4))
			end.tween_callback((spider as Spider).take_blast.bind(from, Splatter.Kind.CHOP))
	gone.emit()
	queue_free()
