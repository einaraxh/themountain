extends Axe

const Model := preload("res://scripts/rusty_hafted_model.gd")


func _init() -> void:
	title = "Rusty mace"
	cuts_wood = false
	strike_damage = 13
	strike_damage_min = 11
	strike_damage_max = 15
	strike_time = 0.70
	interrupts_windups = true
	keeps_recovery_on_roll = true
	slashes = false


func _ready() -> void:
	super()
	add_child(icon_model())


func icon_model() -> Node3D:
	return Model.new(Model.Kind.MACE)
