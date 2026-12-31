extends Axe

const Model := preload("res://scripts/rusty_hafted_model.gd")


func _init() -> void:
	title = "Rusty axe"
	cuts_wood = false
	strike_damage = 18
	strike_damage_min = 15
	strike_damage_max = 21
	strike_time = 0.90
	keeps_recovery_on_roll = true
	slashes = false


func _ready() -> void:
	super()
	add_child(icon_model())


func icon_model() -> Node3D:
	return Model.new(Model.Kind.AXE)
