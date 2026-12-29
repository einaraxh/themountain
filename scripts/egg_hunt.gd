class_name EggHunt
extends Node3D
## The fight in the sawmill: about thirty eggs lie about at every height, and it is not safe
## to work there until all are broken and the three holes are covered. Few spiders at a time,
## but dangerous ones, the same as in the duel: a large one from an open hole when he comes
## near, small ones out of some of the eggs, and two gray ones that sit high up.
##
## It goes with a MillYard, at the same place. Call `setup()` once. The map brings the roll,
## the execution and the weapons.

signal cleared
## For a map that saves: an egg or a hole more is done.
signal progressed

const SPIDER := preload("res://scenes/spider.tscn")

## Where the eggs lie. With W = 1 it is a green one.
const EGGS: Array[Vector4] = [
	# In the yard.
	Vector4(-4, 0, 15, 0), Vector4(17, 0, 13, 0), Vector4(-15, 0, 16, 0), Vector4(-16.5, 0, 8.6, 0), Vector4(-6.6, 0, 7.4, 1), Vector4(-2, 0, -0.5, 0),
	Vector4(13.2, 0, 8.4, 0), Vector4(20, 0, 7.4, 1), Vector4(12.6, 0, -4, 0), Vector4(-0.4, 0, -14.6, 0), Vector4(-9.6, 0, -13, 0),
	# Behind the saw.
	Vector4(3, 0, -20, 0), Vector4(9.4, 0, -23, 1), Vector4(11.2, 0, -25, 0), Vector4(2, 0, -31, 0), Vector4(18, 0, -30, 0),
	# On the logs, the bluff and the crag.
	Vector4(-3.8, 2, -25.8, 0), Vector4(-7, 3, -26, 0), Vector4(-10.4, 4, -23.4, 0), Vector4(-18.4, 4, -20, 1),
	Vector4(-13.4, 6, -30, 0), Vector4(-15.6, 6, -28.6, 1), Vector4(-18, 6, -30, 0),
	# On the saw, its gallery, and the terrace.
	Vector4(9.2, 1, -7, 0), Vector4(5.4, 3, -11.0, 1), Vector4(8.2, 3, -10.7, 0), Vector4(18, 2, -20.6, 0), Vector4(20.4, 2, -21.8, 1), Vector4(22.4, 2, -20.4, 0),
	# Over the stream.
	Vector4(-38, 0, 2, 0), Vector4(-40, 0, -9, 1), Vector4(-41.8, 0, -10.6, 0), Vector4(-38, 0, -22, 0),
]
const UNDER_CRANE := Vector3(-4.76, 0, -11.08)
## The holes, with where the logs lie that go over them, seen from there.
const HOLES: Array[Vector3] = [Vector3(-11.6, 0, 4), Vector3(15.6, 0, 3.4), UNDER_CRANE]
const RACKS: Array[Vector3] = [Vector3(0, 0, 5.6), Vector3(-0.4, 0, 5.6)]
## Where the gray ones sit.
const PERCHES: Array[Vector3] = [Vector3(-13.2, 6, -26.4), Vector3(18.4, 2, -10.6)]

## How near a hole he can come before something comes out, and seconds from the first rumble.
const NEAR := 9.0
const RUMBLE := 1.1
## Seconds after one is dead before another comes.
const REST := 28.0
## Of these many eggs one has a spider ready to hatch.
const HATCHES := 4
const MOST_SMALL := 2
const MOST_BIG := 1
## Eggs keep out of the axe's way while a spider is this near him, on the same level.
const CROWDED := 5.0

const GROUND := &"mill_ground"
const PATHS_WITHIN := AABB(Vector3(-56, -2, -40), Vector3(84, 11, 68))

var eggs: Array[MillEgg] = []
var burrows: Array[MillBurrow] = []
var player: Player
var hud: Hud
var webbing: Webbing
## Whether it says on the screen how many eggs and holes are left.
var talks := true
var paths := NavigationRegion3D.new()
var _spiders: Array[DuelSpider] = []
var _gray_dead: Array[int] = []
var _broken := 0
var _coming := false
var _cleared := false
var _crowded := false
var _drums := AudioStreamPlayer.new()


func setup(the_player: Player, the_hud: Hud, the_webbing: Webbing, land: Node3D) -> void:
	player = the_player
	hud = the_hud
	webbing = the_webbing
	for i in EGGS.size():
		var egg := MillEgg.new()
		egg.number = i
		egg.toxic = EGGS[i].w > 0.0
		egg.player = player
		egg.position = Vector3(EGGS[i].x, EGGS[i].y, EGGS[i].z)
		egg.broke.connect(_on_broke)
		add_child(egg)
		eggs.append(egg)
	for i in HOLES.size():
		var burrow := MillBurrow.new()
		burrow.position = HOLES[i]
		burrow.stroke = player.axe.strike_damage
		burrow.hanging = i >= RACKS.size()
		if burrow.hanging:
			burrow.cut_at = MillYard.CRANE + Vector3(1.0, 0.3, 1.2) - HOLES[i]
		else:
			burrow.rack = RACKS[i]
			burrow.cut_at = MillBurrow.facing(RACKS[i]) * Vector3(1.29, 0.6, 2.35) + RACKS[i]
		burrow.covered.connect(_on_covered)
		add_child(burrow)
		burrows.append(burrow)
	_make_drums()
	_find_paths(land)
	_put_gray.call_deferred()


func is_cleared() -> bool:
	return _cleared


func eggs_left() -> int:
	return eggs.filter(func(egg: MillEgg) -> bool: return egg.is_whole()).size()


func holes_left() -> int:
	return burrows.filter(func(burrow: MillBurrow) -> bool: return not burrow.is_covered).size()


# --- Saving ------------------------------------------------------------------------------

func progress() -> Dictionary:
	var done := {"eggs": [], "holes": [], "gray": _gray_dead.duplicate()}
	for egg in eggs:
		if not egg.is_whole():
			done.eggs.append(egg.number)
	for i in burrows.size():
		if burrows[i].is_covered:
			done.holes.append(i)
	return done


## After `setup()`. Sends nothing.
func restore(saved: Dictionary) -> void:
	for i: int in saved.get("eggs", []):
		eggs[i].vanish()
	for i: int in saved.get("holes", []):
		burrows[i].cover_quietly()
	_gray_dead.assign(saved.get("gray", []))
	_broken = eggs.size() - eggs_left()
	_cleared = eggs_left() == 0 and holes_left() == 0


func clear_quietly() -> void:
	restore({"eggs": range(eggs.size()), "holes": range(burrows.size()), "gray": range(PERCHES.size())})
	_free_spiders()


## After a defeat. What is broken and covered stays so.
func recover() -> void:
	_free_spiders()
	_coming = false
	for burrow in burrows:
		burrow.rest = 4.0
	if not _cleared:
		_put_gray()


func _free_spiders() -> void:
	for spider in _alive():
		spider.remove_from_group(&"enemies")
		spider.queue_free()
	_spiders.clear()
	for shot: Node in get_children():
		if shot is WebShot or shot is MillAcid:
			shot.queue_free()


# --- Spiders -----------------------------------------------------------------------------

func _alive() -> Array[DuelSpider]:
	_spiders = _spiders.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_in_group(&"enemies"))
	return _spiders


func _count(big: bool) -> int:
	return _alive().filter(func(one: DuelSpider) -> bool: return one.big == big and not one is Spitter).size()


func _put_gray() -> void:
	for i in PERCHES.size():
		if i in _gray_dead or _cleared:
			continue
		var gray := SPIDER.instantiate() as Node
		gray.set_script(Spitter)
		(gray as Spitter).webbing = webbing
		(gray as Spitter).web_range = 17.0
		(gray as Spitter).died.connect(func() -> void: _gray_dead.append(i))
		_send(gray as Spitter, PERCHES[i] + Vector3.UP * 0.2)


func _send(spider: DuelSpider, at: Vector3) -> void:
	spider.prey = player
	spider.leg_worth = player.axe.strike_damage
	spider.position = at
	spider.home = to_global(at)
	spider.leash = 26.0
	spider.finds_paths = not spider is Spitter
	add_child(spider)
	_spiders.append(spider)


func _hatch(at: Vector3) -> void:
	var small := SPIDER.instantiate() as Node
	small.set_script(DuelSpider)
	_send(small as DuelSpider, at + Vector3.UP * 0.3)


func _climb_out(burrow: MillBurrow) -> void:
	_coming = true
	for i in 5:
		Effects.dust(self, burrow.global_position + Vector3.UP * 0.4, Vector3.UP, 0.6 + 0.15 * i, Color(0.42, 0.36, 0.30))
		Effects.play(self, burrow.global_position, Effects.rumble() if i % 2 == 0 else DuelSounds.hiss(), 0.8, 0.0)
		await get_tree().create_timer(RUMBLE / 5.0, false).timeout
		if not is_inside_tree() or not _coming:
			return
	_coming = false
	if burrow.is_covered or _cleared or player.health <= 0.0:
		return
	var large := SPIDER.instantiate() as Node
	large.set_script(DuelSpider)
	(large as DuelSpider).big = true
	(large as DuelSpider).died.connect(func() -> void:
		for other in burrows:
			other.rest = maxf(other.rest, 6.0)
		burrow.rest = REST)
	_send(large as DuelSpider, burrow.position + Vector3.UP * 0.4)
	(large as DuelSpider).velocity = Vector3.UP * 7.0


func _physics_process(delta: float) -> void:
	if player == null or _cleared:
		return
	var crowd := _alive().any(func(one: DuelSpider) -> bool: return one.global_position.distance_to(player.global_position) < CROWDED \
			and absf(one.global_position.y + Player.HALF_HEIGHT - player.global_position.y) < 1.6)
	if crowd != _crowded:
		_crowded = crowd
		for egg in eggs:
			if egg.is_whole():
				egg.offer_itself(not crowd)
		for burrow in burrows:
			burrow.offer_itself(not crowd)
	for burrow in burrows:
		burrow.rest -= delta
		if burrow.is_covered or burrow.rest > 0.0 or _coming or _count(true) >= MOST_BIG or player.health <= 0.0:
			continue
		var to := player.global_position - burrow.global_position
		if Vector2(to.x, to.z).length() < NEAR and to.y < 2.6:
			_climb_out(burrow)


# --- Progress ----------------------------------------------------------------------------

func _on_broke(egg: MillEgg) -> void:
	_broken += 1
	if not egg.toxic and _broken % HATCHES == 0 and _count(false) < MOST_SMALL:
		_hatch(egg.position)
	var left := eggs_left()
	if left > 0:
		_say("%d egg%s left" % [left, "" if left == 1 else "s"], 1.4)
	_look_over()


func _on_covered(_burrow: MillBurrow) -> void:
	var left := holes_left()
	_say("%d hole%s still open" % [left, "" if left == 1 else "s"] if left else "Nothing more comes out of the ground", 2.2)
	_look_over()


func _say(text: String, time: float) -> void:
	if talks:
		hud.say(text, time)


func _look_over() -> void:
	progressed.emit()
	if _cleared or eggs_left() > 0:
		return
	if holes_left() > 0:
		_say("No eggs left. The holes are still open", 3.0)
		return
	_cleared = true
	for spider in _alive().duplicate():
		spider.finish(spider.global_position + Vector3.UP, Vector3.UP)
	cleared.emit()


# --- The rest ----------------------------------------------------------------------------

func _find_paths(land: Node3D) -> void:
	land.add_to_group(GROUND)
	var walk := NavigationMesh.new()
	walk.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	walk.geometry_collision_mask = 5
	walk.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	walk.geometry_source_group_name = GROUND
	walk.agent_height = 1.0
	walk.agent_radius = 0.75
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
	if player == null:
		return
	var near := _alive().filter(func(one: DuelSpider) -> bool: return not one is Spitter and one.global_position.distance_to(player.global_position) < 18.0).size()
	var loud: float = [-60.0, -10.0, -5.0, -2.0][mini(near, 3)]
	_drums.volume_db = move_toward(_drums.volume_db, loud, delta * (30.0 if loud > _drums.volume_db else 8.0))
