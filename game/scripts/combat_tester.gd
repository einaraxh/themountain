extends Segment


func _ready() -> void:
	super()
	player.leave_tools()
	dev_weapon.equip()
	hud.say("U tunes the map · Y tunes the weapon · F10 spawns enemies", 5.0)
