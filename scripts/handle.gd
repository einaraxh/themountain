class_name Handle
extends Node3D
## Something to use with E that needs no script of its own: `words` gives the text on the
## screen, or "" for nothing right now, and `action` is what happens. Both get the Hands.

var words := Callable()
var action := Callable()


static func make(parent: Node3D, at: Vector3, with_words: Callable, with_action: Callable) -> Handle:
	var handle := Handle.new()
	handle.words = with_words
	handle.action = with_action
	handle.position = at
	parent.add_child(handle)
	return handle


func _ready() -> void:
	add_to_group(&"usable")


func offer(hands: Hands) -> String:
	return "" if hands.are_full() else words.call(hands)


func use(hands: Hands) -> void:
	action.call(hands)


func spot() -> Vector3:
	return global_position
