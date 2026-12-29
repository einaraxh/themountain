class_name SawBench
extends Node3D
## The saw on the big saw floor of the sawmill, where cogwheels are cut. It wants the nests
## gone, water on the wheel, a few pieces of iron for the hub, and the boy on the lever. It
## can cut as many as he needs, so one that is lost or badly placed is never the end.

signal cog_cut(cog: Cog)
signal said(text: String)

const IRON := 3
## Where the middle of it stands, unless a map moves it: set `middle` before it is added.
const MIDDLE := Vector3(-55, 17.5, -133.5)
const TIME := 3.6

var player: Player
## Whatever keeps it from being used, with `is_cleared()`, and what is said until then.
var mill: Node
var warning := "Not with nests this close"
var middle := MIDDLE
## From there to the lever, and to where the finished cog lands.
var lever_from := Vector3(5.6, 0, 3.6)
var cog_from := Vector3(2.4, 0, 3.2)
var water := false
var lever := LoadSeat.new()

var _blade := Node3D.new()
var _arm := Node3D.new()
var _spin := 0.0
var _busy := false


func _ready() -> void:
	_blade.position = middle + Vector3(0, 1.35, 0)
	add_child(_blade)
	var made := BasinBuilder.new(6)
	BasinGoods.blade(made, 1.9)
	made.part(_blade)
	lever.takes = LoadSeat.Takes.BOY
	lever.place = "onto the lever"
	lever.position = middle + lever_from
	add_child(lever)
	var wood := BasinBuilder.new(4).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	wood.block(Vector3(0, 0.5, -0.9), Vector3(0.5, 1.1, 0.4))
	wood.part(lever)
	_arm.position = Vector3(0, 0.95, -0.9)
	lever.add_child(_arm)
	var arm := BasinBuilder.new(5).use(BasinPaint.WOOD, BasinBuildings.PLANK)
	arm.block(Vector3(0, 0, 0.5), Vector3(0.2, 0.14, 2.4))
	arm.use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	arm.block(Vector3(0, 0.1, 1.25), Vector3(0.7, 0.1, 0.6))
	arm.part(_arm)
	var seat := Node3D.new()
	seat.position = Vector3(0, 0.15, 1.25)
	_arm.add_child(seat)
	lever.holder = seat
	lever.reach_from = Vector3(0, 0, 0.6)
	Handle.make(self, middle + Vector3(1.2, 0.7, 2.0), _offer, _use)


func is_running() -> bool:
	return water and lever.boy != null


func _process(delta: float) -> void:
	_spin = move_toward(_spin, 1.0 if is_running() else 0.0, delta * 0.8)
	_blade.rotation.x += delta * _spin * 14.0
	_arm.rotation.x = lerpf(_arm.rotation.x, 0.22 if lever.boy else -0.35, 1.0 - exp(-5.0 * delta))


func _offer(_hands: Hands) -> String:
	if _busy:
		return ""
	if not mill.call(&"is_cleared"):
		return warning
	if not water:
		return "The wheel stands still. No water comes down"
	if lever.boy == null:
		return "Somebody light has to sit on the lever"
	if player.pack.count(BasinGoods.SCRAP) < IRON:
		return "The hub of a cog takes %d %s" % [IRON, BasinGoods.SCRAP]
	return "E: cut a cog   (%d %s)" % [IRON, BasinGoods.SCRAP]


func _use(_hands: Hands) -> void:
	if _busy or not mill.call(&"is_cleared") or not is_running() or player.pack.count(BasinGoods.SCRAP) < IRON:
		return
	if _spin < 0.6:
		said.emit("The saw is gathering speed")
		return
	player.pack.take(BasinGoods.SCRAP, IRON)
	_busy = true
	var piece := BasinGoods.builder(BasinGoods.PLANKS).part(self)
	piece.scale = Vector3(3.0, 2.4, 1.4)
	piece.position = middle + Vector3(0, 1.3, -5.0)
	BasinSounds.play(get_parent() as Node3D, _blade.global_position, "saw", -4.0)
	var move := create_tween()
	move.tween_property(piece, "position:z", middle.z + 1.2, TIME)
	move.tween_callback(_done.bind(piece))
	for i in 20:
		get_tree().create_timer(0.9 + i * 0.13, false).timeout.connect(func() -> void:
			Effects.burst(get_parent(), _blade.global_position + Vector3.UP * 0.6, Vector3(randf_range(-0.6, 0.6), 1.4, 1.0), 7, 4.0, 0.06, Color(0.95, 0.80, 0.52), 0.9))


func _done(piece: Node3D) -> void:
	piece.queue_free()
	_busy = false
	Effects.play(get_parent(), piece.global_position, Effects.bonk(), 0.9)
	cog_cut.emit(HighAct.make_cog(player, middle + cog_from + Vector3.UP * Cog.LYING))
