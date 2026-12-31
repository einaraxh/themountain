class_name HighSave
extends RefCounted
## Keeps how far he has come in the new act 1, beside the save of the old one.

const PATH := "user://act_1_high.save"
const VERSION := 1

## The tests turn this off.
static var on := true


static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


## Empty if there is nothing, or nothing this version understands.
static func read() -> Dictionary:
	if not on or not FileAccess.file_exists(PATH):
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
