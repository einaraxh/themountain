extends "res://scripts/dev_page.gd"

const ACTION := &"dev_melee"
const KEY := KEY_U
const CombatSettings := preload("res://scripts/combat_settings.gd")
const MeleeDistance := preload("res://scripts/melee_distance.gd")

const DISTANCES := {
	"melee": "Dwarf melee distance",
	"closeup_bonus": "Close-up distance",
	"charge": "Charge distance",
	"displacement": "Target knockback distance",
}

const TOGGLES := {
	"closeup_enabled": "Close-up",
	"charge_enabled": "Charge",
	"combat_text": "Combat text",
}

var tuning: Dictionary


static func listen() -> void:
	DodgeRoll.listen_for(ACTION, KEY)


func _init(segment: Segment) -> void:
	super(segment, ACTION, KEY)
	on_the_left = true
	tuning = segment.combat_settings.values


func _fill(column: VBoxContainer) -> void:
	column.add_child(Ui.text("Map combat tuning", 32, Ui.BONE))
	column.add_child(Ui.text("Horizontal edge distance · 1 dwarf radius = %.2f m" % MeleeDistance.DWARF_RADIUS, 20, Ui.SOFT))
	var enemy := looked_at().get("collider") as Node3D
	if enemy and enemy.is_in_group(&"enemies"):
		var distance := MeleeDistance.between(_segment.player, enemy)
		column.add_child(Ui.text("Aimed target · %.2f m · %s" % [distance, _in_radii(distance)], 20, Ui.BONE))
	var target_range := Ui.text(_target_range_text(), 22, Ui.GLOW)
	target_range.name = "TargetRange"
	column.add_child(target_range)

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override(&"separation", 20)
	column.add_child(modes)
	for key: String in TOGGLES:
		var toggle := CheckButton.new()
		toggle.name = key
		toggle.text = TOGGLES[key]
		toggle.button_pressed = tuning[key]
		toggle.toggled.connect(func(enabled: bool) -> void:
			tuning[key] = enabled
			target_range.text = _target_range_text()
			_save())
		modes.add_child(toggle)

	var fields := GridContainer.new()
	fields.columns = 3
	fields.add_theme_constant_override(&"v_separation", 8)
	fields.add_theme_constant_override(&"h_separation", 20)
	column.add_child(fields)
	for key: String in DISTANCES:
		var field := SpinBox.new()
		field.name = key
		field.min_value = 0.0
		field.allow_greater = true
		field.step = 0.01
		field.suffix = "m"
		field.value = tuning[key]
		field.update_on_text_changed = true
		field.custom_minimum_size.x = 130
		if key == "closeup_bonus":
			field.tooltip_text = "Extra distance beyond melee reach that triggers an instant step in."
		elif key == "displacement":
			field.tooltip_text = "The dwarf follows the target's knockback to stay in melee range."
		var equivalent := Ui.label(_in_radii(field.value), 20, Ui.SOFT)
		equivalent.name = key + "_radii"
		equivalent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		equivalent.custom_minimum_size.x = 118
		field.value_changed.connect(func(value: float) -> void:
			tuning[key] = value
			equivalent.text = _in_radii(value)
			target_range.text = _target_range_text()
			_save())
		fields.add_child(Ui.label(DISTANCES[key], 22, Ui.BONE))
		fields.add_child(field)
		fields.add_child(equivalent)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 12)
	buttons.add_child(Ui.button("Dev weapon", func() -> void:
		close()
		_segment.dev_weapon.open()))
	buttons.add_child(Ui.button("Reset defaults", func() -> void:
		for key: String in DISTANCES:
			(fields.get_node(key) as SpinBox).value = CombatSettings.DEFAULTS[key]
		for key: String in TOGGLES:
			(modes.get_node(key) as CheckButton).button_pressed = CombatSettings.DEFAULTS[key]))
	buttons.add_child(Ui.button("Close", close))
	column.add_child(buttons)


func _target_range_text() -> String:
	var distance := CombatSettings.target_range(tuning)
	var formula := "MD + CD" if tuning.closeup_enabled else "MD"
	return "Target range (%s) · %.2f m · %s" % [formula, distance, _in_radii(distance)]


func _in_radii(distance: float) -> String:
	var radii := distance / MeleeDistance.DWARF_RADIUS
	return "%.2f %s" % [radii, "dwarf radius" if is_equal_approx(radii, 1.0) else "dwarf radii"]


func _save() -> void:
	if _segment.combat_settings.save_combat() != OK:
		push_warning("Could not save this map's combat tuning")
