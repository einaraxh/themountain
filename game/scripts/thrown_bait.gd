class_name ThrownBait
extends Node3D
## Bait on its way to a boulder, or lying there until a goat has eaten it.

const SIZE := 1.5

## The boulder it lies on, once it has landed.
var on: Boulder
## The end of the boulder it lies at, so that there is room for a goat: 1 or -1.
var side := 1.0

var _to: Boulder
var _from := Vector3.ZERO
var _time := 0.0
var _length := 1.0
var _bundle := BaitBundle.new()


static func throw(stage: Node3D, from: Vector3, to: Boulder, speed: float) -> ThrownBait:
	var bait := ThrownBait.new()
	bait._from = from
	bait._to = to
	bait._length = maxf(from.distance_to(to.top()) / speed, 0.25)
	# The end that he throws from.
	bait.side = 1.0 if (from - to.top()).dot(to.global_basis.x) > 0.0 else -1.0
	stage.add_child(bait)
	bait.global_position = from
	return bait


func _ready() -> void:
	add_to_group(&"figures")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_bundle)


## The boulder that is getting it, landed or not.
func goal() -> Boulder:
	return _to


func _process(delta: float) -> void:
	if on:
		return
	_time += delta
	var t := minf(_time / _length, 1.0)
	global_position = path(_from, _to, side, t)
	_bundle.scale = Vector3.ONE * lerpf(1.0, SIZE, t)
	_bundle.rotation = Vector3(-TAU * 2.0 * t, 0.0, 0.0)
	if t >= 1.0:
		on = _to
		add_to_group(&"baits")
		# On its side, across the boulder.
		_bundle.basis = Basis(_to.global_basis.z, PI / 2.0 * 0.92).scaled(Vector3.ONE * SIZE)
		Effects.burst(get_parent() as Node3D, global_position, Vector3.UP, 10, 1.8, 0.03, BaitBundle.STRAW, 0.6)
		Effects.play(get_parent() as Node3D, global_position, Effects.click(), 0.5, 2.0)


## The curve it flies: up, and out from the wall.
static func path(from: Vector3, to: Boulder, at_side: float, t: float) -> Vector3:
	var end := to.top() + to.global_basis.x * at_side * to.width * 0.34 + Vector3.UP * 0.11
	# High enough to come down on it from above, also from right below.
	var over := from.lerp(end, 0.6) + Vector3.UP * (from.distance_to(end) * 0.35 + 1.0) + to.global_basis.z * 1.2
	return from.lerp(over, t).lerp(over.lerp(end, t), t)


## How much of it is left, from 1 to 0.
func show_left(share: float) -> void:
	_bundle.scale = Vector3.ONE * SIZE * lerpf(0.35, 1.0, share)
