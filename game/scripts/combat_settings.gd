extends RefCounted

const DEFAULTS := {
	"melee": 1.28,
	"closeup_bonus": 0.50,
	"closeup_enabled": true,
	"charge": 5.28,
	"charge_enabled": true,
	"displacement": 0.36,
	"combat_text": true,
}

const DIRECTORY := "user://combat_tuning"
const COMBAT := "combat"
const WEAPON := "dev_weapon"

var values := DEFAULTS.duplicate()
var _file := ConfigFile.new()
var _path := ""


func _init(scene := "") -> void:
	if scene.is_empty():
		return
	var key := scene.trim_prefix("res://").get_basename().replace("/", "__")
	_path = DIRECTORY.path_join(key + ".cfg")
	var error := _file.load(_path)
	if error == OK:
		values = _read(_file, COMBAT, DEFAULTS)
	elif error == ERR_FILE_NOT_FOUND and scene == "res://scenes/combat_tester.tscn":
		var legacy := ConfigFile.new()
		if legacy.load("user://combat_tester.cfg") == OK:
			values = _read(legacy, "dev_sword", DEFAULTS)


func save_combat() -> Error:
	return _save(COMBAT, values)


func read_weapon(defaults: Dictionary) -> Dictionary:
	return _read(_file, WEAPON, defaults)


func save_weapon(profile: Dictionary) -> Error:
	return _save(WEAPON, profile)


static func target_range(settings: Dictionary, bonus := 0.0) -> float:
	var closeup: float = settings.closeup_bonus if settings.closeup_enabled else 0.0
	return float(settings.melee) + bonus + closeup


static func _read(file: ConfigFile, section: String, defaults: Dictionary) -> Dictionary:
	var settings := defaults.duplicate()
	for key: String in settings:
		var value: Variant = file.get_value(section, key, settings[key])
		var expected := typeof(settings[key])
		if expected == TYPE_BOOL and value is bool:
			settings[key] = value
		elif expected == TYPE_INT and value is int and value >= 0:
			settings[key] = value
		elif expected == TYPE_FLOAT and (value is float or value is int) and is_finite(float(value)) and value >= 0:
			settings[key] = float(value)
	return settings


func _save(section: String, settings: Dictionary) -> Error:
	if _path.is_empty():
		return OK
	for key: String in settings:
		_file.set_value(section, key, settings[key])
	# Save the combat section too, including settings read from older tester saves.
	if section == WEAPON:
		for key: String in values:
			_file.set_value(COMBAT, key, values[key])
	var error := DirAccess.make_dir_recursive_absolute(DIRECTORY)
	if error != OK:
		return error
	var pending := "%s.%d.tmp" % [_path, OS.get_process_id()]
	error = _file.save(pending)
	return DirAccess.rename_absolute(pending, _path) if error == OK else error
