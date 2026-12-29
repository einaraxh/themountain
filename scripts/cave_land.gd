class_name CaveLand
extends ModelLand
## Puts a cave made with map_tools/ (CaveMap) into the game and into the model viewer. The cave itself
## is the node Cave, a scene in maps/.

const ROPES_KEY := KEY_K
const LINES_KEY := KEY_H
## Without what is outside, the cave can be looked into from any side.
const OUTSIDE_KEY := KEY_J

@export_multiline var words := ""
## Lower than this he has fallen into a pit.
@export var pit_level := 0.0

@onready var cave: CaveMap = $Cave


func _ready() -> void:
	cave.built.connect(_prepare)
	_prepare()


func _prepare() -> void:
	for body in cave.climbs:
		body.add_to_group(&"climbable")
	for body in cave.solids:
		body.add_to_group(&"no_climb")
		body.add_to_group(&"walkable")


## Whether he stands on something meant for it, and not on the round bottom of a pit.
func is_ground(body: Object) -> bool:
	return body in cave.grounds


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		ROPES_KEY:
			cave.ropes.visible = not cave.ropes.visible
		LINES_KEY:
			cave.lined = not cave.lined
		OUTSIDE_KEY:
			# Only out of sight: he can still stand on it.
			cave.outside.visible = not cave.outside.visible


func surface(_x: float, _z: float) -> float:
	return cave.face().position.y


## Every marker under Names in the map.
func places() -> Dictionary:
	var found := {}
	for mark: Node3D in cave.get_node(^"Names").get_children():
		found[String(mark.name)] = cave.position + mark.position
	return found


func about() -> String:
	return words
