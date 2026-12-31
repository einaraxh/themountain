class_name MillNest
extends SpiderNest
## A nest that sleeps until he is near. It stirs first, faster the nearer he is, and
## settles down again if he backs off in time. Awake it sends spiders over the floor and
## out onto the walls. How hard they press depends on how many nests are awake: that is
## counted by the map, in `pressure`. The nests form a cluster: the ones at the edge feed
## the big one in the middle, which heals faster than an axe can cut while enough of them
## live. A dead nest leaves a husk, which spiders from a living neighbour can rebuild.

signal woke
signal slept
signal rebuilt

## Straight through the air, so height counts.
const REACH := 19.0
## Seconds to wake up when he is at the edge of its reach, and right beside it.
const WAKING := Vector2(2.6, 0.7)
## And to fall asleep again.
const SETTLING := 6.0
## By how many are awake: seconds between two spiders from one nest.
const PAUSES: Array[float] = [5.5, 5.5, 4.0, 2.5]
## And how many of its own a nest has out at most.
const MOST: Array[int] = [3, 4, 5, 6]
const MOST_ON_FLOOR := 2
const MOST_ON_WALLS := 4

## A large spider takes this many points of damage, bites for this much, and there is only
## ever one of them.
const LARGE_HEALTH := 15
const LARGE_BITE := 12.0

const HEALTH := 40
const HEART_HEALTH := 80
## Health per second the big one gets from each nest that feeds it. The axe takes about 11.
const FEEDING := 2.0
## For every so much damage a nest takes, spiders pour out of it at once.
const ALARM := 15

## How many nests are awake.
static var pressure := 0

var awake := false
## The big one in the middle, and for that one the nests that feed it.
var heart := false
var feeders: Array[MillNest] = []
var neighbours: Array[MillNest] = []
var _stir := 0.0
var _fed := 0.0
var _size := 1.0
var _hurt := 0
var _solid: StaticBody3D
var _husk: MeshInstance3D


func _ready() -> void:
	super()
	iron = 0
	wake_range = REACH
	full_health = HEART_HEALTH if heart else HEALTH
	health = full_health
	_solid = find_children("*", "StaticBody3D", true, false)[0]
	if heart:
		extra_height = 2.0
		_size = 2.3
		(_solid.get_child(0) as CollisionShape3D).scale = Vector3(1.6, 1.8, 1.6)
	var rest := BasinBuilder.new(5).use(BasinPaint.SNOW, Color(0.40, 0.39, 0.34), Color(0.50, 0.49, 0.42))
	for i in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		rest.beam(way * 0.35 + Vector3.UP * 0.25, way * 1.7, 0.08)
		rest.lump(way * 0.6 + Vector3.UP * 0.12, Vector3(0.5, 0.25, 0.4), i)
	_husk = rest.part(self)
	_husk.visible = false
	_people_the_walls.call_deferred()


func mob_state_name() -> String:
	return "Awake" if awake else "Dormant"


func _physics_process(delta: float) -> void:
	if health <= 0:
		return
	if heart:
		_feed(delta)
	var away := player.global_position.distance_to(global_position)
	var near := away < REACH and player.health > 0.0
	if near:
		_stir = minf(_stir + delta / lerpf(WAKING.y, WAKING.x, away / REACH), 1.0)
	else:
		_stir = maxf(_stir - delta / SETTLING, 0.0)
	_time += delta * (1.0 + 5.0 * _stir)
	var pulse := 1.0 + (0.02 + 0.09 * _stir) * sin(_time * 2.6)
	shaky.scale = Vector3(pulse, 2.0 - pulse, pulse) * _size
	if not awake and _stir >= 1.0:
		awake = true
		_wait = 0.4
		Effects.burst(get_tree().current_scene, global_position + Vector3.UP, Vector3.UP, 20, 4.0, 0.08, chips, 0.9)
		Effects.play(get_tree().current_scene, global_position, Effects.splat(), 0.5, 2.0)
		for spider in _alive_brood():
			spider.alert()
		woke.emit()
	elif awake and _stir <= 0.0:
		awake = false
		slept.emit()
	if not awake or not near:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = PAUSES[clampi(pressure, 0, PAUSES.size() - 1)] * randf_range(0.8, 1.2)
		_hatch()


func _hatch() -> void:
	var walls := 0
	var brood := _alive_brood()
	for spider in brood:
		if spider is MillSpider and (spider as MillSpider).is_on_the_wall():
			walls += 1
	if brood.size() >= _most(MOST[clampi(pressure, 0, MOST.size() - 1)]):
		return
	var on_floor := brood.size() - walls
	_count += 1
	if walls < MOST_ON_WALLS and (_count % 2 == 0 or on_floor >= MOST_ON_FLOOR):
		_on_a_wall(true)
	else:
		_over_the_floor()


## The big one has fewer spiders the less it is fed.
func _most(usual: int) -> int:
	return mini(usual, 1 + fed_by()) if heart else usual


## One stroke is enough for most of them while a single nest is awake.
func _over_the_floor() -> void:
	var body := SPIDER.instantiate() as Node
	body.set_script(MillSpider)
	var spider := body as MillSpider
	spider.on_the_floor = true
	var large := _count % 7 == 0 and pressure > 1 and not _a_large_one_lives()
	spider.toughness = 4 if large else 1 if randf() < (0.65 if pressure < 2 else 0.35) else 3 if pressure > 2 and randf() < 0.4 else 2
	spider.hit_points = LARGE_HEALTH if large else spider.toughness * 5
	spider.prey = player
	spider.notice_range = 17.0
	spider.home = global_position
	spider.leash = REACH + 9.0
	spider.finds_paths = true
	var way := ((player.global_position - global_position) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.9, 0.9))
	spider.position = global_position + way * 1.5 + Vector3.UP * 0.4
	get_tree().current_scene.add_child(spider)
	if large:
		spider.bite_for(LARGE_BITE)
	_brood.append(spider)
	spider.alert()
	# The more nests are awake, the less they hesitate.
	spider._dither_left *= [1.0, 1.0, 0.4, 0.0][clampi(pressure, 0, 3)]
	spider._circle_left *= [1.0, 1.0, 0.6, 0.15][clampi(pressure, 0, 3)]
	Effects.play(get_tree().current_scene, global_position, Effects.splat(), 1.7, -8.0)


func _a_large_one_lives() -> bool:
	return get_tree().get_nodes_in_group(&"enemies").any(func(enemy: Node) -> bool:
		return enemy is MillSpider and (enemy as MillSpider).toughness == 4)


## A few hang about on the walls round it from the start.
func _people_the_walls() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if health <= 0:
		return
	for i in 2:
		_on_a_wall(false)


## Out onto one of the walls near it. Without any, over the floor.
func _on_a_wall(now: bool) -> void:
	var space := get_world_3d().direct_space_state
	var spots: Array[Dictionary] = []
	for i in 16:
		var from := global_position + Vector3.UP * randf_range(1.5, 4.0)
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		var ray := PhysicsRayQueryParameters3D.create(from, from + way * 13.0, MillSpider.HOLDS)
		var hit := space.intersect_ray(ray)
		if hit and absf(hit.normal.y) < 0.5 and not is_ancestor_of(hit.collider) and hit.position.distance_to(from) > 1.5:
			spots.append(hit)
	if spots.is_empty():
		if now:
			_over_the_floor()
		return
	var spot: Dictionary = spots.pick_random()
	var spider := SPIDER.instantiate() as Node
	spider.set_script(MillSpider)
	var crawler := spider as MillSpider
	crawler.toughness = 1 if randf() < 0.6 else 2
	crawler.hit_points = crawler.toughness * 5
	crawler.prey = player
	crawler.home = global_position
	crawler.leash = REACH + 9.0
	crawler.finds_paths = true
	crawler.normal = spot.normal
	crawler.position = spot.position + spot.normal * 0.05
	get_tree().current_scene.add_child(crawler)
	_brood.append(crawler)
	if now:
		crawler.wake()


func _alive_brood() -> Array[Spider]:
	_brood = _brood.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_in_group(&"enemies"))
	return _brood


## How many still feed it.
func fed_by() -> int:
	return feeders.filter(func(nest: MillNest) -> bool: return nest.health > 0).size()


## It swells and heals on what comes along the threads, and shrinks with every one lost.
func _feed(delta: float) -> void:
	var count := fed_by()
	_size = move_toward(_size, 1.0 + 1.3 * count / maxi(feeders.size(), 1), delta * 0.4)
	if health >= full_health:
		return
	_fed += FEEDING * count * delta
	if _fed >= 1.0:
		var gain := mini(floori(_fed), full_health - health)
		_fed -= floorf(_fed)
		health += gain
		if randf() < 0.12:
			Effects.burst(get_tree().current_scene, global_position + Vector3.UP * 1.6, Vector3.UP, 4, 1.8, 0.09, chips, 0.7)


func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, kind := 0) -> void:
	if health <= 0:
		return
	_hurt += damage
	super(from, damage, knockback, swing, kind)
	if health > 0 and _hurt >= (ALARM * 2 if heart else ALARM):
		_hurt = 0
		_stir = 1.0
		for i in 2:
			if _alive_brood().size() < _most(MOST[-1]):
				_over_the_floor()


## They live off the nest, and wither from it and outwards as it bursts. The husk stays.
func _come_apart(from: Vector3) -> void:
	var stage := get_tree().current_scene as Node3D
	for i in 4:
		Effects.burst(stage, global_position + Vector3(randf_range(-0.5, 0.5), 0.4 + i * 0.25, randf_range(-0.5, 0.5)) * _size, global_position - from + Vector3.UP * 2.0, 16, 4.5, 0.1, [chips, Color(0.86, 0.86, 0.78)][i % 2], 1.1)
	Effects.play(stage, global_position, Effects.splat(), 0.6, 3.0)
	for spider in _alive_brood():
		(spider as MillSpider).shrivel(0.1 + spider.global_position.distance_to(global_position) * 0.03)
	_brood.clear()
	_leave_a_husk()
	gone.emit()


## Dead from the start, in a saved game.
func perish_quietly() -> void:
	health = 0
	remove_from_group(&"enemies")
	_leave_a_husk()


func _leave_a_husk() -> void:
	shaky.visible = false
	_husk.visible = true
	_solid.collision_layer = 0
	_stir = 0.0
	awake = false


## How far along the rebuilding is, from 0 to 1. The sack swells up from the husk.
func mend(share: float) -> void:
	shaky.visible = share > 0.0
	shaky.scale = Vector3(1.0, 0.7, 1.0) * maxf(share, 0.05) * 0.9


func adopt(spider: MillSpider) -> void:
	spider.home = global_position
	_brood.append(spider)


## Back, but weaker than before.
func rebuild() -> void:
	health = full_health / 2
	_husk.visible = false
	shaky.visible = true
	_solid.collision_layer = 4
	_hurt = 0
	_wait = 2.0
	add_to_group(&"enemies")
	rebuilt.emit()
	_people_the_walls()


## A spider of its own for a walk along a thread.
func send(thread: MillThread, backwards: bool) -> MillSpider:
	var body := SPIDER.instantiate() as Node
	body.set_script(MillSpider)
	var spider := body as MillSpider
	spider.toughness = 2
	spider.hit_points = 10
	spider.prey = player
	spider.home = global_position
	spider.leash = REACH + 9.0
	spider.finds_paths = true
	spider.on_the_floor = true
	spider.position = thread.at(1.0 if backwards else 0.0)
	get_tree().current_scene.add_child(spider)
	spider.walk_thread(thread, backwards)
	return spider


func recover() -> void:
	if health <= 0:
		return
	super()
	_stir = 0.0
	if awake:
		awake = false
		slept.emit()
	_people_the_walls()
