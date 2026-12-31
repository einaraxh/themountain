class_name Tool
extends Node3D
## Something the dwarf can hold. Direct children of the player's "Visual" node
## with this script fill the toolbar, in order.

@export var player: Player
@export var title := "Tool"

var equipped := false
## What a click does right now, for the HUD.
var prompt := ""


## Whether the right button aims it where the dwarf is now.
func can_aim() -> bool:
	return false


## Whether he aims it now.
func wants_aim() -> bool:
	return Input.is_action_pressed(&"aim")


## Whether the camera moves in and he walks slowly while he aims it.
func zooms() -> bool:
	return true


## Which way the dwarf turns while aiming it. With the camera, unless a tool knows better.
func aim_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)


## What its picture on the bar is made from. Unlike this, it may be a new node.
func icon_model() -> Node3D:
	return self


func icon_key() -> String:
	return title


func set_equipped(value: bool) -> void:
	equipped = value
	visible = value
	set_process_unhandled_input(value)
