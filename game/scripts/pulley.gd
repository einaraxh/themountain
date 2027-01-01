class_name PulleyTest
extends Segment
## A test of one idea: he can climb, the cog cannot, but he carries a small winch that he
## sets on any edge. It lifts what lies straight below it. Three obstacles: a step, a gap,
## and a wall that is higher than the rope is long. M goes to the next.

## Where he and the cog stand at the start of each obstacle: X and T.
const STARTS: Array[Array] = [[Vector2(0.5, -2.5), Vector2(2.5, 4.4)], [Vector2(0, 11), Vector2(1.5, 14.5)], [Vector2(0, 27.5), Vector2(-1.5, 32.0)]]
## Where the cog should be brought next: X and T.
const GOALS: Array[Vector2] = [Vector2(1.5, 9.5), Vector2(0, 29.0), Vector2(-1.0, 44.5), Vector2(0, 53)]
const GOAL_WORDS: Array[String] = ["1 of 3: the cog has to get up here", "2 of 3: the cog has to get across, to here", "3 of 3: the cog has to get up here", "Carry the cog to the axle"]

var land := PulleyLand.new()
var cog := PulleyCog.new()
var pulley := PulleyRig.new()
var axle := LoadSeat.new()
## How many landings the cog has reached.
var task := 0

var _goal := Label3D.new()
var _ring := MeshInstance3D.new()
var _about_cog := Label3D.new()
var _about_edge := Label3D.new()
var _look_before := 0
var _over := false


func _exit_tree() -> void:
	if Look.current == Wall._clean():
		Look.current = _look_before


func _ready() -> void:
	RopeBase.forget_all()
	Zipline.forget_all()
	_look_before = Look.current
	Look.current = Wall._clean()
	add_child(land)
	land.build()
	super()
	player.leave_tools()
	player.learn(player.hammer)
	player.hammer.only_pitons = true
	cog.player = player
	add_child(cog)
	pulley.player = player
	pulley.rig = rig
	pulley.cog = cog
	add_child(pulley)
	_put_signs()
	_put_axle()
	player.son.sit_at(PulleyLand.at(1.6, 18.0, 52.5))
	go_to(0)
	hud.fade_from_white()
	hud.say("Bring the cog to the axle at the far end. It is too heavy to climb with, but you carry a small winch.", 9.0)


func _put_axle() -> void:
	axle.takes = LoadSeat.Takes.COG
	axle.place = "on the axle"
	axle.position = PulleyLand.at(0, 18.05, 53)
	axle.rotation.y = -PI / 2.0
	axle.cog_place = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.5, 1.1, 0))
	add_child(axle)
	var made := FacetBuilder.new(6)
	WallBasket._color(made, HighBasinLand.TIMBER)
	made.box(Transform3D(Basis.IDENTITY, Vector3(0.5, 0.7, 0)), Vector3(0.6, 1.5, 0.6))
	WallBasket._color(made, WallClimb.RED)
	made.box(Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.1, 0)), Vector3(1.4, 0.2, 0.2))
	WallBasket._show(made, axle)


func _put_signs() -> void:
	for sign_: Label3D in [_goal, _about_cog, _about_edge]:
		sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_.no_depth_test = true
		sign_.fixed_size = true
		sign_.pixel_size = 0.0011
		sign_.font_size = 30
		sign_.outline_size = 12
		sign_.modulate = Color(1.0, 0.94, 0.8)
		sign_.outline_modulate = Color(0.1, 0.09, 0.12)
		add_child(sign_)
	_goal.modulate = Color(0.6, 1.0, 0.55)
	_about_edge.text = "Climb up here first.\nThen set the winch on the edge, right above the cog"
	_about_edge.position = PulleyLand.at(2.5, 3.4, 5.9)
	var torus := TorusMesh.new()
	torus.inner_radius = 1.5
	torus.outer_radius = 1.7
	_ring.mesh = torus
	var paint := RopeMesh.material(Color(0.5, 1.0, 0.45, 0.9), true)
	_ring.material_override = paint
	_ring.set_meta(&"no_look", true)
	add_child(_ring)


func _show_signs() -> void:
	var spot := GOALS[task]
	var at := PulleyLand.at(spot.x, PulleyLand.FLOORS[mini(task + 1, 3)].z, spot.y)
	_goal.text = GOAL_WORDS[task]
	_goal.global_position = at + Vector3.UP * 2.6
	_goal.visible = not _over
	_ring.global_position = at + Vector3.UP * 0.08
	_ring.visible = not _over
	var far := player.global_position.distance_to(cog.global_position)
	_about_cog.visible = cog.is_lying() and not pulley.held and far > 3.0 and far < 25.0
	_about_cog.global_position = cog.global_position + Vector3.UP * 1.9
	_about_cog.text = "The cog" if task > 0 else "The cog: too heavy to climb with"
	_about_edge.visible = task == 0 and not pulley.stands and player.global_position.y < 5.0


func go_to(which: int) -> void:
	pulley.remove()
	player.unhook()
	player.hands.empty()
	if axle.cog:
		axle.cog = null
	if player.back_load == cog:
		cog.put_down(player.global_position)
	cog.seat = null
	if cog.get_parent() != self:
		cog.reparent(self)
	var height := PulleyLand.FLOORS[which].z
	var spots := STARTS[which]
	cog.start_at(PulleyLand.at(spots[1].x, height + Cog.LYING, spots[1].y))
	player.state = Player.State.AIR
	player.place(Transform3D(Basis.IDENTITY, PulleyLand.at(spots[0].x, height + 0.8, spots[0].y)))
	rig.snap_behind()
	task = which


func _physics_process(_delta: float) -> void:
	if task < 3 and cog.is_lying() and not pulley.held:
		var floor_ := PulleyLand.FLOORS[task + 1]
		if -cog.global_position.z > floor_.x and absf(cog.global_position.y - floor_.z) < 0.6:
			task += 1
			hud.say(["", "Up. C beside the winch packs it up.", "Across.", "Up. Carry the cog to the axle."][task], 5.0)
			Effects.play(self, cog.global_position, Effects.clang(), 1.6, -2.0)
	if axle.cog and not _over:
		_over = true
		hud.title("The cog is home", "R starts again")
	_show_signs()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"shortcut"):
		if not _busy and not player.busy:
			go_to((task + 1) % 3 if task < 3 else 0)
	else:
		super(event)
