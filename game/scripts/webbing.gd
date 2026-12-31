class_name Webbing
extends Node
## Web stuck to the dwarf. Every layer slows him further, on the ground and in his jumps,
## and it doesn't come off by itself: each roll tears off one layer. The third one pins him
## where he is for a moment.

signal changed(layers: int)

const MOST := 3
## How fast he is under each number of layers.
const PACE: Array[float] = [1.0, 0.72, 0.5, 0.0]

## Seconds he is pinned, and how many layers are left on him after that.
@export var pinned_time := 1.2
@export var layers_after := 1

var player: Player
var layers := 0
var _pinned := 0.0
var _speeds := {}
var _strands: Array[Node3D] = []


func _init(who: Player) -> void:
	player = who


func _ready() -> void:
	for speed: StringName in [&"walk_speed", &"run_speed", &"jump_speed"]:
		_speeds[speed] = player.get(speed)
	for i in MOST:
		_strands.append(_wind(i))


func add() -> void:
	if is_pinned():
		return
	layers += 1
	if layers == MOST:
		_pinned = pinned_time
	Effects.play(player.get_parent() as Node3D, player.global_position, Effects.splat(), 0.7, 0.0)
	_apply()


func tear() -> void:
	if layers == 0:
		return
	layers -= 1
	Effects.burst(player.get_parent() as Node3D, player.global_position, Vector3.UP, 10, 3.0, 0.05, WebShot.WHITE, 0.6)
	Effects.play(player.get_parent() as Node3D, player.global_position, Effects.crack(), 1.7, -8.0)
	_apply()


func is_pinned() -> bool:
	return _pinned > 0.0


func clear() -> void:
	layers = 0
	_pinned = 0.0
	_apply()


func _physics_process(delta: float) -> void:
	if not is_pinned():
		return
	_pinned -= delta
	if not is_pinned():
		while layers > layers_after:
			tear()


func _apply() -> void:
	for speed: StringName in _speeds:
		var share := PACE[layers]
		player.set(speed, float(_speeds[speed]) * (lerpf(1.0, share, 0.5) if speed == &"jump_speed" else share))
	for i in MOST:
		_strands[i].visible = i < layers
	changed.emit(layers)


## A slack band around him, a little different each time.
func _wind(number: int) -> Node3D:
	var band := Node3D.new()
	band.position = Vector3(0, -0.42 + 0.23 * number, 0)
	band.rotation = Vector3(0.22 * (1 if number % 2 == 0 else -1), number * 0.7, 0.16 * (number % 3 - 1))
	band.visible = false
	const SIDES := 9
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		var from := Vector3(cos(a), 0.05 * sin(a * 3.0), sin(a)) * 0.5
		var to := Vector3(cos(b), 0.05 * sin(b * 3.0), sin(b)) * 0.5
		var box := BoxMesh.new()
		box.size = Vector3(0.03, 0.075, from.distance_to(to) + 0.03)
		var part := MeshInstance3D.new()
		part.mesh = box
		part.material_override = WebShot.paint()
		part.set_meta(&"no_look", true)
		part.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), (from + to) / 2.0)
		band.add_child(part)
	player.visual.get_node(^"Dwarf").add_child(band)
	return band
