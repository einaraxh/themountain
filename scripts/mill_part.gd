class_name MillPart
extends Node3D
## The whole sawmill as one piece to put into a map: the ground, the fight and the saw. Add
## it at the origin of the high basin and call `setup()`; it knows its place. A map that is
## not the high basin can set `at` first.

signal cleared
signal progressed
signal cog_cut(cog: Cog)

var at := MillYard.ORIGIN
var yard := MillYard.new()
var hunt := EggHunt.new()
var saw := SawBench.new()
## Whether the river comes down. The saw needs it.
var water := false: set = _set_water


func _ready() -> void:
	yard.position = at
	add_child(yard)
	hunt.position = at
	add_child(hunt)


func setup(player: Player, hud: Hud, webbing: Webbing) -> void:
	hunt.setup(player, hud, webbing, yard)
	hunt.cleared.connect(cleared.emit)
	hunt.progressed.connect(progressed.emit)
	saw.player = player
	saw.mill = hunt
	saw.warning = "It's not safe to work here"
	saw.middle = at + MillYard.SAW
	saw.lever_from = Vector3(-2.8, 0, 0.6)
	saw.cog_from = Vector3(2.6, 0, 0.6)
	add_child(saw)
	saw.said.connect(hud.say.bind(2.5))
	saw.cog_cut.connect(cog_cut.emit)


func _set_water(runs: bool) -> void:
	water = runs
	yard.fall.visible = runs
	saw.water = runs


func seats() -> Array[LoadSeat]:
	return [saw.lever]


func is_cleared() -> bool:
	return hunt.is_cleared()


func clear_quietly() -> void:
	hunt.clear_quietly()


func recover() -> void:
	hunt.recover()


func progress() -> Dictionary:
	return hunt.progress()


func restore(saved: Dictionary) -> void:
	hunt.restore(saved)
