class_name GorgeClimb
extends Node3D
## The gorge behind the arch, up to the second lift: rock and everything on it. Add it at the
## origin and call setup(). The test map (gorge.gd) and act 1 share it. The dwarf's Hands must
## be PulleyHands, for the winch.
##
## He gets up almost anywhere himself. The puzzle is to make a way for the cog, and each
## stretch asks for something else: haul it up, keep a bridge down, find the ledge halfway up
## the pillar that the rope reaches from, and weigh more than the cog.

const PITONS := 6
const RED := Color(0.82, 0.24, 0.16)
## Said once, when he comes near: where, how near, and what.
const REMARKS: Array[Dictionary] = [
	{"at": Vector3(133, GorgeLand.FIRST, -59), "near": 6.0, "text": "The bridge wants something heavy in its basket."},
	{"at": Vector3(150, GorgeLand.SHELF, -62), "near": 5.0, "text": "Too high for one rope. Not for two."},
	{"at": Vector3(181, GorgeLand.BACK, -40), "near": 6.0, "text": "Two baskets on one rope. The heavier one wins."},
]
## The pale places on the way up, each with one beside it for the cog.
const RESTS: Array[Array] = [
	[Vector3(116, GorgeLand.FIRST, -62), Vector3(117, GorgeLand.FIRST, -64.5)],
	[Vector3(150, GorgeLand.SHELF, -62), Vector3(151, GorgeLand.SHELF, -64)],
	[Vector3(161, GorgeLand.PILLAR, -72), Vector3(163, GorgeLand.PILLAR, -72)],
	[Vector3(181, GorgeLand.BACK, -46), Vector3(178.5, GorgeLand.BACK, -46)],
	[Vector3(174, GorgeLand.RIM, -30), Vector3(171.5, GorgeLand.RIM, -30)],
]
const BOXES: Array[Vector3] = [Vector3(109, GorgeLand.MOUTH, -60), Vector3(133, GorgeLand.FIRST, -65), Vector3(149, GorgeLand.SHELF, -58),
	Vector3(158, GorgeLand.STOP, -64.8), Vector3(163, GorgeLand.PILLAR, -75), Vector3(184, GorgeLand.BACK, -40), Vector3(184, GorgeLand.RIM, -29.5)]
const POST := Vector3(148.6, GorgeLand.SHELF, -56.4)

var player: Player
var hud: Hud
var land := GorgeLand.new()
var bridge := BasketBridge.new()
var scales := WallScales.new()
var winch := PulleyRig.new()

var _chain: MeshInstance3D
var _said := {}


func setup(for_player: Player, on_hud: Hud) -> void:
	player = for_player
	hud = on_hud
	add_child(land)
	land.build()
	_put_bridge()
	_put_scales()
	_put_boxes()
	winch.player = player
	winch.out_by = 1.7
	winch.catch_by = 2.8
	add_child(winch)
	await get_tree().physics_frame
	await get_tree().physics_frame
	land.shade()


func _put_bridge() -> void:
	bridge.position = Vector3(135.2, GorgeLand.FIRST + 0.03, -60)
	bridge.rotation.y = -PI / 2.0
	add_child(bridge)
	bridge.build(12.0, 74.0, [Vector3(3.8, 0.0, 2.4)] as Array[Vector3])
	var made := FacetBuilder.new(14)
	WallBasket._color(made, HighBasinLand.TIMBER)
	made.box(Transform3D(Basis.IDENTITY, POST + Vector3.UP * 0.7), Vector3(0.45, 1.7, 0.45))
	WallBasket._color(made, RED)
	made.box(Transform3D(Basis.IDENTITY, POST + Vector3.UP * 1.62), Vector3(0.5, 0.2, 0.5))
	WallBasket._show(made, self)
	_chain = Drawbridge.link(self)
	_chain.hide()
	Handle.make(self, POST + Vector3.UP * 0.6, func(_hands: Hands) -> String:
		return "E: hook the chain on" if bridge.bridge.is_level() and not bridge.chained else "", func(_hands: Hands) -> void:
		_hook_on()
		Effects.play(self, POST, Effects.clang(), 0.8, 2.0)
		hud.say("Now it stays down.", 3.0))


func _hook_on() -> void:
	bridge.chained = true
	bridge.bridge.set_share(1.0)
	Drawbridge.stretch(_chain, POST + Vector3.UP * 1.5, bridge.bridge.leaf_point(1.0))
	_chain.show()


## Turned so that the rock is on their +X, as the baskets want it.
func _put_scales() -> void:
	scales.player = player
	scales.position = Vector3(0, 0, -34)
	scales.rotation.y = -PI / 2.0
	scales.step_low = -1.75
	add_child(scales)
	scales.build(Vector3(-2.9, GorgeLand.BACK + 0.05, -168), Vector3(-1.1, GorgeLand.RIM, -168),
			Vector3(-2.9, GorgeLand.BACK + 0.05, -173), Vector3(-1.1, GorgeLand.RIM, -173), Color(0.30, 0.60, 0.32))


func _put_boxes() -> void:
	var made := FacetBuilder.new(13)
	for at in BOXES:
		WallBasket._color(made, HighBasinLand.TIMBER)
		made.box(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.2), Vector3(0.4, 0.4, 0.6))
		WallBasket._color(made, BasinGoods.STEEL)
		for x: float in [-0.16, 0.0, 0.16]:
			made.box(Transform3D(Basis(Vector3.RIGHT, 0.3), at + Vector3(0, 0.45, x)), Vector3(0.06, 0.4, 0.06))
	WallBasket._show(made, self)


# --- For the map it stands in -----------------------------------------------------------------

## Every place for the boy or the cog.
func seats() -> Array[LoadSeat]:
	return [bridge.seats[0], scales.load_basket.seat]


## Where to put him on the way up, from below, each with a place beside him for the cog: "at"
## and "cog_at", both on the ground.
func ledge_spots() -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for rest in RESTS:
		spots.append({"at": rest[0], "cog_at": rest[1]})
	return spots


## He sits in a basket, or the winch is hauling.
func is_busy() -> bool:
	return scales.riding or winch.is_working()


## Lets go of him and the cog, for when something else moves them.
func let_go() -> void:
	winch.remove()
	if scales.riding:
		scales.riding = false
		player.state = Player.State.AIR
		player.show_tool(true)


## What has been done. Who sits where is for the map to save, see seats(): put them there right
## after restore(), or an empty basket at the top comes down again.
func save() -> Dictionary:
	return {"chained": bridge.chained, "winch": winch.place(), "cog_basket": scales.load_basket.share}


func restore(saved: Dictionary) -> void:
	if saved.get("chained", false):
		_hook_on()
	var place: Dictionary = saved.get("winch", {})
	if not place.is_empty():
		winch.set_up(place)
	var share: float = roundf(saved.get("cog_basket", 0.0))
	scales.load_basket.set_share(share)
	scales.own_basket.set_share(1.0 - share)


# --- As he goes -------------------------------------------------------------------------------

## So that pitons left in the wall below never stop him.
func _fill_up() -> void:
	var missing := PITONS - player.pack.count(BasinGoods.PITONS)
	if missing <= 0 or not player.hammer in player.tools:
		return
	for at in BOXES:
		if player.global_position.distance_to(at) < 2.4:
			BasinGoods.give(player, BasinGoods.PITONS, missing)
			player.notice.emit("+%d pitons" % missing)
			Effects.play(self, at, Effects.clang(), 1.5, -6.0)
			return


func _physics_process(_delta: float) -> void:
	if player == null or not player.is_on_floor():
		return
	_fill_up()
	for i in REMARKS.size():
		if not _said.has(i) and player.global_position.distance_to(REMARKS[i].at) < REMARKS[i].near:
			_said[i] = true
			hud.say(REMARKS[i].text, 4.0)
