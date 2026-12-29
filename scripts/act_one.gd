class_name ActOne
extends Segment
## Act 1, made from the tiles of the showroom. From a beach to the first ride on the lift: the
## lift in the middle is broken and wants a cogwheel, and when it has one it turns out that the
## other end, above the gorge, wants one too.
##
## This script puts the pieces in place and knows how far he has come. The sawmill (MillPart)
## and the gorge (GorgeClimb) are parts that are shared with their own test maps. Change them
## there. The land is act_one_land.gd, the lift act_one_lift.gd and ski_lift.gd.

enum { GEAR_UP, SEE_LIFT, GATHER_COG, FIT_FIRST, SECOND_COG, UP_THE_WALL, RIDE, DONE }

const TITLES: Array[String] = ["the axe", "the lift", "a cog", "the lift", "one more cog", "the gorge", "the ride", "done"]
const AXE_DAMAGE := 5
const CROSSBOW_IRON := 8
const LOSS := 0.34
const SAVE_EVERY := 20.0
## The log across the lip of the river, over the sawmill.
const KEY_LOG := Vector3(-76, 34.6, -157)
const CAMPS: Array[Vector3] = [Vector3(-9, -8, 0.6), Vector3(12, -76, -0.8), Vector3(69, -58, 0.4), Vector3(129, -20, 2.0)]
## X, Z and how many. The way through takes 2 for the axe and 3 for each cog.
const SCRAP: Array[Vector3] = [Vector3(-3, -4, 1), Vector3(6, -4, 1), Vector3(-15, -3, 1), Vector3(16, -6, 1), Vector3(-6, -22, 1), Vector3(24, -52, 1), Vector3(38, -72, 1),
		Vector3(-9, -83, 2), Vector3(-36, -98, 2), Vector3(-44, -119, 2), Vector3(-93, -116, 2), Vector3(-26, -68, 2), Vector3(60, -80, 2),
		# For those who climb or look around.
		Vector3(-34, -28, 4), Vector3(40, -27, 4), Vector3(-105, -30, 4), Vector3(28, -120, 3), Vector3(8, -134, 3), Vector3(-116, -52, 5), Vector3(116, 4, 3), Vector3(110, -156, 4),
		# The goblins'.
		Vector3(118, -145, 2), Vector3(140, -132, 2), Vector3(152, -150, 3), Vector3(131.5, -164.5, 6), Vector3(136.5, -164.8, 5)]
const REMARKS: Array[Dictionary] = [
	{"at": Vector3(-40, 15, -88), "near": 12.0, "text": "The old sawmill. Something else lives here now."},
	{"at": Vector3(-76, 34, -166), "near": 14.0, "text": "All that water, held back by one log."},
	{"at": Vector3(88, 9, -112), "near": 12.0, "text": "Somebody has been building. Nobody seems to be home."},
	{"at": Vector3(143, 12, -160), "near": 27.0, "text": "The clan's door. It is shut, and the marks on it are new."},
	{"at": Vector3(82, 17, -50), "near": 9.0, "text": "The way into the mountain."},
	{"at": Vector3(150, 52, -22), "near": 10.0, "text": "Another valley. Nobody told you about this one."},
]

var step := GEAR_UP
var camp: Camp
var cogs: Array[Cog] = []
## The one the goblins have, until he takes it.
var stolen: Cog
var mill := MillPart.new()
var gorge := GorgeClimb.new()
var yard := GoblinYard.new()
var lift := ActOneLift.new()
var webbing: Webbing
var roll: DodgeRoll
var execution: Execution
var guide := ActOneGuide.new()
var camps: Array[Camp] = []
var bench := Vector3.ZERO
var gear := Vector3.ZERO
var boat := Vector3.ZERO

var _remarks := REMARKS.duplicate(true)
var _dry := Transform3D.IDENTITY
var _clock := 0.0
var _prying := 0.0
var _gear_left: Node3D
var _key := Choppable.new()
var _until_save := SAVE_EVERY
var _ready_to_save := false
var _covered := true
var _restored := false
var _scene: BasinScenes
var _waters: Array[Node3D] = []

@onready var land: ActOneLand = $Land


func _enter_tree() -> void:
	RopeBase.gear = Basin.GEAR


func _exit_tree() -> void:
	RopeBase.gear = {}


func _ready() -> void:
	RopeBase.forget_all()
	Zipline.forget_all()
	_build_place()
	super()
	player.collision_mask |= CargoLift.RAIL_LAYER
	_empty_his_pack()
	_learn_to_fight()
	_furnish()
	hud.add_child.call_deferred(BasinCounts.new(player))
	player.place(Transform3D(Basis.IDENTITY, land.on(Vector2(-3, -5), 0.8)))
	rig.snap_behind()
	_dry = player.global_transform
	var saved := ActOneSave.read()
	if saved:
		_restore(saved)
	_ready_to_save = true
	_cover_until_lit()


func _build_place() -> void:
	land.build()
	for title: String in ["Fall", "Stream", "LowerStream", "StreamFall"]:
		_waters.append(land.get_node("Baked/" + title))


func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	await _look.dressed
	await get_tree().process_frame
	cover.queue_free()
	_covered = false
	if _restored:
		hud.fade_from_white()
		hud.say("Next: %s." % TITLES[step], 4.0)
	elif ActOneSave.on:
		_scene = _show_scene()
		_scene.call(&"opening")
		await _scene.over
		hud.say("The clan had a lift here once.", 5.0)
	else:
		hud.fade_from_white()


func _show_scene() -> ActOneScenes:
	var scene := ActOneScenes.new()
	scene.basin = self
	add_child(scene)
	return scene


## Whether he has other things to think of than where to go.
func is_away() -> bool:
	return _covered or _busy or is_instance_valid(_scene) or yard.alarm or gorge.is_busy()


# --- What he has with him ------------------------------------------------------------------

func _empty_his_pack() -> void:
	var lantern: LanternTool
	for tool in player.tools:
		if tool is LanternTool:
			lantern = tool
	player.leave_tools()
	player.learn(lantern)
	for on_bar in Pack.BAR:
		if player.pack.tool_at(on_bar) == null:
			player.select(on_bar)
			break
	player.tether = Basin.TETHER
	player.axe.strike_damage = AXE_DAMAGE
	player.axe.slashes = false
	var hammer := player.hammer
	hammer.marker_reach = Basin.MARKER_REACH
	hammer.marker_start = 0.9
	hammer.piton_item = BasinGoods.PITONS
	hammer.most_pitons = BasinGoods.MOST[BasinGoods.PITONS]
	hammer.only_pitons = true
	hammer.perfect_sinks = 0.34
	hammer.good_sinks = 0.25
	hammer.miss_sinks = 0.07


## Rolling out of the way and finishing off what is weak, in the whole act.
func _learn_to_fight() -> void:
	webbing = Webbing.new(player)
	roll = DodgeRoll.new(player, webbing)
	execution = Execution.new(player, webbing)
	execution.executed.connect(roll.give_one)
	for part: Node in [webbing, roll, execution]:
		add_child(part)
	var extra := DuelHud.new()
	extra.roll = roll
	extra.execution = execution
	extra.rig = rig
	extra.marker = hud.marker
	hud.add_child(extra)
	hud.move_child(extra, 0)


func _recipes() -> Array[Dictionary]:
	var pack := player.pack
	return [
		{"title": "axe", "about": "For wood, webs and spiders", "icon": func() -> Node3D: return player.axe.icon_model(), "needs": {BasinGoods.SCRAP: 2},
			"done": func() -> String: return "You have one" if player.axe in player.tools else ""},
		{"title": BasinGoods.PITONS, "about": "Soft iron. Pull them out again with X when you are done", "icon": BasinGoods.model.bind(BasinGoods.PITONS), "needs": {BasinGoods.SCRAP: 1},
			"done": func() -> String: return "Needs a hammer" if not player.hammer in player.tools else "No room for more" if pack.count(BasinGoods.PITONS) >= BasinGoods.MOST[BasinGoods.PITONS] else ""},
		{"title": "crossbow", "about": "Bad, but it reaches. Four bolts with it", "icon": Crossbow.model, "needs": {BasinGoods.SCRAP: CROSSBOW_IRON},
			"done": func() -> String: return "You have one" if _crossbow() else ""},
		{"title": BasinGoods.BOLTS, "about": "Three at a time", "icon": BasinGoods.model.bind(BasinGoods.BOLTS), "needs": {BasinGoods.SCRAP: 1},
			"done": func() -> String: return "Needs a crossbow" if _crossbow() == null else "No room for more" if pack.count(BasinGoods.BOLTS) >= BasinGoods.MOST[BasinGoods.BOLTS] else ""},
	]


func _crossbow() -> Crossbow:
	for tool in player.tools:
		if tool is Crossbow:
			return tool
	return null


## Strong enough for the green eggs in the mill, from a distance.
func _new_crossbow() -> Crossbow:
	var bow := Crossbow.new()
	bow.damage = 3
	bow.shot_range = 24.0
	return bow


func get_made(title: String) -> void:
	match title:
		"axe":
			player.learn(player.axe)
			_reach(SEE_LIFT)
		"crossbow":
			player.learn(_new_crossbow())
			BasinGoods.give(player, BasinGoods.BOLTS, 4)
		BasinGoods.BOLTS:
			BasinGoods.give(player, title, 3)
		_:
			BasinGoods.give(player, title, 1)


func open_workbench(_hands: Hands) -> void:
	var page := CraftPage.new(player, _recipes())
	page.made.connect(func(recipe: Dictionary) -> void: get_made(recipe.title))
	add_child(page)


func take_gear() -> void:
	if _gear_left:
		_gear_left.queue_free()
		_gear_left = null
		player.learn(player.hammer)
		BasinGoods.give(player, BasinGoods.PITONS, GorgeClimb.PITONS)
		save_soon()


func _reach(which: int) -> void:
	if which > step:
		step = which
		save_soon()


# --- What stands about ----------------------------------------------------------------------

## The ground anywhere, also where a part of its own is.
func floor_at(p: Vector2, up := 0.0) -> Vector3:
	var level := land.surface(p.x, p.y)
	if ActOneLand.MILL.has_point(p):
		level = ActOneLand.SHELF
	elif ActOneLand.GORGE.has_point(p) and level < 0.0:
		level = ActOneLand.ENTRANCE
	return Vector3(p.x, level + up, p.y)


func _furnish() -> void:
	add_child(mill)
	mill.setup(player, hud, webbing)
	mill.cleared.connect(func() -> void:
		hud.say("The mill is quiet again. But the saw stands still." if not mill.water else "The mill is quiet again.", 4.0)
		save_soon())
	mill.progressed.connect(save_soon)
	mill.cog_cut.connect(func(made: Cog) -> void:
		cogs.append(made)
		hud.say("A new cog. It goes where the boy sits.", 4.0)
		save_soon())
	add_child(gorge)
	gorge.setup(player, hud)
	for spot in SCRAP:
		add_child(ScrapPile.new(floor_at(Vector2(spot.x, spot.y), 0.05), roundi(spot.z)))
	for spot in CAMPS:
		var place := ActOneCamp.new()
		place.player = player
		place.position = land.on(Vector2(spot.x, spot.y))
		place.rotation.y = spot.z
		place.lit.connect(_rest_at)
		add_child(place)
		camps.append(place)
	_rest_at(camps[0])
	camps[0].light(true)
	bench = land.on(ActOneLand.BENCH)
	for one: Array in [[ActOneLand.BENCH, -0.4], [ActOneLand.STAGE_BENCH, 2.2]]:
		var table := land.on(one[0])
		table.y -= 1.1 if land.surface(one[0].x + 2.6, one[0].y) < table.y - 0.7 else 0.0 # Not its own top.
		Handle.make(self, table + Vector3(sin(one[1]), 0, cos(one[1])) * 0.7 + Vector3.UP * 0.6, func(_hands: Hands) -> String: return "E: work at the bench", open_workbench)
	_put_gear()
	boat = floor_at(Vector2(4, 1), 0.2)
	Handle.make(self, boat + Vector3(-1.0, 0.2, -2.6), func(_hands: Hands) -> String:
		return "Prying…" if _prying > 0.0 else "E: pry iron off the boat", func(_hands: Hands) -> void:
		if _prying <= 0.0:
			_prying = 3.0
			Effects.play(self, boat, Effects.crack(), 0.6, -2.0))
	_put_key_log()
	add_child(lift)
	lift.raise(player, land.on(ActLift.LOW), _brink())
	lift.broken_cog_fell.connect(func() -> void:
		_reach(GATHER_COG)
		hud.title("Out of order", "The cog is broken. The sawmill used to cut them.", 6.0))
	lift.first_fitted.connect(func() -> void:
		_reach(SECOND_COG)
		hud.title("Still nothing", "The cable goes on up, to another lift above the gorge.\nThat one must be missing its cog as well.", 8.0))
	lift.runs_now.connect(func() -> void:
		_reach(RIDE)
		hud.title("It runs. Barely.", "It is on its way up. Step on when it comes, and take the lever.", 7.0))
	lift.set_off_with_him.connect(_finish)
	add_child(yard)
	yard.setup(player, land)
	yard.sprung.connect(func() -> void: hud.say("Not empty.", 3.0))
	yard.left_alone.connect(func() -> void:
		if player.health > 0.0:
			hud.say("They will not follow you out here.", 3.5))
	stolen = make_cog(player, ActOneLand.HEAP + Vector3.UP * Cog.LYING)
	cogs.append(stolen)
	guide.basin = self
	add_child(guide)
	BasinSounds.hum(self, Vector3(-40, 33, -186), "stream", -2.0, 9.0, 90.0)
	for sound: Array in [["res://sounds/high_basin.ogg", &"Music", -7.0], ["res://sounds/basin/birds.ogg", &"Ambience", -16.0], ["res://sounds/basin/sea.ogg", &"Ambience", -17.0]]:
		var speaker := BackgroundSound.new()
		speaker.stream = load(sound[0])
		speaker.bus = sound[1]
		speaker.volume_db = sound[2]
		add_child(speaker)


## The west edge of the high ground, where the upper dock juts out.
func _brink() -> Vector3:
	var at := Vector2(90, ActLift.TOP_Z)
	while at.x > 80.0 and land.surface(at.x - 0.25, at.y) > ActOneLand.HIGH - 0.6:
		at.x -= 0.25
	return Vector3(at.x, ActOneLand.HIGH, at.y)


static func make_cog(player_is: Player, at: Vector3) -> Cog:
	var made := WallCog.new()
	made.player = player_is
	player_is.get_parent().add_child(made)
	made.global_position = at
	return made


## A climber's hammer and pitons, hung on a post beside the path up from the beach.
func _put_gear() -> void:
	gear = land.on(Vector2(-7, -33))
	var post := TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.TIMBER)
		w.b.timber(Vector3(0, -0.4, 0), Vector3(0.06, 2.1, 0), 0.3)
		w.b.timber(Vector3(-0.75, 1.75, 0.08), Vector3(0.85, 1.8, 0.08), 0.18))
	post.position = gear
	post.add_to_group(&"no_climb")
	add_child(post)
	_gear_left = TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.ROPE)
		w.b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.55, 1.3, 0.2)), 0.36, 0.22, 0.12, 9, 0)
		w.b.paint(ConceptWorks.FRESH)
		w.b.timber(Vector3(0.55, 1.75, 0.22), Vector3(0.6, 0.95, 0.24), 0.08)
		w.b.paint(ConceptWorks.IRON)
		w.b.timber(Vector3(0.3, 1.0, 0.24), Vector3(0.9, 0.96, 0.24), 0.2)
		for i in 5:
			w.b.timber(Vector3(0.0 + i * 0.09, 1.72, 0.22), Vector3(0.0 + i * 0.09, 1.38, 0.22), 0.045), Node3D.new())
	_gear_left.position = gear
	add_child(_gear_left)
	Handle.make(self, gear + Vector3(0, 0.7, 0.4), func(_hands: Hands) -> String:
		return "E: take the climbing gear" if _gear_left else "", func(_hands: Hands) -> void:
		if _gear_left:
			take_gear()
			hud.say("A hammer and six pitons. Pale rock holds them, dark rock does not.", 5.0))


## The logs at the brink of the river. Until they are cut there is no water below.
func _put_key_log() -> void:
	_key.full_health = 20
	_key.position = Vector3(-69.0, 34.8, -156.5) # On the near bank.
	add_child(_key)
	var logs := TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.BARK)
		for one: Array in [[Vector3(-83.5, 34.3, -158), Vector3(-67.6, 34.7, -155.5), 1.5], [Vector3(-84, 33.6, -160), Vector3(-68.5, 33.9, -159), 1.2], [Vector3(-80, 35.4, -160.5), Vector3(-73, 34.7, -154.5), 0.9],
				[Vector3(-82, 33.2, -156), Vector3(-70, 33.4, -157), 1.1], [Vector3(-78, 35.6, -154), Vector3(-75, 34.4, -161), 0.7]]:
			w.b.round_log(one[0] - _key.position, one[1] - _key.position, one[2], 0.85, 8), Node3D.new())
	_key.add_child(logs)
	_key.shaky = logs
	_key.cut.connect(func(_from: Vector3) -> void:
		var fall := create_tween()
		fall.tween_property(logs, "position", Vector3(-4, -2, 6), 0.7).set_ease(Tween.EASE_IN)
		fall.tween_property(logs, "position", Vector3(-4, -24, 10), 0.8).set_ease(Tween.EASE_IN)
		fall.tween_callback(logs.queue_free)
		Effects.play(self, KEY_LOG, Effects.rumble(), 1.0, 4.0)
		_let_the_river_go()
		hud.say("There it goes. The wheel will turn now.", 4.0)
		save_soon())
	for water in _waters:
		water.hide()


func _let_the_river_go() -> void:
	mill.water = true
	for water in _waters:
		water.show()
	BasinSounds.hum(self, Vector3(-76, 20, -150), "waterfall", 2.0, 16.0, 130.0)


# --- As he goes -----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _covered:
		return
	if step < DONE and not is_instance_valid(_scene):
		_clock += delta
	if _prying > 0.0:
		_prying -= delta
		if player.global_position.distance_to(boat) > 4.5:
			_prying = 0.0
		elif _prying <= 0.0:
			BasinGoods.give(player, BasinGoods.SCRAP, 1)
			player.notice.emit("+1 %s" % BasinGoods.SCRAP)
			Effects.play(self, boat, Effects.clang(), 1.4, -6.0)
	for remark in _remarks:
		if player.global_position.distance_to(remark.at) < remark.near:
			hud.say(remark.text, 4.5)
			_remarks.erase(remark)
			break
	_see_how_far()
	_mind_the_water()
	_until_save -= delta
	if _until_save <= 0.0:
		save()


## A cog that is not in a lift yet, and that he has got hold of.
func cog_at_hand() -> Cog:
	for cog in cogs:
		if cog != stolen and cog != lift.low_axle.cog and cog != lift.top_axle.cog:
			return cog
	return null


func _see_how_far() -> void:
	if stolen and player.back_load == stolen and not yard.has_him():
		stolen = null
		hud.say("A cog, and nobody had to cut it.", 4.0)
		save_soon()
	if cog_at_hand():
		if step == GATHER_COG:
			_reach(FIT_FIRST)
		elif step == SECOND_COG:
			_reach(UP_THE_WALL)


func _mind_the_water() -> void:
	if _busy or player.state == Player.State.FLY:
		return
	var feet := player.global_position + Vector3.DOWN * Player.HALF_HEIGHT
	if land.river_depth(feet) > 0.7:
		hud.say("The river takes no passengers.", 3.0)
		_put_back(player.place.bind(_dry))
	elif feet.y < -1.15:
		hud.say("Too deep. Dwarves do not float.", 3.0)
		_put_back(player.place.bind(_dry))
	elif player.is_on_floor() and not lift.he_is_aboard() and feet.y > -0.3 and land.river_depth(feet) == 0.0 and player.state == Player.State.GROUND:
		_dry = player.global_transform


## If he fell off the lift on its way, the place he last stood on is no longer there. Then he
## is put on dry land, or by the last fire if there is nothing under that either.
func _put_back(how: Callable) -> void:
	if how.get_object() == player and how.get_method() == &"respawn" and not _has_ground(player.last_safe.origin):
		how = player.place.bind(_dry if _has_ground(_dry.origin) else camp.bed().translated(Vector3.UP * 0.75))
	super(how)


func _has_ground(at: Vector3) -> bool:
	var down := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0, player.collision_mask, [player.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(down).is_empty()


func _rest_at(place: Camp) -> void:
	for other in camps:
		other.remove_meta(&"current")
	place.set_meta(&"current", true)
	camp = place
	save_soon()


## Two ways to lose. The goblins throw him out of their yard. Anywhere else he wakes up by
## the last fire. Either costs some of his iron.
func _on_died() -> void:
	if _busy:
		return
	_busy = true
	var thrown := yard.alarm
	await hud.fade_to_white().finished
	var lost := floori(player.pack.count(BasinGoods.SCRAP) * LOSS)
	player.pack.take(BasinGoods.SCRAP, lost)
	var bed := camp.bed().translated(Vector3.UP * 0.75)
	if thrown:
		bed = Transform3D(Basis(Vector3.UP, 0.9), land.on(Vector2(70, -101), 0.8))
	_drop_cog(bed.origin)
	yard.clear()
	mill.recover()
	webbing.clear()
	roll.stock = DodgeRoll.MOST
	execution.wait = 0.0
	gorge.let_go()
	player.health = player.max_health if not thrown else player.max_health * 0.6
	player.last_safe = bed
	player.respawn()
	player.visual.rotation.y = bed.basis.get_euler().y
	_fetch_boy(land.on(Vector2(67, -99)) if thrown else camp.boy_place())
	rig.snap_behind()
	await get_tree().create_timer(0.8).timeout
	_busy = false
	hud.fade_from_white()
	var price := "\nYou are %d %s poorer." % [lost, BasinGoods.SCRAP] if lost else ""
	hud.say(("They threw you out like a sack of turnips." if thrown else "The boy has bandaged you, and waited.") + price, 6.0)


## What he had on his back lies beside him. The goblins keep what is theirs.
func _drop_cog(near: Vector3) -> void:
	var cog := player.back_load as Cog
	if cog:
		var at := ActOneLand.HEAP if cog == stolen else land.on(Vector2(near.x + 1.6, near.z + 0.4)) if near.y < 40.0 else near + Vector3(1.6, -0.75, 0)
		cog.put_down(at)


## Wherever he sat, he is by his father's side now.
func _fetch_boy(to: Vector3) -> void:
	for seat in _seats():
		seat.forget_boy()
	player.son.sit_at(to)


func _seats() -> Array[LoadSeat]:
	var all := gorge.seats()
	all.append_array(mill.seats())
	all.append(lift.brake)
	return all


## Down in the middle again, with the lever in his own hands.
func _finish() -> void:
	_reach(DONE)
	var minutes := maxi(roundi(_clock / 60.0), 1)
	Effects.play(self, lift.low_place() + Vector3.UP * 8.0, Effects.clang(), 0.6, 2.0)
	hud.title("End of act 1", "It creaks, it slips, and it runs. Now things can be hauled up.\n%d %s." % [minutes, "minute" if minutes == 1 else "minutes"], 10.0)
	save()


# --- Carrying on another day -------------------------------------------------------------------

func save_soon() -> void:
	_until_save = minf(_until_save, 1.5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


## Baskets on the wall go back to where they were, so a cog in one of them is put on the
## nearest ground where it can be reached.
func save() -> void:
	_until_save = SAVE_EVERY
	if not _ready_to_save or _covered or _busy or player.health <= 0.0 or not is_inside_tree() or yard.alarm or gorge.is_busy():
		return
	var goods := {}
	for title: String in [BasinGoods.SCRAP, BasinGoods.PITONS, BasinGoods.BOLTS]:
		goods[title] = player.pack.count(title)
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		for i in line.nails.size():
			if not line.is_anchor(i + 1):
				goods[BasinGoods.PITONS] = mini(goods[BasinGoods.PITONS] + 1, BasinGoods.MOST[BasinGoods.PITONS])
	var bow := _crossbow()
	if bow:
		goods[BasinGoods.BOLTS] += bow.rounds
	var iron := []
	for pile in find_children("*", "ScrapPile", false, false):
		if not pile.is_queued_for_deletion():
			iron.append([pile.position, pile.amount])
	var loose := []
	var seated := {}
	var seats := _seats()
	for i in seats.size():
		if seats[i].cog:
			seated.cog = i
		elif seats[i].boy:
			seated.boy = i
	for cog in cogs:
		if cog.seat and cog.seat in seats:
			continue
		if cog != stolen and cog != lift.low_axle.cog and cog != lift.top_axle.cog:
			loose.append(_dry.origin + Vector3(0.9, Cog.LYING - Player.HALF_HEIGHT, 0) if player.back_load == cog else cog.global_position if cog.is_lying() else _ground_by(cog.global_position))
	ActOneSave.write({
		"clock": _clock, "step": step, "at": _dry.origin, "turn": player.visual.rotation.y, "yaw": rig.yaw, "health": player.health, "most_health": player.max_health,
		"goods": goods, "axe": player.axe in player.tools, "gear": _gear_left == null, "crossbow": bow != null, "iron": iron,
		"camp": camps.find(camp), "lit": camps.map(func(place: Camp) -> bool: return place.is_lit),
		"mill": mill.progress(), "gorge": gorge.save(), "seated": seated, "water": mill.water, "lift": lift.ski._called if lift.ski._called >= 0 else roundi(lift.ski.share), "opened": lift.opened, "low": lift.low_axle.cog != null, "top": lift.top_axle.cog != null, "runs": lift.runs,
		"stolen": stolen == null, "loose": loose, "said": _remarks.map(func(remark: Dictionary) -> String: return remark.text),
	})


func _ground_by(at: Vector3) -> Vector3:
	var best := floor_at(Vector2(101, -60), Cog.LYING)
	for spot in gorge.ledge_spots():
		if spot.cog_at.y < at.y + 1.0 and spot.cog_at.y > best.y:
			best = spot.cog_at + Vector3.UP * Cog.LYING
	return best


func _restore(saved: Dictionary) -> void:
	_restored = true
	_clock = saved.clock
	step = saved.step
	if saved.axe:
		player.learn(player.axe)
	if saved.gear:
		take_gear()
	if saved.crossbow:
		player.learn(_new_crossbow())
	for title: String in saved.goods:
		player.pack.take(title, player.pack.count(title))
		BasinGoods.give(player, title, saved.goods[title])
	player.health = saved.health * player.max_health / float(saved.get("most_health", 5)) # He had 5 once.
	for pile in find_children("*", "ScrapPile", false, false):
		pile.queue_free()
	for one: Array in saved.iron:
		add_child(ScrapPile.new(one[0], one[1]))
	for i in camps.size():
		if saved.lit[i] and not camps[i].is_lit:
			camps[i].light(true)
	_rest_at(camps[saved.camp])
	mill.restore(saved.mill)
	if saved.water:
		_key.queue_free()
		_let_the_river_go()
	if saved.opened:
		lift.open(true)
	if saved.stolen:
		cogs.erase(stolen)
		stolen.free()
		stolen = null
	# Both axles before the check, or it would tell him about the second one again.
	for one: Array in [[saved.low, lift.low_axle], [saved.top, lift.top_axle]]:
		if one[0]:
			var cog := make_cog(player, one[1].global_position)
			cogs.append(cog)
			one[1].set_block_signals(true)
			one[1].take_in(cog)
			one[1].set_block_signals(false)
			one[1].locked = true
	if saved.runs:
		lift.start_running(true)
		lift.ski.put_at(saved.lift)
		lift._over = step == DONE
	gorge.restore(saved.gorge)
	var seats := _seats()
	if saved.seated.has("cog"):
		var cog := make_cog(player, seats[saved.seated.cog].global_position)
		cogs.append(cog)
		seats[saved.seated.cog].take_in(cog)
	if saved.seated.has("boy") and not saved.runs:
		seats[saved.seated.boy].take_in(player.son)
	for at: Vector3 in saved.loose:
		var cog := make_cog(player, at)
		cog.wait_for_ground()
		cogs.append(cog)
	_remarks = _remarks.filter(func(remark: Dictionary) -> bool: return remark.text in saved.said)
	player.place(Transform3D(Basis(Vector3.UP, saved.turn as float), (saved.at as Vector3) + Vector3.UP * 0.05))
	rig.yaw = saved.yaw
	_dry = player.global_transform


## R starts the act over. Leaving through the menu keeps everything.
func restart() -> void:
	_ready_to_save = false
	ActOneSave.clear()
	super()


# --- Skipping ahead -------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"shortcut"):
		skip()
	else:
		super(event)


## The M key: does what is next for him and puts him where he can go on from there.
func skip() -> void:
	if is_away() or player.busy or step >= DONE:
		return
	match step:
		GEAR_UP:
			get_made("axe")
			take_gear()
			_put_him(land.on(Vector2(0, -80)))
		SEE_LIFT:
			lift.open(true)
			_reach(GATHER_COG)
			_put_him(land.on(Vector2(-38, -84)))
		GATHER_COG:
			_skip_mill()
			_bring_cog(lift.low_place() + Vector3(-3, 0, 5))
			_put_him(land.on(Vector2(-8, -67)))
		FIT_FIRST:
			if lift.low_axle.cog == null:
				lift.low_axle.take_in(_free_cog())
			_put_him(land.on(Vector2(6, -80)))
		SECOND_COG:
			_skip_mill()
			_bring_cog(floor_at(Vector2(101, -60)))
			_put_him(floor_at(Vector2(98, -58)))
		UP_THE_WALL:
			if lift.top_axle.cog:
				lift.start_running()
				return
			var next := {}
			for spot in gorge.ledge_spots():
				if next.is_empty() and spot.at.y > player.global_position.y + 1.0:
					next = spot
			if next.is_empty():
				lift.top_axle.take_in(_free_cog())
				_put_him(lift.top_place() - lift._along * 12.5)
			else:
				_bring_cog(next.cog_at)
				_put_him(next.at)
		RIDE:
			if not lift.lift.is_docked(1):
				return
			_put_him(lift.top_place())
			_dry.origin -= lift._along * 8.5 # Not where the platform hangs.
	hud.say("Skipped to: %s" % TITLES[step], 2.5)


func _skip_mill() -> void:
	if not mill.is_cleared():
		mill.clear_quietly()
	if not mill.water:
		_key.queue_free()
		_let_the_river_go()


## One that is not in a lift, freed from wherever it is, or a new one.
func _free_cog() -> Cog:
	var cog := cog_at_hand()
	if cog == null:
		cog = make_cog(player, player.global_position)
		cogs.append(cog)
	if cog.seat:
		cog.seat.cog = null
		cog.seat = null
		cog.reparent(self)
	return cog


func _bring_cog(to: Vector3) -> void:
	var cog := _free_cog()
	if player.back_load == cog:
		cog.put_down(to)
	else:
		cog.global_transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * Cog.LYING)


## With the boy on his back.
func _put_him(at: Vector3) -> void:
	gorge.let_go()
	player.unhook()
	player.hands.empty()
	for seat in _seats():
		seat.forget_boy()
	var son := player.son
	if son.state != Son.State.CARRIED:
		son.sit_at(at)
		son.hop_on()
	player.state = Player.State.AIR
	player.place(Transform3D(player.visual.basis, at + Vector3.UP * 0.75))
	_dry = player.global_transform
	rig.snap_behind()
