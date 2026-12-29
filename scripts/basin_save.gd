class_name BasinSave
extends RefCounted
## Keeps how far he has come in act 1, in one file. The basin saves by itself: when he
## rests, when something is done, when the game is paused and every now and then.
##
## For the menu: `exists()`, `about()` for a line of text, and `clear()` to start over.
## Entering the basin carries on from the file if there is one.

const PATH := "user://act_1.save"
const VERSION := 1

## The tests turn this off, so that they always start on the beach and leave nothing behind.
static var on := true


static func exists() -> bool:
	return on and not read().is_empty()


static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


## "The sawmill, 23 minutes", or nothing.
static func about() -> String:
	var saved := read()
	if saved.is_empty():
		return ""
	var minutes := maxi(roundi(float(saved.clock) / 60.0), 1)
	var place: String = "The lift runs" if saved.step >= Basin.STEPS.size() else "Next: " + Basin.STEPS[saved.step]
	return "%s, %d %s" % [place, minutes, "minute" if minutes == 1 else "minutes"]


## Empty if there is nothing, or nothing this version understands.
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return {}
	var saved: Variant = str_to_var(file.get_as_text())
	return saved if saved is Dictionary and saved.get("version") == VERSION else {}


## Written beside the old one first, so that a crash never leaves half a file.
static func write(state: Dictionary) -> void:
	if not on:
		return
	state.version = VERSION
	var file := FileAccess.open(PATH + ".new", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(var_to_str(state))
	file.close()
	DirAccess.rename_absolute(PATH + ".new", PATH)
