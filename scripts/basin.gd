class_name Basin
extends Segment
## Act 1: the basin. From nothing on a beach to a repaired lift. This script puts the
## pieces in place and watches how far he has come; each piece has a script of its own.
##
## Scrap iron is what everything costs. The way through takes 3 for pitons at the least, 2
## for the axe and 5 for the saw blade, and there is more than that along it. The side
## platforms are how to afford a crossbow. The wreck never runs out, but takes time.

const AXE_DAMAGE := 5
const STEPS: Array[String] = ["the axe", "the hammer", "pitons", "the river", "the sawmill", "the cog", "the terraces", "the lift"]
## He can carry this much rope and reach this far with scrap iron: about two thirds of
## what the gear on the mountain does.
const GEAR := {"rope_length": 17.0, "longest_span": 4.9}
const TETHER := 2.2
const MARKER_REACH := 1.35
## What a defeat costs: this share of the iron he carries.
const LOSS := 0.34

const CAMPS: Array[Vector3] = [Vector3(-17, -6, 0.6), Vector3(-9, -68, -0.8), Vector3(20, -112, 2.4), Vector3(92, -40, 0.4), Vector3(112, 10, 2.0)]
const SCRAP: Array[Vector3] = [Vector3(-3, -3, 1), Vector3(5, -1.5, 1), Vector3(-9.5, -1, 1), Vector3(14, 0, 1), Vector3(27, -4, 1), Vector3(-38, -2, 1),
		# In the hall, and at the mill.
		Vector3(-26, -116, 2), Vector3(-15.5, -106, 1), Vector3(-17.5, -46, 1), Vector3(-39, -58, 1),
		# Up on things that take some climbing.
		Vector3(31, -17, 4), Vector3(102, -74, 4), Vector3(133, -59, 5), Vector3(-97, 6, 5), Vector3(-16, -131, 3), Vector3(48, -108, 2), Vector3(168, 10, 4)]
## Said once, the first time he comes near.
const REMARKS: Array[Dictionary] = [
	{"at": Vector3(-21, 8, -88), "near": 13.0, "text": "The clan's gate. Nobody has closed it."},
	{"at": Vector3(-34, 4, -44), "near": 15.0, "text": "The old sawmill. Something else lives here now."},
	{"at": Vector3(-56, 20, -92), "near": 11.0, "text": "All that water, held back by one log."},
	{"at": Vector3(70, 11, -45), "near": 8.0, "text": "The bridge wants a weight in the basket."},
	{"at": Vector3(120, 21, -27), "near": 7.0, "text": "A basket on this side. And one on the other."},
	{"at": Vector3(-88, 4, -21), "near": 8.0, "text": "This rock is loose. Better iron might get up it."},
	{"at": Vector3(140, 31, 2), "near": 9.0, "text": "The lift. Its axle is bare."},
]

const SAVE_EVERY := 20.0

var step := 0
var camp: Camp
var cog: Cog
var boy_seats: Array[LoadSeat] = []
var nests: Array[SpiderNest] = []
var bridges: Array[BasketBridge] = []
var river := LogRun.new()
var mill := Sawmill.new()
var station := LiftStation.new()
var mountain := BasinMountain.new()
var camps: Array[Camp] = []
var benches: Array[Vector3] = []
var sounds := BasinSounds.new()
var guide := BasinGuide.new()

var _remarks := REMARKS.duplicate(true)
var _dry := Transform3D.IDENTITY
var _clock := 0.0
var _prying := 0.0
var _lantern: LanternTool
var _hammer_on_anvil: Node3D
var _webs: Array[SpiderWeb] = []
var _pile := RollingLogs.new()
var _chain_on: Callable
var _until_save := SAVE_EVERY
var _ready_to_save := false
var _restored := false
var _covered := true
var _scene: BasinScenes
var _boy_at := Vector3.INF

@onready var land: BasinLand = $Land


func _init() -> void:
	set_meta(&"real_shadows", true)


func _enter_tree() -> void:
	RopeBase.gear = GEAR


func _exit_tree() -> void:
	RopeBase.gear = {}


func _ready() -> void:
	# Nothing here is kept from an earlier visit.
	RopeBase.forget_all()
	Zipline.forget_all()
	_build_place()
	super()
	_empty_his_pack()
	_furnish()
	hud.add_child(BasinCounts.new(player))
	player.place(Transform3D(Basis.IDENTITY, land.on(-6, 0.5, 0.8)))
	player.visual.rotation.y = 0.0
	rig.yaw = -0.35
	_dry = player.global_transform
	var saved := BasinSave.read() if BasinSave.on else {}
	if saved:
		_restore(saved)
	_ready_to_save = true
	_cover_until_lit()


func _build_place() -> void:
	land.build()
	add_child(mountain)
	mountain.build()
	var buildings := BasinBuildings.new()
	buildings.land = land
	add_child(buildings)
	buildings.build()
	var unstable := UnstableWall.new()
	add_child(unstable)
	unstable.build(land)
	var plants := BasinPlants.new()
	plants.land = land
	for spot in LogRun.TREES:
		plants.keep_clear.append(spot)
		plants.keep_clear.append(spot + Vector2(-5, 2))
	for spot in CAMPS:
		plants.keep_clear.append(Vector2(spot.x, spot.y))
	add_child(plants)
	plants.build()
	river.land = land
	add_child(river)
	river.build()


## The bridges lie level while the light is worked out, so their planks look right.
func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	for crossing in bridges:
		crossing.bridge.pose(true)
	await _look.dressed
	for crossing in bridges:
		crossing.bridge.pose(false)
		if crossing.is_held():
			crossing.bridge.set_share(1.0)
	await get_tree().process_frame
	if _boy_at != Vector3.INF:
		player.son.sit_at(_boy_at) # Now there is ground to sit on.
	cover.queue_free()
	_covered = false
	if not _restored and BasinSave.on:
		_show_scene().opening()
		await _scene.over
	else:
		hud.fade_from_white()
	if _restored:
		hud.say("Next: %s." % STEPS[step] if step < STEPS.size() else "The lift runs.", 4.0)
	else:
		hud.say("There used to be a hundred lanterns up there.", 5.0)


# --- What he has with him -------------------------------------------------------------------

func _empty_his_pack() -> void:
	for tool in player.tools:
		if tool is LanternTool:
			_lantern = tool
	player.leave_tools()
	player.learn(_lantern)
	for on_bar in Pack.BAR:
		if player.pack.tool_at(on_bar) == null:
			player.select(on_bar)
			break
	player.tether = TETHER
	player.axe.strike_damage = AXE_DAMAGE
	player.axe.slashes = false
	var hammer := player.hammer
	hammer.marker_reach = MARKER_REACH
	hammer.marker_start = 0.9
	hammer.piton_item = BasinGoods.PITONS
	hammer.most_pitons = BasinGoods.MOST[BasinGoods.PITONS]
	hammer.only_pitons = true
	# Soft iron: it takes more blows to drive in.
	hammer.perfect_sinks = 0.34
	hammer.good_sinks = 0.25
	hammer.miss_sinks = 0.07
	hammer.loose_sinks = 1.0


func _recipes() -> Array[Dictionary]:
	var pack := player.pack
	return [
		{"title": "axe", "about": "For wood, webs and spiders", "icon": func() -> Node3D: return player.axe.icon_model(), "needs": {BasinGoods.SCRAP: 2},
			"done": func() -> String: return "You have one" if player.axe in player.tools else ""},
		{"title": BasinGoods.PITONS, "about": "Soft iron. Pull them out again with X when you are done", "icon": BasinGoods.model.bind(BasinGoods.PITONS), "needs": {BasinGoods.SCRAP: 1},
			"done": func() -> String: return "Needs a hammer" if not player.hammer in player.tools else "No room for more" if pack.count(BasinGoods.PITONS) >= BasinGoods.MOST[BasinGoods.PITONS] else ""},
		{"title": BasinGoods.BLADE, "about": "Fits the saw at the mill", "icon": BasinGoods.model.bind(BasinGoods.BLADE), "needs": {BasinGoods.SCRAP: 5},
			"done": func() -> String: return "The saw has one" if mill.has_blade else "You have one" if pack.count(BasinGoods.BLADE) else ""},
		{"title": "crossbow", "about": "Bad, but it reaches. Four bolts with it", "icon": Crossbow.model, "needs": {BasinGoods.SCRAP: 12},
			"done": func() -> String: return "You have one" if _crossbow() else ""},
		{"title": BasinGoods.BOLTS, "about": "Three at a time", "icon": BasinGoods.model.bind(BasinGoods.BOLTS), "needs": {BasinGoods.SCRAP: 1},
			"done": func() -> String: return "Needs a crossbow" if _crossbow() == null else "No room for more" if pack.count(BasinGoods.BOLTS) >= BasinGoods.MOST[BasinGoods.BOLTS] else ""},
	]


func _crossbow() -> Crossbow:
	for tool in player.tools:
		if tool is Crossbow:
			return tool
	return null


func get_made(title: String) -> void:
	match title:
		"axe":
			player.learn(player.axe)
			_reach(1)
		"crossbow":
			player.learn(Crossbow.new())
			BasinGoods.give(player, BasinGoods.BOLTS, 4)
		BasinGoods.BOLTS:
			BasinGoods.give(player, title, 3)
		_:
			BasinGoods.give(player, title, 1)
			if title == BasinGoods.PITONS:
				_reach(3)


func open_workbench(_hands: Hands) -> void:
	var page := CraftPage.new(player, _recipes())
	page.made.connect(func(recipe: Dictionary) -> void: get_made(recipe.title))
	add_child(page)


func take_hammer() -> void:
	if _hammer_on_anvil:
		_hammer_on_anvil.queue_free()
		_hammer_on_anvil = null
	player.learn(player.hammer)
	_reach(2)


## For the tests and the key that skips ahead: how far he has come.
func _reach(which: int) -> void:
	if which > step:
		step = which
		save_soon()


# --- What stands about -----------------------------------------------------------------------

func _furnish() -> void:
	for spot in SCRAP:
		add_child(ScrapPile.new(land.on(spot.x, spot.y, 0.05), roundi(spot.z)))
	for i in CAMPS.size():
		var place := Camp.new()
		place.player = player
		place.position = land.on(CAMPS[i].x, CAMPS[i].y)
		place.rotation.y = CAMPS[i].z
		place.lit.connect(_rest_at)
		add_child(place)
		camps.append(place)
	_rest_at(camps[0])
	camps[0].light()
	_put_workbench(land.on(-9.5, -5.5), 0.5)
	_put_workbench(Vector3(-24.6, BasinPlan.HALL_FLOOR, -119.0), 1.2)
	_put_workbench(land.on(-13.5, -44), -1.3)
	_put_hammer(Vector3(-21, BasinPlan.HALL_FLOOR + 0.6, -121.2))
	Handle.make(self, Vector3(5.2, 0.7, 0.3), _offer_wreck, _pry)
	_put_nests()
	mill.player = player
	mill.river = river
	add_child(mill)
	mill.said.connect(hud.say.bind(2.5))
	mill.cog_cut.connect(func(made: Cog) -> void:
		cog = made
		_reach(6)
		hud.say("A new cog for the lift. It goes where the boy sits.", 4.0))
	boy_seats.append(mill.lever)
	river.broke.connect(func() -> void:
		_reach(4)
		hud.say("There it goes.", 3.0))
	river.arrived.connect(func(count: int) -> void:
		if count == 1:
			hud.say("Logs at the sawmill.", 3.0))
	_pile.player = player
	add_child(_pile)
	_put_bridges()
	station.player = player
	station.land = land
	add_child(station)
	station.build()
	station.repaired.connect(_finish)
	boy_seats.append(station.brake)
	sounds.player = player
	add_child(sounds)
	river.broke.connect(sounds.let_the_river_go.bind(self))
	BasinSounds.hum(self, Vector3(-58, 19.5, -100), "stream", -3.0, 7.0, 55.0) # Above the jam it always runs.
	guide.basin = self
	add_child(guide)


func _put_workbench(at: Vector3, turn: float) -> void:
	var bench := Node3D.new()
	bench.position = at
	bench.rotation.y = turn
	add_child(bench)
	benches.append(at + Vector3.UP)
	var made := BasinBuilder.new(11).use(BasinPaint.WOOD, BasinBuildings.TIMBER, BasinBuildings.PLANK)
	made.block(Vector3(0, 0.86, 0), Vector3(2.4, 0.2, 1.0))
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.36, 0.36]:
			made.block(Vector3(x, 0.4, z), Vector3(0.2, 0.9, 0.2))
	made.block(Vector3(0, 0.28, 0), Vector3(2.0, 0.1, 0.8))
	made.use(BasinPaint.PALE, BasinBuildings.IRON.lightened(0.1))
	made.block(Vector3(-0.65, 1.06, 0), Vector3(0.34, 0.24, 0.3))
	made.block(Vector3(-0.65, 1.26, 0), Vector3(0.72, 0.18, 0.34))
	made.use(BasinPaint.PALE, BasinGoods.RUST)
	made.block(Vector3(0.35, 0.99, 0.1), Vector3(0.7, 0.05, 0.12), 0.4)
	made.block(Vector3(0.7, 1.0, -0.2), Vector3(0.4, 0.07, 0.1), -0.7)
	made.finish(bench, "Workbench", 4)
	BasinBuildings.glow(bench, Vector3(1.0, 1.16, -0.3), Vector3(0.18, 0.36, 0.18))
	Handle.make(bench, Vector3(0, 0.6, 0.6), func(_hands: Hands) -> String: return "E: work at the bench", open_workbench)


func _put_hammer(at: Vector3) -> void:
	var anvil := BasinBuilder.new(12).use(BasinPaint.PALE, BasinBuildings.IRON.lightened(0.14))
	anvil.block(at + Vector3(0, 0.3, 0), Vector3(1.3, 0.6, 0.9))
	anvil.block(at + Vector3(0, 0.75, 0), Vector3(0.8, 0.4, 0.6))
	anvil.block(at + Vector3(0, 1.08, 0), Vector3(2.0, 0.36, 0.8))
	anvil.finish(self, "Anvil", 4)
	_hammer_on_anvil = Node3D.new()
	_hammer_on_anvil.position = at + Vector3(0, 1.36, 0)
	_hammer_on_anvil.rotation.y = 0.5
	add_child(_hammer_on_anvil)
	var tool := BasinBuilder.new(13).use(BasinPaint.WOOD, Color(0.62, 0.42, 0.24))
	tool.block(Vector3.ZERO, Vector3(1.1, 0.09, 0.09))
	tool.use(BasinPaint.PALE, BasinGoods.STEEL)
	tool.block(Vector3(0.5, 0.02, 0), Vector3(0.24, 0.24, 0.5))
	tool.part(_hammer_on_anvil)
	BasinBuildings.glow(self, at + Vector3(0, 5.4, -1.8), Vector3(0.5, 0.7, 0.3))
	var over := OmniLight3D.new()
	over.light_color = Color(1.0, 0.72, 0.4)
	over.light_energy = 2.0
	over.omni_range = 7.0
	over.position = at + Vector3(0, 3.6, 1.0)
	add_child(over)
	var handle := Handle.make(self, at + Vector3(0, 0.7, 0.6), func(_hands: Hands) -> String:
		return "E: take the hammer" if _hammer_on_anvil else "", Callable())
	handle.action = func(_hands: Hands) -> void:
		take_hammer()
		hud.say("A climber's hammer. Pitons can be made at the bench.", 4.0)


## Slow, but it never runs out: nobody gets stuck for want of iron.
func _offer_wreck(_hands: Hands) -> String:
	return "Prying…" if _prying > 0.0 else "E: pry iron off the wreck"


func _pry(_hands: Hands) -> void:
	if _prying <= 0.0:
		_prying = 3.0
		Effects.play(self, Vector3(6, 1, 3), Effects.crack(), 0.6, -2.0)


func _put_nests() -> void:
	# Place, most at once, pause, every so many a big one, iron.
	for spot: Array in [[Vector2(-23, -42.5), 2, 8.0, 0, 2], [Vector2(-21.5, -57), 2, 9.0, 0, 2], [Vector2(-37, -56.5), 3, 7.0, 3, 3],
			[Vector2(-26.5, -110), 2, 10.0, 0, 2], [Vector2(-13, -128), 3, 8.0, 4, 3]]:
		var nest := SpiderNest.new()
		nest.player = player
		nest.position = land.on(spot[0].x, spot[0].y, -0.05)
		nest.most = spot[1]
		nest.pause = spot[2]
		nest.big_every = spot[3]
		nest.iron = spot[4]
		add_child(nest)
		nests.append(nest)
	mill.nests = nests.slice(0, 3)
	for nest in mill.nests:
		nest.gone.connect(func() -> void:
			if mill.nests.filter(func(other: Variant) -> bool: return is_instance_valid(other) and other.health > 0).is_empty():
				hud.say("The mill is quiet again.", 3.5))
	var y := BasinPlan.YARD_LEVEL
	for web: Array in [[Vector3(-31.0, y, -47.0), 0.0, Vector2(6.0, 4.4)], [Vector3(-39.0, y, -46.0), 0.5, Vector2(6.0, 5.0)], [Vector3(-30.2, y, -53.4), 0.1, Vector2(7.0, 4.6)],
			[Vector3(-42.6, y, -54.4), 1.5, Vector2(6.0, 5.0)], [Vector3(-21, BasinPlan.HALL_FLOOR, -112.0), 0.0, Vector2(9.6, 6.0)]]:
		_webs.append(SpiderWeb.new(web[0], web[1], web[2]))
		add_child(_webs[-1])


func _put_bridges() -> void:
	var first := BasketBridge.new()
	first.position = Vector3(73.8, BasinPlan.LOW + 0.12, -45)
	first.rotation.y = -PI / 2.0
	add_child(first)
	first.build(10.2, 74.0, [Vector3(3.8, 0.0, 2.2)] as Array[Vector3])
	bridges.append(first)
	_put_chain(first, land.on(86.2, -42.2))
	var second := BasketBridge.new()
	second.position = Vector3(120, BasinPlan.MIDDLE + 0.12, -23.4)
	second.rotation.y = PI
	add_child(second)
	second.build(10.6, -72.0, [Vector3(4.0, 0.0, 2.4), Vector3(4.0, 0.0, -13.0)] as Array[Vector3])
	bridges.append(second)
	for crossing in bridges:
		boy_seats.append_array(crossing.seats)
	second.levelled.connect(_reach.bind(7))


## Beyond the first bridge its chain can be hooked on, and then it stays down.
func _put_chain(crossing: BasketBridge, at: Vector3) -> void:
	var post := BasinBuilder.new(14).use(BasinPaint.PALE, BasinBuildings.STONE)
	post.block(at + Vector3.UP * 0.7, Vector3(0.8, 1.6, 0.8))
	post.use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	post.block(at + Vector3.UP * 1.6, Vector3(0.5, 0.3, 0.5))
	post.finish(self, "ChainPost", 4)
	var chain := Drawbridge.link(self)
	chain.hide()
	var handle := Handle.make(self, at + Vector3.UP * 0.6, func(_hands: Hands) -> String:
		return "E: hook the chain on" if crossing.bridge.is_level() and not crossing.chained else "", Callable())
	_chain_on = func() -> void:
		crossing.chained = true
		crossing.bridge.set_share(1.0)
		Drawbridge.stretch(chain, at + Vector3.UP * 1.5, crossing.bridge.leaf_point(1.0))
		chain.show()
		save_soon()
	handle.action = func(_hands: Hands) -> void:
		_chain_on.call()
		Effects.play(self, at, Effects.clang(), 0.8, 2.0)
		hud.say("Now the bridge stays down.", 3.0)


# --- As he goes ---------------------------------------------------------------------------

func _show_scene() -> BasinScenes:
	_scene = BasinScenes.new()
	_scene.basin = self
	add_child(_scene)
	return _scene


## Whether he has other things to think of than where to go.
func is_away() -> bool:
	return _covered or _busy or is_instance_valid(_scene)


func _physics_process(delta: float) -> void:
	sounds.step = step
	if step < STEPS.size() and not is_away():
		_clock += delta
	if _prying > 0.0:
		_prying -= delta
		if player.global_position.distance_to(Vector3(5.4, 0.6, 1.6)) > 3.5:
			_prying = 0.0
		elif _prying <= 0.0:
			BasinGoods.give(player, BasinGoods.SCRAP, 1)
			player.notice.emit("+1 %s" % BasinGoods.SCRAP)
			Effects.play(self, Vector3(6, 1, 3), Effects.clang(), 1.4, -6.0)
	for remark in _remarks:
		if player.global_position.distance_to(remark.at) < remark.near:
			hud.say(remark.text, 4.5)
			_remarks.erase(remark)
			break
	_mind_the_water()
	_until_save -= delta
	if _until_save <= 0.0:
		save()


func _mind_the_water() -> void:
	if _busy or player.state == Player.State.FLY:
		return
	var feet := player.global_position + Vector3.DOWN * Player.HALF_HEIGHT
	var here := Vector2(feet.x, feet.z)
	if feet.y < 19.0 and feet.y > 15.0 and here.y < -84.0 and BasinPlan.to_line(BasinPlan.RIVER, here) < 5.5:
		hud.say("The river takes no passengers.", 3.0)
		_put_back(player.place.bind(_dry))
	elif feet.y < -1.15:
		hud.say("Too deep. Dwarves do not float.", 3.0)
		_put_back(player.place.bind(_dry))
	elif player.is_on_floor() and feet.y > -0.3 and not BasinPlan.to_line(BasinPlan.RIVER, here) < 7.0:
		_dry = player.global_transform


func _rest_at(place: Camp) -> void:
	for other in camps:
		other.remove_meta(&"current")
	place.set_meta(&"current", true)
	camp = place
	save_soon()


## He wakes up by the last fire, bandaged. It has cost him time and some of his iron, and
## the spiders have had time as well.
func _on_died() -> void:
	if _busy:
		return
	_busy = true
	await hud.fade_to_white().finished
	var lost := floori(player.pack.count(BasinGoods.SCRAP) * LOSS)
	player.pack.take(BasinGoods.SCRAP, lost)
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		if enemy is Spider:
			enemy.queue_free()
	for nest: Variant in nests:
		if is_instance_valid(nest):
			nest.recover()
	player.health = player.max_health
	player.last_safe = camp.bed().translated(Vector3.UP * 0.75)
	player.respawn()
	player.visual.rotation.y = camp.bed().basis.get_euler().y
	_fetch_boy()
	_bandage()
	rig.snap_behind()
	await get_tree().create_timer(0.8).timeout
	_busy = false
	hud.fade_from_white()
	hud.say("The boy has bandaged you, and waited." + ("\nOn the way here you lost %d %s." % [lost, BasinGoods.SCRAP] if lost else ""), 6.0)


## Wherever he sat, he is by his father's side now.
func _fetch_boy() -> void:
	for seat in boy_seats:
		seat.forget_boy()
	player.son.sit_at(camp.boy_place())


## A white band round the head, for a while.
func _bandage() -> void:
	var head := player.visual.find_child("Head", true, false) as Node3D
	if head == null or head.has_node(^"Bandage"):
		return
	var band := BasinBuilder.new(1).use(BasinPaint.PALE, Color(0.93, 0.90, 0.82))
	band.round_beam(Vector3(0, 0.46, 0.01), Vector3(0.03, 0.56, 0.01), 0.325, 0.29, 10)
	band.box(Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.31, 0.46, 0.12)), Vector3(0.04, 0.3, 0.09))
	var part := MeshInstance3D.new()
	part.name = "Bandage"
	part.mesh = band.to_mesh()
	part.material_override = band.material()
	head.add_child(part)
	get_tree().create_timer(90.0, false).timeout.connect(part.queue_free)


func _finish() -> void:
	if step >= STEPS.size():
		mountain.light_up()
		return # Already done when he was here last.
	_reach(STEPS.size())
	get_tree().create_timer(5.0, false).timeout.connect(mountain.light_up)
	save()
	await get_tree().create_timer(2.0, false).timeout
	_show_scene().ending(maxi(roundi(_clock / 60.0), 1))


# --- Carrying on another day ------------------------------------------------------------------

## In a moment, when what has just happened has settled.
func save_soon() -> void:
	_until_save = minf(_until_save, 1.5)


func _notification(what: int) -> void:
	# The menu is up, or the window is being closed.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func save() -> void:
	_until_save = SAVE_EVERY
	if not _ready_to_save or _covered or _busy or player.health <= 0.0 or not is_inside_tree():
		return
	var pack := player.pack
	var goods := {}
	for title: String in [BasinGoods.SCRAP, BasinGoods.PITONS, BasinGoods.BLADE, BasinGoods.PLANKS, BasinGoods.BOLTS]:
		goods[title] = pack.count(title)
	# His ropes are not kept, but the pitons in them are.
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		for i in line.nails.size():
			if not line.is_anchor(i + 1):
				goods[BasinGoods.PITONS] += 1
	goods[BasinGoods.PITONS] = mini(goods[BasinGoods.PITONS], BasinGoods.MOST[BasinGoods.PITONS])
	var bow := _crossbow()
	if bow:
		goods[BasinGoods.BOLTS] += bow.rounds
	var iron := []
	for pile in find_children("*", "ScrapPile", false, false):
		if not pile.is_queued_for_deletion():
			iron.append([pile.position, pile.amount])
	var stands := func(thing: Variant) -> bool: return is_instance_valid(thing) and thing.health > 0
	var son := player.son
	BasinSave.write({
		"clock": _clock, "step": step, "at": _dry.origin, "turn": player.visual.rotation.y, "yaw": rig.yaw, "health": player.health, "most_health": player.max_health,
		"goods": goods, "axe": player.axe in player.tools, "hammer": player.hammer in player.tools, "crossbow": bow != null,
		"iron": iron, "nests": nests.map(stands), "webs": _webs.map(stands),
		"camp": camps.find(camp), "lit": camps.map(func(place: Camp) -> bool: return place.is_lit),
		"river": river.free, "logs": river.logs(), "felled": river.felled(), "rolled": _pile.has_rolled(),
		"blade": mill.has_blade, "chained": bridges[0].chained,
		"boy_in": _seats().find_custom(func(seat: LoadSeat) -> bool: return seat.boy != null),
		"boy_at": son.global_position + Vector3.DOWN * Son.SIT if son.state == Son.State.WAITING else Vector3.INF,
		"cog": cog != null, "cog_in": _seats().find_custom(func(seat: LoadSeat) -> bool: return seat.cog != null),
		"cog_at": cog.global_position if cog and cog.is_lying() else Vector3.INF,
		"said": _remarks.map(func(remark: Dictionary) -> String: return remark.text),
	})


func _seats() -> Array[LoadSeat]:
	return boy_seats + ([station.axle] as Array[LoadSeat])


## Puts everything back as it was, before the first picture is shown.
func _restore(saved: Dictionary) -> void:
	_restored = true
	_clock = saved.clock
	step = saved.step
	if saved.axe:
		player.learn(player.axe)
	if saved.hammer:
		_hammer_on_anvil.queue_free()
		_hammer_on_anvil = null
		player.learn(player.hammer)
	if saved.crossbow:
		player.learn(Crossbow.new())
	for title: String in saved.goods:
		BasinGoods.give(player, title, saved.goods[title])
	player.health = saved.health * player.max_health / float(saved.get("most_health", 5)) # He had 5 once.
	for pile in find_children("*", "ScrapPile", false, false):
		pile.queue_free()
	for one: Array in saved.iron:
		add_child(ScrapPile.new(one[0], one[1]))
	for i in nests.size():
		if not saved.nests[i]:
			nests[i].free()
	for i in _webs.size():
		if not saved.webs[i]:
			_webs[i].queue_free()
	for i in camps.size():
		if saved.lit[i] and not camps[i].is_lit:
			camps[i].light(true)
	_rest_at(camps[saved.camp])
	river.restore(saved.river, saved.logs, saved.felled)
	if saved.river:
		sounds.let_the_river_go(self, true)
	if saved.rolled:
		_pile.restore()
	if saved.blade:
		mill.fit_blade(true)
	if saved.chained:
		_chain_on.call()
	if saved.cog:
		cog = Sawmill.make_cog(player, saved.cog_at if saved.cog_at != Vector3.INF else saved.at as Vector3)
		mill.cog = cog
		cog.wait_for_ground()
	if saved.boy_in >= 0:
		_seats()[saved.boy_in].take_in(player.son)
	elif saved.boy_at != Vector3.INF:
		_boy_at = saved.boy_at
		player.son.sit_at(_boy_at)
	if saved.cog_in >= 0:
		_seats()[saved.cog_in].take_in(cog)
	elif cog and saved.cog_at == Vector3.INF:
		cog.to_back()
	_remarks = _remarks.filter(func(remark: Dictionary) -> bool: return remark.text in saved.said)
	player.place(Transform3D(Basis(Vector3.UP, saved.turn as float), (saved.at as Vector3) + Vector3.UP * 0.05))
	rig.yaw = saved.yaw
	_dry = player.global_transform


# --- Skipping ahead ------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"shortcut"):
		skip()
	else:
		super(event)


## The M key: does what is next for him and puts him where he can go on from there.
func skip() -> void:
	if is_away() or step >= 7:
		return
	var where := Vector3.INF
	match step:
		0:
			get_made("axe")
			where = land.on(-21, -84)
		1:
			take_hammer()
			where = Vector3(-21, BasinPlan.HALL_FLOOR, -117.5)
		2:
			BasinGoods.give(player, BasinGoods.PITONS, 4)
			_reach(3)
			where = land.on(-52.5, -91)
		3:
			river.release()
			where = land.on(-14, -40)
		4:
			for nest: Variant in mill.nests:
				if is_instance_valid(nest):
					nest.take_blast(player.global_position)
			for web in find_children("*", "SpiderWeb", false, false):
				web.queue_free()
			mill.fit_blade()
			_reach(5)
			where = land.on(-28, -45.5)
		5:
			cog = Sawmill.make_cog(player, land.on(63, -47, 0.13))
			mill.cog = cog
			_reach(6)
			where = land.on(61, -43)
		6:
			_chain_on.call()
			_fetch_boy()
			player.son.sit_at(land.on(118, -30))
			for seat in boy_seats:
				seat.cog = null
			if player.back_load:
				cog.put_down(land.on(121, -31))
			else:
				cog.seat = null
				cog.reparent(self)
				cog.global_transform = Transform3D(Basis.IDENTITY, land.on(121, -31, 0.13))
			_reach(7)
			where = land.on(119, -33)
	player.unhook()
	player.place(Transform3D(player.visual.basis, where + Vector3.UP * 0.75))
	_dry = player.global_transform
	rig.snap_behind()
	hud.say("Skipped to: %s" % STEPS[mini(step, STEPS.size() - 1)], 2.5)
