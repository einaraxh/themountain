class_name HookTarget
extends Node3D
## Something the crossbow of the quarry can hit: a paddle, a wedge, an axle. `ready_for` says
## whether it can be hit from where the dwarf is, and `struck` is what happens.

## For the triangle over it, see HealthBars.
var extra_height := -0.6
var ready_for := Callable()
var struck := Callable()


static func make(parent: Node3D, at: Vector3, can: Callable, then: Callable) -> HookTarget:
	var one := HookTarget.new()
	one.position = at
	one.ready_for = can
	one.struck = then
	parent.add_child(one)
	return one


func _ready() -> void:
	add_to_group(&"hook_targets")
