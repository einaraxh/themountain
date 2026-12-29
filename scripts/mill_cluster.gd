class_name MillCluster
extends Node3D
## The fight in the sawmill, without the map round it: a cluster of nests at different
## heights. The big nest in the middle lives off the seven round it, and cannot be cut down
## while many of them feed it. When he is away, spiders walk along the threads and rebuild
## dead nests next to living ones, so a cleared corner is only safe behind him when both its
## neighbours are dead. With the big one everything dies.
##
## Put it into a map at the origin, beside a SawmillLand, and call `setup()` once.

signal cleared

## By how many nests are awake: how many spiders dare to attack at once, and seconds
## between two that jump off a wall.
const ATTACKERS: Array[int] = [2, 2, 3, 4]
const JUMPS: Array[float] = [2.2, 2.2, 1.4, 0.7]
## A husk is left alone while he is nearer than this, and for a while after.
const MEND_DISTANCE := 22.0
const MEND_AFTER := 30.0
## Seconds that two spiders take to rebuild one.
const MEND_TIME := 18.0
## And the pause before they start on another.
const MEND_PAUSE := 70.0
const NUMBERS: Array[String] = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight"]
## What the spiders' paths are made from: everything in this group, and all that is in it.
const GROUND := &"mill_ground"
const PATHS_WITHIN := AABB(Vector3(-108, 5, -168), Vector3(94, 32, 102))

var nests: Array[MillNest] = []
var heart: MillNest
## The nests at the edge, each next to the one before and after it.
var ring: Array[MillNest] = []
var feeding: Array[MillThread] = []
## The thread from each nest to the next.
var between: Array[MillThread] = []
var player: Player
var hud: Hud
var paths := NavigationRegion3D.new()
## The rebuilding under way: which nest, by whom, and how far they are.
var _mended: MillNest
var _menders: Array[MillSpider] = []
var _mending := 0.0
var _mend_rest := 0.0
## Seconds he has been away from each husk.
var _away := {}
var _cleared := false
var _drums := AudioStreamPlayer.new()


## `land` is the ground the spiders walk on, with all its children. More can be added to
## the group GROUND beforehand. The cluster has to be in the tree.
func setup(the_player: Player, the_hud: Hud, land: Node3D) -> void:
	player = the_player
	hud = the_hud
	MillNest.pressure = 0
	heart = _make_nest(SawmillLand.HEART, true)
	for spot in SawmillLand.EGGS:
		ring.append(_make_nest(spot, false))
	heart.feeders = ring.duplicate()
	for i in ring.size():
		var next := (i + 1) % ring.size()
		ring[i].neighbours.append(ring[next])
		ring[next].neighbours.append(ring[i])
		feeding.append(_make_thread(ring[i], heart, SawmillLand.THREAD_BENDS.get(i), 0.17, true))
		between.append(_make_thread(ring[i], ring[next], SawmillLand.RING_BENDS.get(i), 0.045, false))
	_count_awake(false)
	_make_drums()
	_find_paths(land)


func is_cleared() -> bool:
	return _cleared


## For a saved game in which it is already over: husks and slack threads, and no spiders.
## After `setup()`. Does not send `cleared`.
func clear_quietly() -> void:
	_cleared = true
	for nest in nests:
		nest.perish_quietly()
	_free_spiders()
	_slacken()
	_count_awake(false)


## After a defeat: the nests that live are well again, dead ones stay dead.
func recover() -> void:
	_free_spiders()
	for nest in nests:
		nest.recover()


func _free_spiders() -> void:
	for spider in _spiders():
		spider.queue_free()


## Only its own. There may be other enemies in the map.
func _spiders() -> Array[MillSpider]:
	var own: Array[MillSpider] = []
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		if enemy is MillSpider:
			own.append(enemy)
	return own


func _slacken() -> void:
	for thread: MillThread in feeding + between:
		thread.alive = false


func _make_nest(spot: Vector3, big: bool) -> MillNest:
	var nest := MillNest.new()
	nest.heart = big
	nest.player = player
	nest.position = spot
	nest.woke.connect(_count_awake.bind(true))
	nest.slept.connect(_count_awake.bind(false))
	nest.gone.connect(_on_gone.bind(nest))
	nest.rebuilt.connect(_on_rebuilt.bind(nest))
	add_child(nest)
	nests.append(nest)
	return nest


func _make_thread(from: MillNest, to: MillNest, bend: Variant, thick: float, feeds: bool) -> MillThread:
	var thread := MillThread.new()
	thread.points.append(from.position + Vector3.UP * 1.3)
	if bend != null:
		thread.points.append(bend)
	thread.points.append(to.position + Vector3.UP * (2.2 if to.heart else 1.3))
	thread.thick = thick
	thread.feeds = feeds
	add_child(thread)
	return thread


func _find_paths(land: Node3D) -> void:
	land.add_to_group(GROUND)
	var walk := NavigationMesh.new()
	walk.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	walk.geometry_collision_mask = 5
	walk.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	walk.geometry_source_group_name = GROUND
	walk.agent_height = 1.0
	walk.agent_radius = 0.5
	walk.agent_max_climb = 0.25
	walk.cell_size = 0.25
	walk.cell_height = 0.125
	walk.filter_baking_aabb = PATHS_WITHIN
	paths.navigation_mesh = walk
	add_child(paths)
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, walk.cell_size)
	NavigationServer3D.map_set_cell_height(map, walk.cell_height)
	await get_tree().physics_frame
	paths.bake_navigation_mesh(true)


func _make_drums() -> void:
	var beat: AudioStreamOggVorbis = preload("res://sounds/basin/music_danger.ogg").duplicate()
	beat.loop = true
	_drums.stream = beat
	_drums.bus = &"Music"
	_drums.volume_db = -60.0
	add_child(_drums)
	_drums.play()


func _process(delta: float) -> void:
	var loud: float = [-60.0, -14.0, -7.0, -1.0][mini(MillNest.pressure, 3)]
	_drums.volume_db = move_toward(_drums.volume_db, loud, delta * (30.0 if loud > _drums.volume_db else 8.0))


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if not _cleared:
		_mend(delta)
	for spider in _spiders():
		spider.most_attackers = ATTACKERS[mini(MillNest.pressure, 3)]


## One nest at a time, and only next to a living one.
func _mend(delta: float) -> void:
	for nest in ring:
		if nest.health > 0 or player.global_position.distance_to(nest.global_position) < MEND_DISTANCE:
			_away[nest] = 0.0
		else:
			_away[nest] = _away.get(nest, 0.0) + delta
	if _mended == null:
		_mend_rest -= delta
		if _mend_rest > 0.0:
			return
		for nest in ring:
			if nest.health <= 0 and _away[nest] > MEND_AFTER:
				for helper in nest.neighbours:
					if helper.health > 0:
						_send_menders(helper, nest)
						return
		return
	_menders = _menders.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_in_group(&"enemies") and one.is_mending())
	if _menders.is_empty():
		_mended.mend(0.0)
		_away[_mended] = 0.0
		_mended = null
		return
	for spider in _menders:
		if spider.has_arrived():
			_mending += delta / MEND_TIME / 2.0
	_mended.mend(_mending)
	if _mending >= 1.0:
		var done := _mended
		_mended = null
		for spider in _menders:
			spider.done_mending()
			done.adopt(spider)
		_menders.clear()
		done.rebuild()


func _send_menders(from: MillNest, to: MillNest) -> void:
	_mended = to
	_mending = 0.0
	_mend_rest = MEND_PAUSE
	var a := ring.find(from)
	var b := ring.find(to)
	var backwards := (b + 1) % ring.size() == a
	var thread := between[b if backwards else a]
	for i in 2:
		_menders.append(from.send(thread, backwards))
		await get_tree().create_timer(0.7, false).timeout
		if not is_inside_tree() or _mended != to:
			return


func _on_rebuilt(nest: MillNest) -> void:
	feeding[ring.find(nest)].alive = true
	_look_after_threads()


func _look_after_threads() -> void:
	for i in ring.size():
		between[i].alive = heart.health > 0 and (ring[i].health > 0 or ring[(i + 1) % ring.size()].health > 0)


func _count_awake(more: bool) -> void:
	var awake := nests.filter(func(nest: MillNest) -> bool: return is_instance_valid(nest) and nest.awake and nest.health > 0).size()
	MillNest.pressure = awake
	MillSpider.pause_between = JUMPS[mini(awake, 3)]
	if more:
		hud.say("%s nest%s awake" % [NUMBERS[awake], " is" if awake == 1 else "s are"], 2.0)


func _on_gone(nest: MillNest) -> void:
	_count_awake(false)
	if nest != heart:
		feeding[ring.find(nest)].alive = false
		_look_after_threads()
		return
	_cleared = true
	for spider in _spiders():
		spider.shrivel(spider.global_position.distance_to(heart.global_position) * 0.04)
	_slacken()
	for i in ring.size():
		var last := ring[i]
		if last.health > 0:
			get_tree().create_timer(0.8 + 0.3 * i, false).timeout.connect(func() -> void: last.take_blast(heart.global_position))
	cleared.emit()
