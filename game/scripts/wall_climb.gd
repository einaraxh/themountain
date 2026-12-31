class_name WallClimb
extends Node3D
## Everything on the first wall of the mountain but the rock: the baskets, the boxes with
## pitons and what is said on the way. Put it beside a WallLand, at the same origin, and
## call setup(). The test map (wall.gd) and act 1 share it.
##
## The long way goes over four ledges, and each stretch gets the cog up in a different way:
## a crank at the top, a brake for the boy, two baskets on one rope, a crank at the bottom,
## and a crank again. The short way is a steep climb over one tiny ledge, with one basket
## that goes from the first ledge all the way up.

const RED := Color(0.82, 0.24, 0.16)
const BLUE := Color(0.25, 0.45, 0.75)
const GREEN := Color(0.30, 0.60, 0.32)
const WHITE := Color(0.90, 0.88, 0.80)
const VIOLET := Color(0.55, 0.32, 0.62)
const ORANGE := Color(0.92, 0.55, 0.18)
const PITONS := 6
## Said once, when he comes near.
const REMARKS: Array[Dictionary] = [
	{"step": WallLand.FIRST, "text": "Up, and right. Or left, and steep."},
	{"step": WallLand.SECOND, "text": "Two baskets on one rope."},
	{"step": WallLand.HALFWAY, "text": "Halfway. You can see the beach from here."},
	{"step": WallLand.TINY, "text": "Just room enough for two boots."},
]

var player: Player
var hud: Hud
var land: WallLand
var hoists: Array[WallHoist] = []
var scales := WallScales.new()

## Boxes the clan left behind: at each he fills up his pitons.
var _boxes: Array[Vector3] = []
var _said := {}


func setup(for_player: Player, on_hud: Hud, on_land: WallLand) -> void:
	player = for_player
	hud = on_hud
	land = on_land
	_put_hoists()
	_put_boxes()


## Every place for the boy or the cog.
func seats() -> Array[LoadSeat]:
	var all: Array[LoadSeat] = [scales.load_basket.seat]
	for one in hoists:
		all.append(one.basket.seat)
		if one.lever:
			all.append(one.lever)
	return all


## Where to put him on each ledge of the long way and at the top, from below, each with a
## place beside him for the cog: "at" and "cog_at", both on the ground.
func ledge_spots() -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for which: int in [WallLand.FIRST, WallLand.SECOND, WallLand.HALFWAY, WallLand.FOURTH]:
		var z := WallLand.STEPS[which].x
		spots.append({"at": land.at_edge(which, z, 1.6), "cog_at": land.at_edge(which, z + 1.6, 1.4)})
	spots.append({"at": land.at_top(-38, 3.0), "cog_at": land.at_top(-36, 3.5)})
	return spots


func is_riding() -> bool:
	return scales.riding


## Lets go of him if he rides in a basket, for when something else moves him.
func let_go() -> void:
	if scales.riding:
		scales.riding = false
		player.state = Player.State.AIR
		player.show_tool(true)


func _put_hoists() -> void:
	var out := -0.95 # The baskets stop this far outside the edge.
	var first := land.at_edge(WallLand.FIRST, -51.8, out)
	_hoist(Vector3(first.x, land.at_foot(0, 0).y, first.z), first, land.at_edge(WallLand.FIRST, -52.6, 1.9), RED, 0.0)
	var second := _hoist(land.at_edge(WallLand.FIRST, -46.0, out), land.at_edge(WallLand.SECOND, -35.0, out), land.at_edge(WallLand.SECOND, -35.6, 2.0), BLUE, 1.0)
	second.add_brake(land.at_edge(WallLand.SECOND, -33.4, 2.4))
	scales.player = player
	add_child(scales)
	scales.build(land.at_edge(WallLand.SECOND, -32.2, out), land.at_edge(WallLand.HALFWAY, -17.4, out),
			land.at_edge(WallLand.SECOND, -29.2, out - 0.25), land.at_edge(WallLand.HALFWAY, -14.4, out - 0.25), GREEN)
	_hoist(land.at_edge(WallLand.HALFWAY, -10.0, out), land.at_edge(WallLand.FOURTH, -24.8, out), land.at_edge(WallLand.HALFWAY, -7.6, 1.8), WHITE, 0.0)
	_hoist(land.at_edge(WallLand.FOURTH, -28.8, out), land.at_top(-40.5, out), land.at_top(-42.9, 1.6), VIOLET, 0.0)
	_hoist(land.at_edge(WallLand.FIRST, -49.0, out), land.at_top(-48.0, out), land.at_top(-45.6, 1.6), ORANGE, 0.0)


func _hoist(low: Vector3, high: Vector3, crank_at: Vector3, rag: Color, start: float) -> WallHoist:
	var one := WallHoist.new()
	add_child(one)
	one.build(low, high, crank_at, rag, start)
	hoists.append(one)
	return one


## So that pitons left in the wall below never stop him. What counts is that a stretch can
## be done with what he can carry.
func _put_boxes() -> void:
	_boxes = [land.at_foot(-42.5, 1.4), land.at_edge(WallLand.FIRST, -45.2, 2.9), land.at_edge(WallLand.SECOND, -30.4, 2.9),
			land.at_edge(WallLand.HALFWAY, -13.0, 4.3), land.at_edge(WallLand.FOURTH, -27.0, 2.9), land.at_edge(WallLand.TINY, -55.9, 1.9)]
	var made := FacetBuilder.new(13)
	for at in _boxes:
		WallBasket._color(made, HighBasinLand.TIMBER)
		made.box(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.2), Vector3(0.4, 0.4, 0.6))
		WallBasket._color(made, BasinGoods.STEEL)
		for x: float in [-0.16, 0.0, 0.16]:
			made.box(Transform3D(Basis(Vector3.RIGHT, 0.3), at + Vector3(0, 0.45, x)), Vector3(0.06, 0.4, 0.06))
	WallBasket._show(made, self)


func _fill_up() -> void:
	var missing := PITONS - player.pack.count(BasinGoods.PITONS)
	if missing <= 0 or not player.hammer in player.tools:
		return
	for at in _boxes:
		if player.global_position.distance_to(at) < 2.4:
			BasinGoods.give(player, BasinGoods.PITONS, missing)
			player.notice.emit("+%d pitons" % missing)
			Effects.play(self, at, Effects.clang(), 1.5, -6.0)
			return


func _physics_process(_delta: float) -> void:
	if player == null or not player.is_on_floor():
		return
	_fill_up()
	var feet := player.global_position + Vector3.DOWN * Player.HALF_HEIGHT
	for remark in REMARKS:
		var step := WallLand.STEPS[remark.step]
		if not _said.has(remark.step) and absf(feet.y - step.y) < 0.6 and absf(feet.z - step.x) < step.z and feet.x > 105.0:
			_said[remark.step] = true
			hud.say(remark.text, 4.0)
