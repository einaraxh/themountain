class_name Gorge
extends Segment
## The gorge behind the arch, as a place of its own to try out. The dwarf, his son and the
## cog all have to get up to the rim, and there is one place on his back. What stands in the
## gorge is in gorge_climb.gd, and the rock in gorge_land.gd.

const START := Vector3(94, GorgeLand.MOUTH, -56)

var cog: WallCog
var climb := GorgeClimb.new()
var axle := LoadSeat.new()

var _over := false


func _enter_tree() -> void:
	RopeBase.gear = Basin.GEAR


func _exit_tree() -> void:
	RopeBase.gear = {}


func _ready() -> void:
	RopeBase.forget_all()
	Zipline.forget_all()
	super()
	_give_gear()
	add_child(climb)
	climb.setup(player, hud)
	_put_axle()
	_stand_at(START, START + Vector3(3, 0, 2))
	hud.fade_from_white()
	hud.say("The cog has to go up there. It is too heavy to climb with, but you carry a small winch.", 7.0)


## What he has at the end of act 1.
func _give_gear() -> void:
	player.leave_tools()
	player.learn(player.axe)
	player.learn(player.hammer)
	player.tether = Basin.TETHER
	var hammer := player.hammer
	hammer.marker_reach = Basin.MARKER_REACH
	hammer.marker_start = 0.9
	hammer.piton_item = BasinGoods.PITONS
	hammer.most_pitons = GorgeClimb.PITONS
	hammer.only_pitons = true
	hammer.perfect_sinks = 0.34
	hammer.good_sinks = 0.25
	hammer.miss_sinks = 0.07
	BasinGoods.give(player, BasinGoods.PITONS, GorgeClimb.PITONS)
	hud.add_child(BasinCounts.new(player))


## Stands in for the second lift: a bare axle that wants the cog.
func _put_axle() -> void:
	axle.takes = LoadSeat.Takes.COG
	axle.place = "on the axle"
	axle.position = Vector3(158, GorgeLand.RIM + 0.05, -30)
	axle.rotation.y = PI
	axle.cog_place = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.5, 1.1, 0))
	add_child(axle)
	var made := FacetBuilder.new(6)
	WallBasket._color(made, HighBasinLand.TIMBER)
	made.box(Transform3D(Basis.IDENTITY, Vector3(0.5, 0.7, 0)), Vector3(0.6, 1.5, 0.6))
	WallBasket._color(made, GorgeClimb.RED)
	made.box(Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.1, 0)), Vector3(1.4, 0.2, 0.2))
	WallBasket._show(made, axle)


# --- As he goes -------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not _over and axle.cog and player.son.global_position.distance_to(axle.global_position) < 14.0:
		_over = true
		hud.title("The second lift", "All three of you made it up")


## M: straight to the next landing, with the boy and the cog.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"shortcut"):
		super(event)
	elif not _busy and not climb.is_busy() and not player.busy:
		skip()


func skip() -> void:
	var spots := climb.ledge_spots()
	var feet := player.global_position - Vector3.UP * Player.HALF_HEIGHT
	var next := 0
	if feet.y > GorgeLand.PILLAR - 0.5:
		next = 4 if feet.z > -55.0 else 3
	elif feet.y > GorgeLand.FIRST - 0.5:
		next = 2 if feet.x > 146.0 else 1
	_stand_at(spots[next].at, spots[next].cog_at)


## Puts all three down in one place, whatever they were doing.
func _stand_at(at: Vector3, cog_at: Vector3) -> void:
	player.unhook()
	player.hands.empty()
	climb.let_go()
	player.state = Player.State.AIR
	for seat in climb.seats() + ([axle] as Array[LoadSeat]):
		seat.cog = null
		seat.forget_boy()
	var son := player.son
	if son.state != Son.State.CARRIED:
		son.sit_at(at)
		son.hop_on()
	if cog:
		if player.back_load == cog:
			player.back_load = null
		cog.free()
	cog = WallCog.new()
	cog.player = player
	add_child(cog)
	cog.global_position = cog_at + Vector3.UP * Cog.LYING
	player.place(Transform3D(Basis(Vector3.UP, -PI / 2.0), at + Vector3.UP * (Player.HALF_HEIGHT + 0.1)))
	rig.snap_behind()
