class_name BareHands
extends Tool
## What he holds when the chosen slot has no tool in it: nothing.


func set_equipped(value: bool) -> void:
	super(value)
	visible = false # So that his arm swings when he walks.
