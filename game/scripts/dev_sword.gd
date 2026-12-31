extends "res://scripts/rusty_shortsword.gd"

const FADED_MARKER_DISTANCE := 30.0
const HaftedModel := preload("res://scripts/rusty_hafted_model.gd")
const WEAPONS := [
	preload("res://scripts/rusty_shortsword.gd"),
	preload("res://scripts/rusty_axe.gd"),
	preload("res://scripts/rusty_mace.gd"),
	preload("res://scripts/axe.gd"),
]
const MODEL_NAMES := ["Rusty shortsword", "Rusty axe", "Rusty mace"]
const PROFILE_FIELDS := [
	"range_bonus", "strike_damage", "strike_time", "strike_knockback",
	"combo_pause", "body", "bite_time", "interrupts_windups", "keeps_recovery_on_roll", "cuts_wood", "slashes",
]

var model_index := 0


static func default_profile() -> Dictionary:
	var profile := weapon_profile(0, 0)
	profile.strike_knockback = 0.0
	return profile


static func weapon_profile(index: int, current_model: int) -> Dictionary:
	var weapon := (WEAPONS[index] as GDScript).new() as Axe
	var profile := {"model": index if index < MODEL_NAMES.size() else current_model}
	for key: String in PROFILE_FIELDS:
		profile[key] = weapon.get(key)
	var bounds := weapon.damage_range()
	profile.strike_damage_min = bounds.x
	profile.strike_damage_max = bounds.y
	weapon.free()
	return profile


func _init() -> void:
	title = "Dev weapon"
	strike_knockback = 0.0


func apply_profile(profile: Dictionary) -> void:
	for key: String in PROFILE_FIELDS:
		set(key, profile[key])
	strike_damage_min = profile.strike_damage_min
	strike_damage_max = profile.strike_damage_max
	var previous := model_index
	model_index = clampi(profile.model, 0, MODEL_NAMES.size() - 1)
	if previous != model_index and is_node_ready():
		_replace_model()


func _sword_pose() -> bool:
	return model_index == 0


func icon_model() -> Node3D:
	match model_index:
		1: return HaftedModel.new(HaftedModel.Kind.AXE)
		2: return HaftedModel.new(HaftedModel.Kind.MACE)
		_: return super()


func icon_key() -> String:
	return "%s %d" % [title, model_index]


func marker_target() -> Node3D:
	if is_instance_valid(target) and (target_attack != Attack.NONE or distance_to_target(target) <= FADED_MARKER_DISTANCE):
		return target
	return null
