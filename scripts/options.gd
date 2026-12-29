class_name Options
extends RefCounted
## What the player has set, apart from the graphics style (that is Look). Kept in the
## same file on disk.

const SECTION := "options"
const DEFAULTS := {
	"volume": 1.0,
	"music": 1.0,
	"nature": 1.0,
	"mouse": 1.0, # Times the camera's own Mouse Sensitivity.
	"fullscreen": false,
	"helmet": false, # On his head, or else he is bald.
	"hammering": 0, # Which game, see HammerGame.KINDS.
	"calm_bar": true, # The bar dims while it is not needed.
}
## Which sound bus each volume is for.
const BUSES := {"volume": &"Master", "music": &"Music", "nature": &"Ambience"}

static var _set := {}


static func read(title: String) -> Variant:
	if _set.is_empty():
		var file := ConfigFile.new()
		file.load(Look.SAVE)
		for each: String in DEFAULTS:
			_set[each] = file.get_value(SECTION, each, DEFAULTS[each])
	return _set[title]


static func write(title: String, value: Variant) -> void:
	read(title)
	_set[title] = value
	var file := ConfigFile.new()
	file.load(Look.SAVE)
	file.set_value(SECTION, title, value)
	file.save(Look.SAVE)
	apply()


static func apply() -> void:
	for title: String in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[title])
		if bus >= 0:
			AudioServer.set_bus_volume_linear(bus, read(title))
			AudioServer.set_bus_mute(bus, read(title) < 0.01)
	if can_fill_screen():
		var wanted := DisplayServer.WINDOW_MODE_FULLSCREEN if read("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED
		var now := DisplayServer.window_get_mode()
		if (now == DisplayServer.WINDOW_MODE_FULLSCREEN) != (wanted == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(wanted)


## Not while the game runs inside the Godot editor's own window.
static func can_fill_screen() -> bool:
	return not Engine.is_embedded_in_editor() and DisplayServer.get_name() != "headless"
