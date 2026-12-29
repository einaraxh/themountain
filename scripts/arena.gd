extends Segment
## The great cavern: a place to try out weapons. Walk into the ring and waves of
## spiders come out of the passages, a few more each time.

@export var spider_scene: PackedScene
@export var first_wave := 6
## How many more spiders each wave has than the one before.
@export var wave_growth := 3
@export var largest_wave := 24
## Seconds between one spider and the next, so they arrive as a stream.
@export var spider_interval := 0.35
@export var pause_between_waves := 6.0
## How common each size is, wave by wave, from the smallest to the largest. Later waves
## are mixed like the last one in the list.
@export var mixes: Array[Vector4] = [Vector4(4, 2, 0, 0), Vector4(4, 3, 2, 0), Vector4(5, 3, 3, 1), Vector4(4, 4, 4, 2)]

var _wave := 0
var _alive := 0
var _to_come := 0
var _running := false

@onready var hall: ArenaHall = $Hall
@onready var paths: NavigationRegion3D = $Paths


func _ready() -> void:
	super()
	# Stairs have a smooth slope on a layer of their own, to walk on.
	player.collision_mask |= ArenaHall.SLOPE_LAYER
	_find_paths()
	_cover_until_lit()


## Working out the light of such a big place takes a few seconds the first time.
func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	await _look.dressed
	await get_tree().process_frame
	cover.queue_free()
	hud.say("Walk into the ring to start the waves\n%s" % GUIDE_TIP, 5.0)


## Works out where spiders can walk, so they come up the stairs after you.
func _find_paths() -> void:
	hall.add_to_group(&"walkable")
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, paths.navigation_mesh.cell_size)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, paths.navigation_mesh.cell_height)
	await get_tree().physics_frame
	paths.bake_navigation_mesh(true)


func _physics_process(_delta: float) -> void:
	if not _running and player.state == Player.State.GROUND and player.global_position.y < 1.5 \
			and Vector2(player.global_position.x, player.global_position.z).length() < hall.arena_radius:
		_running = true
		_next_wave()


func _next_wave() -> void:
	_wave += 1
	_to_come = mini(first_wave + wave_growth * (_wave - 1), largest_wave)
	hud.say("Wave %d: %d spiders" % [_wave, _to_come], 2.5)
	var spots := $SpiderSpawns.get_children()
	spots.shuffle()
	# The first waves use a few passages, later ones all of them.
	spots.resize(mini(1 + _wave, spots.size()))
	var sizes := _sizes_for(_to_come)
	var turn := 0
	while _to_come > 0:
		_to_come -= 1
		_release(spots[turn % spots.size()], sizes[turn])
		turn += 1
		await get_tree().create_timer(spider_interval, false).timeout
		if not is_inside_tree():
			return


## Shares the wave out over the sizes, in a random order.
func _sizes_for(count: int) -> Array[int]:
	var mix := mixes[mini(_wave, mixes.size()) - 1]
	var total := mix.x + mix.y + mix.z + mix.w
	var sizes: Array[int] = []
	for i in count:
		var at := (i + 0.5) / count * total
		var size := 1
		while size < 4 and at > mix[size - 1]:
			at -= mix[size - 1]
			size += 1
		sizes.append(size)
	sizes.shuffle()
	return sizes


func _release(spot: Node3D, size := 3) -> void:
	var spider: Spider = spider_scene.instantiate()
	spider.toughness = size
	spider.prey = player
	spider.finds_paths = true
	spider.collision_mask |= ArenaHall.SLOPE_LAYER
	spider.position = spot.position + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
	spider.died.connect(_on_spider_died)
	add_child(spider)
	spider.alert()
	_alive += 1


func _on_spider_died() -> void:
	_alive -= 1
	if _alive > 0 or _to_come > 0:
		return
	hud.say("Quiet. The next wave comes in %d seconds." % roundi(pause_between_waves), 3.0)
	await get_tree().create_timer(pause_between_waves, false).timeout
	if is_inside_tree():
		_next_wave()
