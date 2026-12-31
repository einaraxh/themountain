class_name BaitBundle
extends FacetFigure
## A small sheaf of hay with a string round it. Goats cannot resist it.

const STRAW := Color(0.84, 0.72, 0.34)
const GREEN := Color(0.5, 0.62, 0.25)
const STRING := Color(0.72, 0.2, 0.17)


func _ready() -> void:
	_joint = self
	_stack(STRAW, 7, [
		[Vector3(0, -0.13, 0), 0.085, 0.085], [Vector3(0, -0.02, 0), 0.05, 0.05],
		[Vector3(0, 0.02, 0), 0.05, 0.05], [Vector3(0, 0.13, 0), 0.1, 0.1], [Vector3(0, 0.15, 0), 0.05, 0.05]])
	_stack(STRING, 7, [[Vector3(0, -0.02, 0), 0.058, 0.058], [Vector3(0, 0.02, 0), 0.058, 0.058]])
	for i in 6:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6.0)
		_tube(GREEN if i % 2 else STRAW, 3, [[way * 0.05 + Vector3.UP * 0.1, 0.022], [way * 0.14 + Vector3.UP * (0.19 + 0.02 * (i % 3)), 0.006]])
