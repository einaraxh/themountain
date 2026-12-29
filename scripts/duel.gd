extends Segment
## The duel: where fights are tried out. Four kinds of spiders come in waves, one new kind at
## a time. A defeat starts the same wave over, and N goes on to the next.

const SPIDER := preload("res://scenes/spider.tscn")
## He gets this many for each wave, and can pull out those he has shot.
const BOLTS := 6
const EXECUTE_REACH := 7.0
## Whether medium spiders go up on the rocks.
const WALLS := true
## What comes, wave by wave. `eggs` is how many small eggs lie about when it begins, and
## `ripe` ones hatch by themselves, one after the other. `walls` is how many of the medium
## ones begin on the rocks. The last two repeat.
const WAVES: Array[Dictionary] = [
	{"small": 4, "words": "Small ones die from one blow. Be quick"},
	{"small": 1, "eggs": 9, "ripe": true, "words": "Hold right click until the ring is full, and let go.\nLetting go early calls it off."},
	{"medium": 3, "eggs": 3, "words": "They hesitate, until you turn your back.\nThey lay new eggs."},
	{"medium": 5, "walls": 2, "eggs": 5, "words": "Fill the Grudge with blows, most from behind.\nF spends it on anyone weak."},
	{"soldier": 1, "eggs": 8, "words": "Its shield stops every blow from the front.\nLet it charge past, or knock the shield aside with a charged swing."},
	{"silk": 2, "medium": 2, "eggs": 4, "words": "They are frail, but high up. A bolt nails them to the wall,\nand F finishes whoever hangs there."},
	{"soldier": 1, "medium": 3, "walls": 1, "silk": 1, "eggs": 6, "words": "All together"},
	{"soldier": 1, "medium": 5, "walls": 2, "silk": 1, "small": 2, "eggs": 8},
]
## Skips to the next wave.
const SKIP := &"next_wave"
const PAUSE := 4.0

var _wave := 0
var _fighting := false
var _nest: EggNest
var _clusters := PackedInt32Array()
var _grudge: Grudge
var _start: Transform3D
var _webbing: Webbing
var _roll: DodgeRoll
var _execution: Execution
var _told_finish := false

@onready var land: DuelLand = $Land


func _ready() -> void:
	super()
	_start = player.global_transform
	player.place(_start)
	rig.snap_behind()
	player.leave_tools()
	player.axe.slashes = false
	player.axe.sweeps = true
	player.learn(RebarBow.new())
	player.learn(player.axe)
	_webbing = Webbing.new(player)
	_roll = DodgeRoll.new(player, _webbing)
	_execution = Execution.new(player, _webbing)
	_execution.executed.connect(_roll.give_one)
	_execution.reach = EXECUTE_REACH
	_execution.highest = 4.5 # Up to the silk spiders as well.
	_grudge = Grudge.new(player.axe)
	_grudge.filled.connect(_on_grudge_filled)
	_execution.grudge = _grudge
	player.axe.swept_air.connect(_on_swept_air)
	_nest = EggNest.new(player, _egg_places(), _clusters)
	_nest.hatched.connect(_on_hatched)
	DodgeRoll.listen_for(SKIP, KEY_N)
	for part: Node in [_webbing, _roll, _execution, _grudge, _nest]:
		add_child(part)
	var extra := DuelHud.new()
	extra.roll = _roll
	extra.execution = _execution
	extra.rig = rig
	extra.marker = hud.marker
	hud.add_child(extra)
	hud.move_child(extra, 0)
	_fill_bolts()
	_cover_until_lit()


func _fill_bolts() -> void:
	var missing := BOLTS - player.pack.count(BasinGoods.BOLTS)
	if missing > 0:
		BasinGoods.give(player, BasinGoods.BOLTS, missing)


func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	await _look.dressed
	await get_tree().process_frame
	cover.queue_free()
	await get_tree().create_timer(1.0, false).timeout
	if is_inside_tree() and _wave == 0:
		_next_wave()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event.is_action_pressed(SKIP) and _wave > 0 and not _busy:
		_clear_yard()
		_next_wave()


func _process(_delta: float) -> void:
	if _fighting and not _busy and not (_nest.ripe and _nest.count() > 0) and get_tree().get_nodes_in_group(&"enemies").is_empty():
		_end_wave()


func _on_grudge_filled() -> void:
	if not _told_finish:
		_told_finish = true
		hud.say("The Grudge is full. F leaps at anyone weak", 3.5)


## In clusters of two to four that lean on each other, in an uneven ring. Some are near the
## wall, where hatchlings can run up.
func _egg_places() -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var places: Array[Vector3] = []
	_clusters.clear()
	const SIZES: Array[int] = [3, 2, 4, 3, 3, 2, 3]
	for i in SIZES.size():
		var out := [rng.randf_range(3.8, 5.0), rng.randf_range(6.5, 8.5), rng.randf_range(9.5, 10.5)][i % 3] as float
		var middle := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + rng.randf_range(-0.2, 0.2)) / SIZES.size()) * out
		var turn := rng.randf() * TAU
		for k in SIZES[i]:
			var beside := Vector3.ZERO if k == 0 else Vector3.RIGHT.rotated(Vector3.UP, turn + k * rng.randf_range(1.1, 1.7)) * rng.randf_range(0.40, 0.52)
			places.append(middle + beside)
			_clusters.append(i)
	return places


func _next_wave() -> void:
	_wave += 1
	_begin()


func _begin() -> void:
	var number := _wave - 1 if _wave <= WAVES.size() else WAVES.size() - 2 + (_wave - WAVES.size() - 1) % 2
	var mix := WAVES[number]
	Rebar.clear(get_tree())
	_fill_bolts()
	hud.title("Wave %d" % _wave, mix.get("words", "") if _wave <= WAVES.size() else "", 3.4)
	_nest.fill(mix.get("eggs", 0))
	_nest.ripe = mix.get("ripe", false)
	var kinds: Array[BroodBody.Kind] = []
	for i in mix.get("soldier", 0):
		kinds.append(BroodBody.Kind.SOLDIER)
	for i in mix.get("medium", 0):
		kinds.append(BroodBody.Kind.MEDIUM)
	var up: int = mix.get("walls", 0) if WALLS else 0
	var little: int = mix.get("small", 0)
	for i in little:
		_walker(BroodBody.Kind.SMALL, Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw + (i - (little - 1) / 2.0) * 0.3) * 8.0 + Vector3.UP * 0.3)
	for i in kinds.size():
		var turn := (i - (kinds.size() - 1) / 2.0) * 0.45
		var way := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw + turn)
		var spider: BroodSpider = _walker(kinds[i], way * 10.0 + Vector3.UP * 0.3)
		if kinds[i] == BroodBody.Kind.MEDIUM and up > 0:
			up -= 1
			_put_on_wall(spider, way)
	var perches := land.perches()
	perches.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_to(player.global_position) > b.distance_to(player.global_position))
	for i in mix.get("silk", 0):
		var spider := SPIDER.instantiate()
		spider.set_script(SilkSpider)
		(spider as SilkSpider).webbing = _webbing
		_send(spider, perches[i] + Vector3.UP * 0.2)
	_fighting = true


## Up on the rocks, that way from the middle.
func _put_on_wall(spider: BroodSpider, way: Vector3) -> void:
	for i in 6:
		var from := way.rotated(Vector3.UP, 0.35 * i * (1 if i % 2 else -1)) * 9.0 + Vector3.UP * randf_range(3.5, 4.8)
		var hit := WallWalk.find(get_world_3d().direct_space_state, from, from * Vector3(1, 0, 1) / 9.0, 11.0)
		if hit:
			spider.climb(hit.position, hit.normal)
			return


## A big swing at nothing: the nearest one that hesitates sees its chance.
func _on_swept_air() -> void:
	var best: BroodSpider = null
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		var one := enemy as BroodSpider
		if one and one.is_roaming() and (best == null or one._flat_to(player.global_position).length() < best._flat_to(player.global_position).length()):
			best = one
	if best:
		best.pluck_up()


func _walker(kind: BroodBody.Kind, at: Vector3) -> DuelSpider:
	var spider := SPIDER.instantiate()
	if kind == BroodBody.Kind.SMALL:
		spider.set_script(Spiderling)
	else:
		spider.set_script(BroodSpider)
		(spider as BroodSpider).kind = kind
		(spider as BroodSpider).nest = _nest
		(spider as BroodSpider).climbs = WALLS
	_send(spider, at)
	return spider


func _send(spider: DuelSpider, at: Vector3) -> void:
	spider.prey = player
	spider.position = at
	add_child(spider)


func _on_hatched(at: Vector3, away: Vector3) -> void:
	(_walker(BroodBody.Kind.SMALL, at + Vector3.UP * 0.1) as Spiderling).burst_out(away)


func _end_wave() -> void:
	_fighting = false
	var of_wave := _wave
	hud.say("Quiet", 2.0)
	_fill_bolts()
	await get_tree().create_timer(PAUSE, false).timeout
	if is_inside_tree() and of_wave == _wave and not _busy and not _fighting:
		player.health = player.max_health
		_next_wave()


func _clear_yard() -> void:
	_fighting = false
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		enemy.remove_from_group(&"enemies")
		enemy.queue_free()
	for shot: Node in find_children("*", "WebShot", false, false):
		shot.queue_free()
	Rebar.clear(get_tree())
	_nest.clear()
	_webbing.clear()


func _on_died() -> void:
	if _busy:
		return
	_busy = true
	await hud.fade_to_white().finished
	_clear_yard()
	_roll.stock = DodgeRoll.MOST
	_grudge.spend()
	_fill_bolts()
	player.health = player.max_health
	player.last_safe = _start
	player.respawn()
	rig.snap_behind()
	_busy = false
	hud.fade_from_white()
	_begin()
