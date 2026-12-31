class_name WallScales
extends Node3D
## Two baskets on one rope over a wheel: when one goes down the other comes up. There is no
## crank. The cog goes in one, and the dwarf steps into the other himself. Alone he only just
## holds the balance; with his son on his back he is heavier than the cog.
##
## Empty, the basket for the cog is the heavier one, so they always come back to where
## they were. With the cog in it, it hooks on at the top until the cog has been taken out.

const SPEED := 2.4
const COG := 3.0
const DWARF := 3.0
const BOY := 1.0
const EMPTY := 1.0
const EMPTY_OTHER := 0.5
## A smaller difference does not get it going.
const FRICTION := 0.55

var player: Player
var load_basket := WallBasket.new()
var own_basket := WallBasket.new()
var riding := false
## How far to the side he steps out at the lower and the upper end, towards the rock if above 0.
var step_low := 1.75
var step_high := 1.75

var _speed := 0.0


## Both lines must be equally long. `load_*` is for the cog, `own_*` for the dwarf.
func build(load_low: Vector3, load_high: Vector3, own_low: Vector3, own_high: Vector3, rag: Color) -> void:
	add_child(load_basket)
	load_basket.build(load_low, load_high, rag, 0.0)
	load_basket.seat.takes = LoadSeat.Takes.COG
	add_child(own_basket)
	own_basket.build(own_low, own_high, Color(0.90, 0.72, 0.30), 1.0)
	own_basket.seat.remove_from_group(&"usable") # Nothing is put in here: he goes in himself.
	var wheel := FacetBuilder.new(5)
	WallBasket._color(wheel, Drawbridge.IRON)
	var up := Vector3.UP * (WallBasket.HEAD + 0.35)
	wheel.box(Transform3D(Basis.looking_at(own_high - load_high), (load_high + own_high) / 2.0 + up), Vector3(0.1, 0.1, load_high.distance_to(own_high)))
	WallBasket._show(wheel, self)
	var handle := Handle.make(own_basket.seat, Vector3.UP * 0.2, _offer, _step_in)
	handle.name = "Step"


func is_hooked() -> bool:
	return load_basket.is_high() and load_basket.seat.is_taken()


func _is_docked() -> bool:
	return own_basket.is_low() or own_basket.is_high()


func _offer(hands: Hands) -> String:
	if riding or not _is_docked():
		return ""
	return "The cog goes in the other basket" if hands.player.back_load else "E: step into the basket"


func _step_in(hands: Hands) -> void:
	if hands.player.back_load or riding or not _is_docked():
		return
	player.unhook()
	riding = true
	player.show_tool(false)
	_hold_on()
	Effects.play(get_parent(), player.global_position, Effects.twang(), 0.8)


func _hold_on() -> void:
	player.state = Player.State.WORK
	player.velocity = Vector3.ZERO
	player.global_position = own_basket.seat.global_position + Vector3.UP * (Player.HALF_HEIGHT + 0.14)


func _step_out() -> void:
	riding = false
	var aside := step_low if own_basket.is_low() else step_high
	player.global_position = own_basket.seat.global_position + global_basis * Vector3(aside, Player.HALF_HEIGHT + 0.1, 0)
	player.last_safe = player.global_transform # The ride down was no fall.
	player.state = Player.State.AIR
	player.show_tool(true)


## How much heavier his side is.
func _difference() -> float:
	var own := EMPTY_OTHER
	if riding:
		own += DWARF + (BOY if player.son.state == Son.State.CARRIED else 0.0)
	return own - EMPTY - (COG if load_basket.seat.is_taken() else 0.0)


func _physics_process(delta: float) -> void:
	var pull := _difference()
	var goal := 0.0
	if is_hooked():
		goal = 0.0
	elif absf(pull) > FRICTION - 0.1:
		goal = signf(pull) * SPEED
	_speed = move_toward(_speed, goal, 2.5 * delta)
	if _speed != 0.0:
		load_basket.set_share(load_basket.share + _speed * delta / load_basket.length())
		own_basket.set_share(1.0 - load_basket.share)
		if load_basket.is_low() and _speed < 0.0 or load_basket.is_high() and _speed > 0.0:
			_speed = 0.0
	if not riding:
		return
	if player.state == Player.State.FLY:
		riding = false
	elif player.state != Player.State.WORK and _is_docked() and _speed == 0.0:
		_step_out()
	else:
		if player.state != Player.State.WORK: # Not in the middle of the ride.
			player.show_tool(false)
		_hold_on()
		if _is_docked() and _speed == 0.0:
			var stuck := own_basket.is_high() and load_basket.seat.is_taken()
			player.hands.prompt = "It hangs still. You weigh as much as the cog.   E: step out" if stuck else "E: step out"
