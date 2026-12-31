extends "res://scripts/dev_page.gd"

const ACTION := &"dev_weapon"
const KEY := KEY_Y
const DevSword := preload("res://scripts/dev_sword.gd")
const MeleeDistance := preload("res://scripts/melee_distance.gd")

const FIELDS := {
	"range_bonus": ["Range bonus", "m", 0.01],
	"strike_damage_min": ["Minimum damage", "", 1.0],
	"strike_damage_max": ["Maximum damage", "", 1.0],
	"strike_time": ["Attack recovery", "s", 0.01],
	"strike_knockback": ["Strike knockback", "", 0.1],
}

var profile: Dictionary


static func listen() -> void:
	DodgeRoll.listen_for(ACTION, KEY)


func _init(segment: Segment) -> void:
	super(segment, ACTION, KEY)
	on_the_left = true
	profile = segment.combat_settings.read_weapon(DevSword.default_profile())
	profile.model = clampi(profile.model, 0, DevSword.MODEL_NAMES.size() - 1)
	profile.strike_damage_max = maxi(profile.strike_damage_min, profile.strike_damage_max)


func _ready() -> void:
	var weapon := _carried_weapon()
	if weapon:
		weapon.apply_profile(profile)


func _fill(column: VBoxContainer) -> void:
	column.add_child(Ui.text("Dev weapon", 32, Ui.BONE))
	var choices := GridContainer.new()
	choices.columns = 2
	choices.add_theme_constant_override(&"h_separation", 20)
	choices.add_theme_constant_override(&"v_separation", 8)
	column.add_child(choices)

	var model := OptionButton.new()
	model.name = "WeaponModel"
	for name_: String in DevSword.MODEL_NAMES:
		model.add_item(name_)
	choices.add_child(Ui.label("Model", 22, Ui.BONE))
	choices.add_child(model)

	var presets := OptionButton.new()
	presets.name = "WeaponProfile"
	for name_: String in DevSword.MODEL_NAMES:
		presets.add_item(name_)
	presets.add_item("Standard axe")
	var import_row := HBoxContainer.new()
	import_row.add_child(presets)
	choices.add_child(Ui.label("Default profile", 22, Ui.BONE))
	choices.add_child(import_row)

	var reach := Ui.text("", 20, Ui.GLOW)
	reach.name = "WeaponReach"
	column.add_child(reach)
	var fields := GridContainer.new()
	fields.columns = 2
	fields.add_theme_constant_override(&"h_separation", 20)
	column.add_child(fields)
	var refresh := func() -> void:
		model.select(int(profile.model))
		for key: String in FIELDS:
			(fields.get_node(key) as SpinBox).set_value_no_signal(float(profile[key]))
		var actual := float(_segment.player.combat.melee) + float(profile.range_bonus)
		reach.text = "Melee reach · %.2f m · %.2f dwarf radii" % [actual, actual / MeleeDistance.DWARF_RADIUS]

	for key: String in FIELDS:
		var setting: Array = FIELDS[key]
		var field := SpinBox.new()
		field.name = key
		field.min_value = 0.01 if key == "strike_time" else 0.0
		field.allow_greater = true
		field.step = setting[2]
		field.suffix = setting[1]
		field.custom_minimum_size.x = 130
		field.value_changed.connect(func(value: float) -> void:
			if key == "strike_damage_min":
				profile[key] = int(value)
				profile.strike_damage_max = maxi(int(value), int(profile.strike_damage_max))
			elif key == "strike_damage_max":
				profile[key] = int(value)
				profile.strike_damage_min = mini(int(value), int(profile.strike_damage_min))
			else:
				profile[key] = value
			_apply()
			refresh.call())
		fields.add_child(Ui.label(setting[0], 22, Ui.BONE))
		fields.add_child(field)

	model.item_selected.connect(func(index: int) -> void:
		profile.model = index
		_apply())
	import_row.add_child(Ui.button("Import", func() -> void:
		profile = DevSword.weapon_profile(presets.selected, profile.model)
		_apply()
		refresh.call()))
	refresh.call()

	var status := Ui.label("", 20, Ui.SOFT)
	column.add_child(status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 10)
	buttons.add_child(Ui.button("Equip dev weapon", func() -> void:
		status.text = "Dev weapon equipped" if equip() else "Make room in the pack for the dev weapon."))
	buttons.add_child(Ui.button("Combat tuning", func() -> void:
		close()
		_segment.dev_melee.open()))
	buttons.add_child(Ui.button("Close", close))
	column.add_child(buttons)


func _apply() -> void:
	var weapon := _carried_weapon()
	if weapon:
		weapon.apply_profile(profile)
	if _segment.combat_settings.save_weapon(profile) != OK:
		push_warning("Could not save dev weapon settings")


func _carried_weapon() -> DevSword:
	for i in Pack.SLOTS:
		var weapon := _segment.player.pack.tool_at(i) as DevSword
		if weapon:
			return weapon
	return null


func equip() -> bool:
	var player := _segment.player
	var weapon := _carried_weapon()
	if weapon == null:
		if not player.pack.has_room():
			return false
		weapon = DevSword.new()
		weapon.apply_profile(profile)
		player.learn(weapon)
	else:
		weapon.apply_profile(profile)
	var slot := player.pack.slot_of_tool(weapon)
	if slot >= Pack.BAR:
		var bar_slot := player.slot
		for i in Pack.BAR:
			if player.pack.at(i) == null:
				bar_slot = i
				break
		player.pack.swap(slot, bar_slot)
		slot = bar_slot
	player.select(slot)
	return true
