@tool
class_name AxeModel
extends FacetFigure
## The dwarf's axe: a heavy bearded blade on a bent ash handle, bound in leather where he
## holds it. His hand is at the middle of this node, the handle goes up and the edge points
## to -Z. All measures are in metres.

@export var iron := Color(0.47, 0.49, 0.54)
@export var steel := Color(0.80, 0.84, 0.90)
@export var ash := Color(0.52, 0.34, 0.19)
@export var leather := Color(0.27, 0.15, 0.11)
@export var brass := Color(0.85, 0.63, 0.22)

## The blade from the hammer side at the back to where it is ground, seen from the side: how
## far forwards, its lower and upper corner, and half its thickness.
const BLADE: Array[Array] = [
	[-0.135, 0.425, 0.555, 0.044],
	[-0.075, 0.435, 0.545, 0.038],
	[-0.05, 0.415, 0.565, 0.052],
	[0.05, 0.415, 0.565, 0.052],
	[0.09, 0.435, 0.56, 0.032],
	[0.17, 0.36, 0.60, 0.021],
	[0.235, 0.285, 0.655, 0.013]]
## Along the edge, from the tip of the beard upwards.
const EDGE: Array[Vector2] = [Vector2(0.262, 0.215), Vector2(0.315, 0.315), Vector2(0.335, 0.43), Vector2(0.33, 0.55), Vector2(0.285, 0.70)]


func _ready() -> void:
	_clear()
	_joint = self
	_tube(ash, 7, [[_along(-0.30), 0.028], [_along(-0.285), 0.046], [_along(-0.245), 0.044], [_along(-0.205), 0.031],
			[_along(0.0), 0.031], [_along(0.2), 0.028], [_along(0.42), 0.031], [_along(0.6), 0.033], [_along(0.615), 0.022]])
	# Leather wound round it, thicker in some places than in others.
	var grip: Array = []
	for i in 9:
		grip.append([_along(-0.19 + 0.0375 * i), 0.043 if i % 2 == 0 else 0.037])
	_tube(leather, 7, grip)
	for high: float in [-0.2, 0.12]:
		_tube(brass, 7, [[_along(high - 0.014), 0.047], [_along(high + 0.014), 0.047]])
	var loops: Array[PackedVector3Array] = []
	for ring in BLADE:
		var f: float = -ring[0]
		var low: float = ring[1]
		var top: float = ring[2]
		var thick: float = ring[3]
		var slant := (top - low) * 0.16
		loops.append(PackedVector3Array([Vector3(-thick, low + slant, f), Vector3(0, low, f), Vector3(thick, low + slant, f),
				Vector3(thick, top - slant, f), Vector3(0, top, f), Vector3(-thick, top - slant, f)]))
	_skin_over(iron, loops)
	_grind()
	# What holds the head on.
	_tube(brass, 6, [[Vector3(0, 0.605, 0), 0.02], [Vector3(0, 0.63, 0), 0.02]])


## The bent handle at a height.
func _along(high: float) -> Vector3:
	return Vector3(0, high, 0.035 * sin(clampf((high + 0.05) / 0.5, -1.0, 1.0) * PI))


## The bright strip along the edge.
func _grind() -> void:
	var builder := FacetBuilder.new(2)
	var last: Array = BLADE[-1]
	var thick: float = last[3]
	for i in EDGE.size() - 1:
		var a := float(i) / (EDGE.size() - 1)
		var b := float(i + 1) / (EDGE.size() - 1)
		for side: float in [-1.0, 1.0]:
			var low := Vector3(side * thick, lerpf(last[1], last[2], a), -last[0])
			var high := Vector3(side * thick, lerpf(last[1], last[2], b), -last[0])
			builder.quad(low, high, Vector3(0, EDGE[i + 1].y, -EDGE[i + 1].x), Vector3(0, EDGE[i].y, -EDGE[i].x), Vector3(side, 0, 0))
	for end: int in [0, EDGE.size() - 1]:
		var high: float = last[1] if end == 0 else last[2]
		builder.tri(Vector3(-thick, high, -last[0]), Vector3(thick, high, -last[0]), Vector3(0, EDGE[end].y, -EDGE[end].x), Vector3.DOWN if end == 0 else Vector3.UP)
	_add(steel, builder)
