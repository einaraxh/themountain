class_name Sawmill
extends Node3D
## The saw. It wants a blade, water on the wheel, logs, and somebody light on the lever.

signal said(text: String)
signal sawed
signal cog_cut(cog: Cog)

const COG_PLANKS := 4
const PLANKS_A_LOG := 2

var player: Player
var river: LogRun
var nests: Array[SpiderNest] = []
var has_blade := false
var lever := LoadSeat.new()
var cog: Cog

var _blade := Node3D.new()
var _spin := 0.0
var _busy := false
var _arm := Node3D.new()

@onready var _middle := Vector3(BasinPlan.YARD.x, BasinPlan.YARD_LEVEL, BasinPlan.YARD.y)


func _ready() -> void:
	_blade.position = _middle + Vector3(-1.4, 1.15, 0)
	add_child(_blade)
	var axle := BasinBuilder.new(3).use(BasinPaint.PALE, BasinBuildings.IRON)
	axle.round_beam(_middle + Vector3(-1.4, 1.15, -1.5), _middle + Vector3(-1.4, 1.15, 1.5), 0.1, 0.1, 6)
	axle.round_beam(_middle + Vector3(-1.4, 1.15, 1.2), _middle + Vector3(-1.4, 1.15, 1.45), 0.5, 0.5, 9)
	axle.use(BasinPaint.WOOD, Color(0.40, 0.24, 0.17)) # The belt from the wheel.
	for y: float in [-0.46, 0.46]:
		axle.beam(_middle + Vector3(-1.4, 1.15 + y, 1.33), _middle + Vector3(-13.7, 0.5 + y * 1.6, 5.4), 0.16, 0.05)
	axle.finish(self, "SawAxle", 0)
	_make_lever()
	Handle.make(self, _middle + Vector3(-0.4, 0.9, 1.9), _offer, _use)


func _make_lever() -> void:
	lever.takes = LoadSeat.Takes.BOY
	lever.place = "onto the lever"
	lever.position = _middle + Vector3(3.6, 0, 2.8)
	add_child(lever)
	var wood := BasinBuilder.new(4).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	wood.block(Vector3(0, 0.5, -0.9), Vector3(0.5, 1.1, 0.4))
	wood.part(lever)
	_arm.position = Vector3(0, 0.95, -0.9)
	lever.add_child(_arm)
	var arm := BasinBuilder.new(5).use(BasinPaint.WOOD, BasinBuildings.PLANK)
	arm.block(Vector3(0, 0, 0.5), Vector3(0.2, 0.14, 2.4))
	arm.use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	arm.block(Vector3(0, 0.1, 1.25), Vector3(0.7, 0.1, 0.6)) # A seat, just his size.
	arm.part(_arm)
	var seat := Node3D.new()
	seat.position = Vector3(0, 0.15, 1.25)
	_arm.add_child(seat)
	lever.holder = seat
	lever.reach_from = Vector3(0, 0, 0.6)


func is_running() -> bool:
	return has_blade and river.free and river._turning > 0.6 and lever.boy != null


func fit_blade(quietly := false) -> void:
	has_blade = true
	var made := BasinBuilder.new(6)
	BasinGoods.blade(made, 1.15)
	made.part(_blade).rotation.y = PI / 2.0
	if not quietly:
		Effects.play(get_parent(), _blade.global_position, Effects.clang(), 0.7, 2.0)


func _process(delta: float) -> void:
	_spin = move_toward(_spin, 1.0 if is_running() else 0.0, delta * 0.7)
	_blade.rotation.z -= delta * _spin * 15.0
	_arm.rotation.x = lerpf(_arm.rotation.x, 0.22 if lever.boy else -0.35, 1.0 - exp(-5.0 * delta))


func _nest_left() -> bool:
	return nests.any(func(nest: Variant) -> bool: return is_instance_valid(nest) and nest.health > 0)


func _offer(_hands: Hands) -> String:
	if _busy:
		return ""
	if _nest_left():
		return "Not with nests this close"
	if not has_blade:
		return "E: fit the saw blade" if player.pack.count(BasinGoods.BLADE) else "The blade is gone. A new one takes a workbench"
	if not river.free:
		return "The wheel stands still. No water comes down"
	if lever.boy == null:
		return "Somebody light has to sit on the lever"
	if cog == null and player.pack.count(BasinGoods.PLANKS) >= COG_PLANKS:
		return "E: cut a cog for the lift"
	if river.stock > 0:
		return "E: saw a log"
	return "No logs yet. They come down the river" if river._floating.size() else "No logs. There are trees by the river, up on the bluff"


func _use(_hands: Hands) -> void:
	if _busy or _nest_left():
		return
	if not has_blade:
		if player.pack.count(BasinGoods.BLADE):
			player.pack.take(BasinGoods.BLADE, 1)
			fit_blade()
		return
	if not is_running():
		if river.free and lever.boy:
			said.emit("The wheel is gathering speed")
		return
	if cog == null and player.pack.count(BasinGoods.PLANKS) >= COG_PLANKS:
		player.pack.take(BasinGoods.PLANKS, COG_PLANKS)
		_run(true)
	elif river.stock > 0:
		_run(false)


## A log, or a stack of planks, goes through the saw from left to right.
func _run(for_cog: bool) -> void:
	_busy = true
	var piece: Node3D
	if for_cog:
		piece = BasinGoods.builder(BasinGoods.PLANKS).part(self)
		piece.scale = Vector3(2.4, 2.0, 1.6)
	else:
		piece = river.take_log()
		piece.reparent(self)
	piece.rotation = Vector3(0, PI / 2.0, 0)
	piece.position = _middle + Vector3(-8.5, 1.6, 0)
	var stage := get_parent() as Node3D
	BasinSounds.play(stage, _blade.global_position, "saw", -4.0)
	var move := create_tween()
	move.tween_property(piece, "position:x", _middle.x - 4.0, 0.9)
	move.tween_property(piece, "position:x", _middle.x + 1.6, 2.6)
	move.tween_callback(_done.bind(piece, for_cog))
	for i in 22:
		get_tree().create_timer(0.9 + i * 0.12, false).timeout.connect(func() -> void:
			Effects.burst(stage, _blade.global_position + Vector3.UP * 0.6, Vector3(1.0, 1.4, randf_range(-0.6, 0.6)), 7, 4.0, 0.06, Color(0.95, 0.80, 0.52), 0.9)
			if i % 3 == 0:
				Effects.play(stage, _blade.global_position, Effects.crack(), 1.9 + randf() * 0.3, -18.0))


func _done(piece: Node3D, for_cog: bool) -> void:
	_busy = false
	piece.queue_free()
	Effects.play(get_parent(), piece.global_position, Effects.bonk(), 0.9, 0.0)
	if for_cog:
		cog = make_cog(player, _middle + Vector3(1.8, 1.32, 0.8))
		cog_cut.emit(cog)
	else:
		BasinGoods.give(player, BasinGoods.PLANKS, PLANKS_A_LOG)
		player.notice.emit("+%d planks" % PLANKS_A_LOG)
		sawed.emit()


static func make_cog(player: Player, at: Vector3) -> Cog:
	var made := Cog.new()
	made.player = player
	player.get_parent().add_child(made)
	made.global_position = at
	return made
