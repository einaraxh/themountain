extends Node3D
## A place the dwarf can throw his son to with C. Put one where the boy should end up: he
## lands on this node. `offer` gives the words on the screen, or "" when it can't be used now.
## `arrive` gets the boy when he is there, and has to put him somewhere.

const GROUP := &"boy_targets"

var offer := func() -> String: return "throw him"
var arrive: Callable
## How far down the thing reaches that the player may look at to mean this.
var tall := 0.0
var reach := 14.0


static func make(parent: Node3D, at: Vector3, offered: Callable, arrived: Callable, height := 0.0) -> Node3D:
	var made: Node3D = new()
	made.position = at
	made.offer = offered
	made.arrive = arrived
	made.tall = height
	parent.add_child(made)
	return made


func _ready() -> void:
	add_to_group(GROUP)


## The curve he flies along.
static func path(from: Vector3, to: Vector3, t: float) -> Vector3:
	var high := 0.8 + from.distance_to(to) * 0.16
	return from.lerp(to, t) + Vector3.UP * high * 4.0 * t * (1.0 - t)


## How far off the middle of the view it is, in degrees.
func off_view(camera: Camera3D) -> float:
	var best := INF
	for i in 5:
		var to := global_position + Vector3.DOWN * tall * i / 4.0 - camera.global_position
		best = minf(best, rad_to_deg(to.angle_to(-camera.global_basis.z)))
	return best
