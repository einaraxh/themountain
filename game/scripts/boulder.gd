@tool
class_name Boulder
extends Node3D
## A rock that sticks out of the wall. The dwarf and his rope have to go round it, and
## goats stand on top. Put it on the face of a wall with its blue (Z) arrow pointing out:
## the node is where its flat top meets the wall. Goats find their own way between all of
## them, so moving, adding or removing one changes where they go.

@export var width := 1.25: set = _set_width
## How far it sticks out of the wall.
@export var depth := 0.75: set = _set_depth
@export var height := 0.95: set = _set_height
@export var shape_seed := 1: set = _set_seed

const SIDES := 9


func _ready() -> void:
	add_to_group(&"boulders")
	add_to_group(&"no_climb")
	_build()


## The boulder that a ray hit, or null.
static func of(hit: Dictionary) -> Boulder:
	return null if hit.is_empty() else (hit.collider as Node).get_parent() as Boulder


## The middle of the flat top, where a goat stands.
func top() -> Vector3:
	return global_transform * Vector3(0.0, 0.0, depth * 0.52)


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	# From the flat top down to a blunt point: height, and share of the width and depth.
	var loops: Array[PackedVector3Array] = []
	for ring: Array in [[0.0, 0.88, 0.92], [-0.3, 1.0, 1.0], [-0.68, 0.78, 0.74], [-1.0, 0.34, 0.3]]:
		var loop := PackedVector3Array()
		for i in SIDES:
			var turn := TAU * i / SIDES
			var wild := rng.randf_range(0.88, 1.1)
			var y: float = ring[0] * height
			if ring[0] < 0.0:
				y += rng.randf_range(-0.07, 0.07) * height
			loop.append(Vector3(sin(turn) * width / 2.0 * ring[1] * wild, y, cos(turn) * depth * ring[2] * wild))
		loops.append(loop)
	var builder := FacetBuilder.new(shape_seed)
	for k in loops.size() - 1:
		var core := Vector3.UP * (loops[k][0].y + loops[k + 1][0].y) / 2.0
		for i in SIDES:
			var j := (i + 1) % SIDES
			var out := (loops[k][i] + loops[k][j]) / 2.0 - core
			builder.quad(loops[k][i], loops[k][j], loops[k + 1][j], loops[k + 1][i], out)
	for i in SIDES:
		builder.tri(Vector3.ZERO, loops[0][i], loops[0][(i + 1) % SIDES], Vector3.UP)
		builder.tri(Vector3.DOWN * height, loops[-1][i], loops[-1][(i + 1) % SIDES], Vector3.DOWN)
	builder.commit(self)


func _rebuild() -> void:
	if is_node_ready():
		_build()


func _set_width(v: float) -> void:
	width = v
	_rebuild()


func _set_depth(v: float) -> void:
	depth = v
	_rebuild()


func _set_height(v: float) -> void:
	height = v
	_rebuild()


func _set_seed(v: int) -> void:
	shape_seed = v
	_rebuild()
