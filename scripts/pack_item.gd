class_name PackItem
extends RefCounted
## One slot's worth of something: a tool, or a stack.

var title := ""
var tool: Tool = null
var count := 0
var most := 0
## Its picture is made from what this gives, if it is neither a tool nor a stack.
var model := Callable()


func icon() -> Texture2D:
	return ItemIcon.of(title, _model)


func _model() -> Node3D:
	if model.is_valid():
		return model.call()
	return tool.icon_model() if tool else AmmoPickup.model(title)
