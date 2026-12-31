extends "res://scripts/dev_page.gd"
## F10 opens a list of enemies and holds the aim while placing them at the center of the view.

const ACTION := &"dev_spawn"
const KEY := KEY_F10

const MeleeDistance := preload("res://scripts/melee_distance.gd")
const TrainingDummy := preload("res://scripts/training_dummy.gd")
const DUMMY := "res://scenes/training_dummy.tscn"
const SPIDER := "res://scenes/spider.tscn"
## To add a creature, add a line. `scene` is its scene, `script` a script to put on that
## instead of its own, or without a scene what is made from it. `set` is set on it before it
## enters the map. It gets the dwarf in `prey` or `player`, if it has one of those.
## `walls`: aimed at a wall, it starts on the wall. A line whose script is missing is left out.
const KINDS: Array[Dictionary] = [
	{"group": "Training targets", "title": "Small dummy", "scene": DUMMY, "set": {"size_multiplier": 0.5}},
	{"group": "Training targets", "title": "Training dummy", "scene": DUMMY},
	{"group": "Training targets", "title": "Large dummy", "scene": DUMMY, "set": {"size_multiplier": 2.0}},
	{"group": "Act 1", "title": "Tiny spider", "scene": "res://scenes/act_one_tiny_spider.tscn"},
	{"group": "Act 1", "title": "Medium spider", "scene": "res://scenes/act_one_medium_spider.tscn"},
	{"group": "Act 1", "title": "Boar", "script": "res://scripts/boar.gd"},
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
	{"group": "Others", "title": "Crag spider", "scene": "res://scenes/crag_spider.tscn", "walls": true},
	{"group": "Others", "title": "Goblin", "scene": SPIDER, "script": "res://scripts/goblin.gd"},
	{"group": "Others", "title": "Spider nest", "script": "res://scripts/spider_nest.gd"},
]
const PANEL_WIDTH := 414.0
const PANEL_BG := Color("#12191f")
const CONTROL_BG := Color("#1a252e")
const EDGE := Color("#344650")
const LIGHT := Color("#e0edf1")
const MUTED := Color("#9db2be")
const ACCENT := Color("#8de2d1")
const SURFACES := SEEN & ~2
const CLEARANCE := 1.5
const SEARCH_RINGS := 5
const DIRECTIONS := 8
const STATE_RANGE := 25.0
const STATE_FONT_SIZE := 16

static var _show_mob_states := false
var _made: Array[Node3D] = []
var _state_overlay: Control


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


func _ready() -> void:
	_state_overlay = Control.new()
	_state_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_overlay.draw.connect(_draw_mob_states)
	add_child(_state_overlay)
	_set_mob_states(_show_mob_states)


func _set_mob_states(enabled: bool) -> void:
	_show_mob_states = enabled
	_state_overlay.visible = enabled
	set_process(enabled)


func _process(_delta: float) -> void:
	_state_overlay.queue_redraw()


func _draw_mob_states() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var space := camera.get_world_3d().direct_space_state
	var mobs := get_tree().get_nodes_in_group(&"enemies")
	mobs.append_array(get_tree().get_nodes_in_group(&"goats"))
	for mob: Node3D in mobs:
		if mob.is_queued_for_deletion() or not mob.has_method(&"mob_state_name") \
				or not mob.is_visible_in_tree() or mob.global_position.distance_squared_to(eye) > STATE_RANGE * STATE_RANGE:
			continue
		var over := mob.get_global_transform_interpolated().origin + Vector3.UP * (1.5 + HealthBars.extra_height(mob))
		if not camera.is_position_in_frustum(over):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, over, Gun.ROCK | Gun.TIMBER)
		if not space.intersect_ray(ray).is_empty():
			continue
		var words: String = mob.mob_state_name()
		if words.is_empty():
			continue
		var width := Ui.BOLD.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, STATE_FONT_SIZE).x
		var baseline := (camera.unproject_position(over) - Vector2(width * 0.5, 14.0)).round()
		_state_overlay.draw_string_outline(Ui.BOLD, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, STATE_FONT_SIZE, 5, Ui.INK)
		_state_overlay.draw_string(Ui.BOLD, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, STATE_FONT_SIZE, LIGHT)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"take_down") and not get_tree().paused:
		var target := looked_at().get("collider") as TrainingDummy
		if target:
			target.queue_free()
			get_viewport().set_input_as_handled()
			return
	super(event)


func _fill(column: VBoxContainer) -> void:
	var hit := looked_at(SURFACES)
	var ready_text := "Click to spawn at the reticle" if hit else "Aim at a surface to spawn"
	column.custom_minimum_size.x = PANEL_WIDTH
	column.add_theme_constant_override(&"separation", 8)
	column.theme = _spawn_theme()

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Spawn enemy"
	title.add_theme_font_size_override(&"font_size", 19)
	title.add_theme_color_override(&"font_color", LIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("Close", close))

	var filter := LineEdit.new()
	filter.name = "EnemyFilter"
	filter.placeholder_text = "Filter by enemy or group"
	filter.clear_button_enabled = true
	column.add_child(filter)

	var states := CheckButton.new()
	states.text = "Show mob states"
	states.button_pressed = _show_mob_states
	states.toggled.connect(_set_mob_states)
	column.add_child(states)

	var scroll := ScrollContainer.new()
	scroll.name = "EnemyList"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var page := _page
	var fit_list := func() -> void:
		scroll.custom_minimum_size.y = clampf(page.size.y - 225.0, 110.0, 406.0)
	page.resized.connect(fit_list)
	fit_list.call()
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 5)
	scroll.add_child(list)

	var status := Label.new()
	status.text = ready_text
	status.add_theme_color_override(&"font_color", MUTED if hit else Ui.ALARM)
	column.add_child(status)
	_made.assign(_made.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_queued_for_deletion()))
	var away := _button("Remove spawned", func() -> void:
		remove_all()
		status.text = ready_text
		status.add_theme_color_override(&"font_color", MUTED if hit else Ui.ALARM))
	away.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away.disabled = _made.is_empty()
	away.pressed.connect(func() -> void: away.disabled = true)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	footer.add_child(away)
	footer.add_child(_button("Dev weapon", func() -> void:
		close()
		_segment.dev_weapon.open()))

	var sections := _fill_list(list, hit, status, away)
	var empty := Label.new()
	empty.text = "No matching enemies"
	empty.add_theme_color_override(&"font_color", MUTED)
	empty.hide()
	list.add_child(empty)
	filter.text_changed.connect(func(query: String) -> void:
		empty.visible = not _filter_list(sections, query)
		scroll.scroll_vertical = 0)
	filter.grab_focus()


func _fill_list(list: VBoxContainer, hit: Dictionary, status: Label, away: Button) -> Array[Dictionary]:
	var sections: Array[Dictionary] = []
	var heading: Label
	var grid: GridContainer
	for kind in KINDS:
		if not ResourceLoader.exists(kind.get("script", kind.get("scene", ""))):
			continue
		if heading == null or kind.group != heading.text:
			heading = Label.new()
			heading.text = kind.group
			heading.add_theme_color_override(&"font_color", ACCENT)
			list.add_child(heading)
			grid = GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override(&"h_separation", 5)
			grid.add_theme_constant_override(&"v_separation", 4)
			list.add_child(grid)
			sections.append({"heading": heading, "grid": grid})
		var item := _button(kind.title, func() -> void:
			if not hit.is_empty() and spawn(kind, hit.position, hit.normal):
				away.disabled = false
				status.text = "Spawned · " + kind.title
				status.add_theme_color_override(&"font_color", ACCENT)
			else:
				status.text = "No clear space nearby"
				status.add_theme_color_override(&"font_color", Ui.ALARM))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.disabled = hit.is_empty()
		if kind.get("scene", "") == DUMMY:
			var multiplier: float = kind.get("set", {}).get("size_multiplier", 1.0)
			item.tooltip_text = "Radius %.2f m · %.2f × dwarf radius" % [multiplier * MeleeDistance.DWARF_RADIUS, multiplier]
		grid.add_child(item)
	return sections


func _filter_list(sections: Array[Dictionary], query: String) -> bool:
	var words := query.strip_edges().to_lower()
	var any_match := false
	for section in sections:
		var heading: Label = section.heading
		var grid: GridContainer = section.grid
		var group_matches := words.is_empty() or heading.text.to_lower().contains(words)
		var occupied := false
		for item: Button in grid.get_children():
			item.visible = group_matches or item.text.to_lower().contains(words)
			occupied = occupied or item.visible
		heading.visible = occupied
		grid.visible = occupied
		any_match = any_match or occupied
	return any_match


func _button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 27.0
	button.pressed.connect(action)
	return button


func _panel_style() -> StyleBox:
	return _surface(PANEL_BG, EDGE, 12.0, 10.0)


func _spawn_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "monospace"])
	theme.default_font = font
	theme.default_font_size = 14
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var active := state == &"hover" or state == &"pressed"
		var fill := Color("#264248") if active else CONTROL_BG
		theme.set_stylebox(state, &"Button", _surface(fill, ACCENT if active else EDGE))
	theme.set_color(&"font_color", &"Button", LIGHT)
	theme.set_color(&"font_hover_color", &"Button", ACCENT)
	theme.set_color(&"font_pressed_color", &"Button", ACCENT)
	theme.set_color(&"font_disabled_color", &"Button", MUTED.darkened(0.25))
	var focus := _surface(Color.TRANSPARENT, ACCENT)
	focus.draw_center = false
	theme.set_stylebox(&"focus", &"Button", focus)
	theme.set_stylebox(&"focus", &"LineEdit", focus)
	theme.set_stylebox(&"normal", &"LineEdit", _surface(CONTROL_BG, EDGE, 8.0, 7.0))
	theme.set_color(&"font_color", &"LineEdit", LIGHT)
	theme.set_color(&"font_placeholder_color", &"LineEdit", MUTED)
	theme.set_stylebox(&"scroll", &"VScrollBar", _surface(PANEL_BG, PANEL_BG, 3.0, 0.0))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		theme.set_stylebox(state, &"VScrollBar", _surface(EDGE, EDGE, 3.0, 0.0))
	return theme


func _surface(fill: Color, outline: Color, sides := 8.0, top := 4.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = outline
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = sides
	box.content_margin_right = sides
	box.content_margin_top = top
	box.content_margin_bottom = top
	return box


func spawn(kind: Dictionary, at: Vector3, normal: Vector3) -> Node3D:
	var one: Node3D
	if kind.has("scene"):
		one = (load(kind.scene) as PackedScene).instantiate()
		if kind.has("script"):
			one.set_script(load(kind.script))
	else:
		one = (load(kind.script) as GDScript).new()
	var surface := _find_space(at, normal, kind, one)
	if surface.is_empty():
		one.free()
		return null
	at = surface.position
	normal = surface.normal
	var player := _segment.player
	var stroke := player.axe.strike_damage
	var steep := absf(normal.y) < 0.5
	var on_wall: bool = steep and kind.get("walls", false)
	var given := {"prey": player, "player": player, "webbing": _segment.webbing, "home": at, "finds_paths": true,
			"leg_worth": stroke, "hit_points": int(kind.get("set", {}).get("toughness", 3)) * stroke,
			"normal": normal, "on_the_floor": not on_wall}
	given.merge(kind.get("set", {}), true)
	for what: String in given:
		if what in one:
			one.set(what, given[what])
	var spot: Vector3 = surface.spot
	one.position = _segment.to_local(spot)
	if one is CragSpider:
		one.full_health *= maxi(stroke, 1)
	elif one is Goblin:
		_free_goblin(one, spot)
	_segment.add_child(one)
	if one is CragSpider:
		one.start_on_surface(at, normal)
	elif on_wall and one is BroodSpider:
		(one as BroodSpider).climb(at, normal)
	elif one is Spider:
		(one as Spider).alert()
	_made.append(one)
	return one


func _find_space(at: Vector3, normal: Vector3, kind: Dictionary, one: Node3D) -> Dictionary:
	var enemies := get_tree().get_nodes_in_group(&"enemies")
	var spot := _spawn_position(at, normal, kind, one)
	if _has_room(spot, enemies):
		return {"position": at, "normal": normal, "spot": spot}

	var axis := Vector3.RIGHT if absf(normal.x) < 0.8 else Vector3.FORWARD
	var along := axis.slide(normal).normalized()
	var space := _segment.get_world_3d().direct_space_state
	var exclude: Array[RID] = [_segment.player.get_rid()]
	for ring in range(1, SEARCH_RINGS + 1):
		for direction in DIRECTIONS:
			var angle := TAU * float(direction) / DIRECTIONS
			var offset := at + along.rotated(normal, angle) * (CLEARANCE * ring)
			var ray := PhysicsRayQueryParameters3D.create(
					offset + normal, offset - normal, SURFACES, exclude)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or normal.dot(hit.normal) < 0.7:
				continue
			spot = _spawn_position(hit.position, hit.normal, kind, one)
			if _has_room(spot, enemies):
				hit.spot = spot
				return hit
	return {}


func _spawn_position(at: Vector3, normal: Vector3, kind: Dictionary, one: Node3D) -> Vector3:
	if one is CragSpider:
		return at + normal * CragSpider.SURFACE_GAP
	if absf(normal.y) < 0.5:
		return at + normal * (0.05 if kind.get("walls", false) else 0.9)
	return at + Vector3.UP * (0.2 if one is Spider else 0.02)


func _has_room(spot: Vector3, enemies: Array[Node]) -> bool:
	for enemy in enemies:
		if enemy is Node3D and not enemy.is_queued_for_deletion() and _segment.is_ancestor_of(enemy):
			if spot.distance_squared_to(enemy.global_position) < CLEARANCE * CLEARANCE:
				return false
	return true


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
