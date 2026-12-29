extends "res://scripts/dev_page.gd"
## For testing: F10 opens a list of enemies. The one that is chosen appears where the middle
## of the view hits.

const ACTION := &"dev_spawn"
const KEY := KEY_F10

const SPIDER := "res://scenes/spider.tscn"
## To add a creature, add a line. `scene` is its scene, `script` a script to put on that
## instead of its own, or without a scene what is made from it. `set` is set on it before it
## enters the map. It gets the dwarf in `prey` or `player`, if it has one of those.
## `walls`: aimed at a wall, it starts on the wall. A line whose script is missing is left out.
const KINDS: Array[Dictionary] = [
	{"group": "The duel", "title": "Hatchling", "scene": SPIDER, "script": "res://scripts/spiderling.gd"},
	{"group": "The duel", "title": "Tarantula", "scene": SPIDER, "script": "res://scripts/brood_spider.gd", "set": {"kind": BroodBody.Kind.MEDIUM}, "walls": true},
	{"group": "The duel", "title": "Soldier", "scene": SPIDER, "script": "res://scripts/brood_spider.gd", "set": {"kind": BroodBody.Kind.SOLDIER}},
	{"group": "The duel", "title": "Silk spider", "scene": SPIDER, "script": "res://scripts/silk_spider.gd", "set": {"finds_paths": false}},
	{"group": "The sawmill", "title": "Mill spider", "scene": SPIDER, "script": "res://scripts/duel_spider.gd"},
	{"group": "The sawmill", "title": "Large mill spider", "scene": SPIDER, "script": "res://scripts/duel_spider.gd", "set": {"big": true}},
	{"group": "The sawmill", "title": "Gray spitter", "scene": SPIDER, "script": "res://scripts/spitter.gd", "set": {"finds_paths": false}},
	{"group": "The sawmill", "title": "Wall spider", "scene": SPIDER, "script": "res://scripts/mill_spider.gd", "set": {"toughness": 2, "awake": true}, "walls": true},
	{"group": "The first ones", "title": "Tiny spider", "scene": SPIDER, "set": {"toughness": 1}},
	{"group": "The first ones", "title": "Small spider", "scene": SPIDER, "set": {"toughness": 2}},
	{"group": "The first ones", "title": "Spider", "scene": SPIDER, "set": {"toughness": 3}},
	{"group": "The first ones", "title": "Large spider", "scene": SPIDER, "set": {"toughness": 4}},
	{"group": "Others", "title": "Goblin", "scene": SPIDER, "script": "res://scripts/goblin.gd"},
	{"group": "Others", "title": "Boar", "script": "res://scripts/boar.gd"},
	{"group": "Others", "title": "Spider nest", "script": "res://scripts/spider_nest.gd"},
]
const COLUMNS := 2

var _made: Array[Node3D] = []


## A goblin asks its yard whether to go on. This one always says yes.
class NoYard extends GoblinYard:
	var goblin: Node3D

	func is_chasing() -> bool:
		return true

	func way_out(from: Vector3) -> Vector3:
		return ((from - goblin.global_position) * Vector3(1, 0, 1)).normalized()

	func nearest_hole(from: Vector3) -> Vector3:
		return from

	# A real yard puts these in the map, where they go with it.
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			_drums.free()
			_paths.free()


## For How to play, which shows the key and can open before any map.
static func listen() -> void:
	DodgeRoll.listen_for(ACTION, KEY)


func _init(segment: Segment) -> void:
	super(segment, ACTION, KEY)
	on_the_left = true


func _fill(column: VBoxContainer) -> void:
	var hit := looked_at()
	column.add_theme_constant_override(&"separation", 8)
	column.add_child(Ui.label("Spawn at the dot" if hit else "Only sky there", 26, Ui.BONE))
	var group := ""
	var grid: GridContainer
	for kind in KINDS:
		if not ResourceLoader.exists(kind.get("script", SPIDER)):
			continue
		if kind.group != group:
			group = kind.group
			column.add_child(Ui.text(group, 20, Ui.SOFT))
			grid = GridContainer.new()
			grid.columns = COLUMNS
			grid.add_theme_constant_override(&"h_separation", 12)
			grid.add_theme_constant_override(&"v_separation", 6)
			column.add_child(grid)
		var slab := Ui.button(kind.title, func() -> void:
			close()
			spawn(kind, hit.position, hit.normal))
		slab.custom_minimum_size = Vector2(250, 44)
		slab.add_theme_font_size_override(&"font_size", 20)
		slab.disabled = hit.is_empty()
		grid.add_child(slab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	_made.assign(_made.filter(func(one: Variant) -> bool: return is_instance_valid(one)))
	var away := Ui.button("Remove spawned", func() -> void:
		close()
		remove_all())
	away.custom_minimum_size.x = 250
	away.disabled = _made.is_empty()
	row.add_child(away)
	row.add_child(Ui.button("Close", close))


func spawn(kind: Dictionary, at: Vector3, normal: Vector3) -> Node3D:
	var one: Node
	if kind.has("scene"):
		one = (load(kind.scene) as PackedScene).instantiate()
		if kind.has("script"):
			one.set_script(load(kind.script))
	else:
		one = (load(kind.script) as GDScript).new()
	var player := _segment.player
	var stroke := player.axe.strike_damage
	var steep := absf(normal.y) < 0.5
	var on_wall: bool = steep and kind.get("walls", false)
	var given := {"prey": player, "player": player, "webbing": _webbing(), "home": at, "finds_paths": true,
			"leg_worth": stroke, "hit_points": int(kind.get("set", {}).get("toughness", 3)) * stroke,
			"normal": normal, "on_the_floor": not on_wall}
	given.merge(kind.get("set", {}), true)
	for what: String in given:
		if what in one:
			one.set(what, given[what])
	# Free of the rock, whichever way that faces.
	var spot := at + (normal * (0.05 if on_wall else 0.9) if steep else Vector3.UP * (0.2 if one is Spider else 0.02))
	(one as Node3D).position = _segment.to_local(spot)
	if one is Goblin:
		_free_goblin(one, spot)
	_segment.add_child(one)
	if on_wall and one is BroodSpider:
		(one as BroodSpider).climb(at, normal)
	elif one is Spider:
		(one as Spider).alert()
	_made.append(one)
	return one


func remove_all() -> void:
	for one: Variant in _made:
		if is_instance_valid(one):
			(one as Node).queue_free()
	_made.clear()


func _free_goblin(goblin: Goblin, at: Vector3) -> void:
	var yard := NoYard.new()
	yard.goblin = goblin
	goblin.yard = yard
	goblin._from = at
	goblin._to = at
	goblin._crawl = 0.1
	goblin.tree_exited.connect(yard.free)


## The web that sticks to him. Maps without fights have none.
func _webbing() -> Webbing:
	for node in _segment.find_children("*", "Webbing", true, false):
		return node
	var web := Webbing.new(_segment.player)
	_segment.add_child(web)
	return web
