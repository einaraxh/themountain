class_name LoadSeat
extends Node3D
## A place for one thing from his back: his son or the cog. A basket, a lever that needs
## holding, or an empty axle.

signal changed

enum Takes { ANYTHING, BOY, COG }

var takes := Takes.ANYTHING
## "in the basket", "on the lever".
var place := "in the basket"
var cog: Cog
var boy: Son
## Nobody comes in or out any more.
var locked := false
## What moves with it. Itself, unless something else is set.
var holder: Node3D = self
var cog_place := Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.3, 0))
## Where he has to stand, from here.
var reach_from := Vector3.ZERO


func _ready() -> void:
	add_to_group(&"usable")


func is_taken() -> bool:
	return cog != null or boy != null


func offer(hands: Hands) -> String:
	if locked or hands.are_full():
		return ""
	var son := hands.player.son
	var load := hands.player.back_load
	var full := load != null or son.state == Son.State.CARRIED
	if is_taken():
		var name_of := "the boy" if boy else "the cog"
		return "Your back is full" if full else "E: take %s" % name_of
	if load:
		return "" if takes == Takes.BOY else "E: put the cog %s" % place
	if son.state == Son.State.CARRIED:
		return "" if takes == Takes.COG else "E: lift the boy %s" % place
	return ""


func use(hands: Hands) -> void:
	var son := hands.player.son
	var load := hands.player.back_load
	if is_taken():
		if load or son.state == Son.State.CARRIED:
			hands.player.notice.emit("Your back is full. Q puts down what is on it")
			return
		if boy:
			son.leave_perch()
		else:
			cog.to_back()
		boy = null
		cog = null
	elif load:
		cog = load as Cog
		cog.put_in(self)
	else:
		boy = son
		son.perch(holder)
	changed.emit()


## Puts the boy or the cog here, wherever they were.
func take_in(load: Node3D) -> void:
	if load is Son:
		boy = load
		boy.perch(holder)
	else:
		cog = load
		cog.put_in(self)
	changed.emit()


## When something else has taken the boy away.
func forget_boy() -> void:
	if boy:
		boy = null
		changed.emit()


func spot() -> Vector3:
	return global_position + global_basis * reach_from + Vector3.UP * 0.6
