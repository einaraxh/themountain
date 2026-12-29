class_name Wall
extends Segment
## The first wall of the mountain, as a place of its own to try out. The dwarf, his son and
## the cog all have to get to the top, and there is one place on his back.
##
## What stands on the wall is in wall_climb.gd.

var cog: WallCog
var climb := WallClimb.new()
var axle := LoadSeat.new()

var _look_before := 0
var _over := false

@onready var land: WallLand = $Land


func _enter_tree() -> void:
	RopeBase.gear = Basin.GEAR


func _exit_tree() -> void:
	RopeBase.gear = {}
	if Look.current == _clean():
		Look.current = _look_before


func _ready() -> void:
	RopeBase.forget_all()
	Zipline.forget_all()
	# Plain colours for a rough map, whichever style is picked for the others.
	_look_before = Look.current
	Look.current = _clean()
	super()
	_give_gear()
	add_child(climb)
	climb.setup(player, hud, land)
	_put_axle()
	cog = WallCog.new()
	cog.player = player
	add_child(cog)
	_stand_at(land.at_foot(-44, 13.0), land.at_foot(-47, 9.5))
	hud.fade_from_white()
	hud.say("The cog has to go up there. It is too heavy to climb with.", 6.0)


static func _clean() -> int:
	for i in Look.LOOKS.size():
		if Look.LOOKS[i].title == "Clean low-poly":
			return i
	return 0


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
	hammer.most_pitons = WallClimb.PITONS
	hammer.only_pitons = true
	hammer.perfect_sinks = 0.34
	hammer.good_sinks = 0.25
	hammer.miss_sinks = 0.07
	BasinGoods.give(player, BasinGoods.PITONS, WallClimb.PITONS)
	hud.add_child(BasinCounts.new(player))


## Stands in for the lift of act 2: a bare axle that wants the cog.
func _put_axle() -> void:
	axle.takes = LoadSeat.Takes.COG
	axle.place = "on the axle"
	axle.position = Vector3(128, WallLand.TOP + 0.05, -40)
	axle.cog_place = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.5, 1.1, 0))
	add_child(axle)
	var made := FacetBuilder.new(6)
	WallBasket._color(made, HighBasinLand.TIMBER)
	made.box(Transform3D(Basis.IDENTITY, Vector3(0.5, 0.7, 0)), Vector3(0.6, 1.5, 0.6))
	WallBasket._color(made, WallClimb.RED)
	made.box(Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.1, 0)), Vector3(1.4, 0.2, 0.2))
	WallBasket._show(made, axle)


# --- As he goes -------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not _over and axle.cog and player.son.global_position.distance_to(axle.global_position) < 14.0:
		_over = true
		hud.title("The high valley", "All three of you made it up")


## M: straight to the next ledge, with the boy and the cog.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"shortcut"):
		super(event)
	elif not _busy and not climb.is_riding() and not player.busy:
		skip()


func skip() -> void:
	var spots := climb.ledge_spots()
	var feet := player.global_position.y - Player.HALF_HEIGHT
	for spot in spots:
		if feet + 0.5 < spot.at.y or spot == spots[-1]:
			_stand_at(spot.at, spot.cog_at)
			return


## Puts all three down in one place, whatever they were doing.
func _stand_at(at: Vector3, cog_at: Vector3) -> void:
	player.unhook()
	player.hands.empty()
	player.state = Player.State.AIR
	for seat in _seats():
		seat.cog = null
		seat.forget_boy()
	var son := player.son
	if son.state != Son.State.CARRIED:
		son.sit_at(at)
		son.hop_on()
	if player.back_load == cog:
		player.back_load = null
	cog.free()
	cog = WallCog.new()
	cog.player = player
	add_child(cog)
	cog.global_position = cog_at + Vector3.UP * Cog.LYING
	player.place(Transform3D(Basis(Vector3.UP, -PI / 2.0), at + Vector3.UP * (Player.HALF_HEIGHT + 0.1)))
	rig.snap_behind()


func _seats() -> Array[LoadSeat]:
	return climb.seats() + ([axle] as Array[LoadSeat])
