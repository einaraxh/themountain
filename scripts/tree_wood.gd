class_name TreeWood
extends RefCounted
## The wood of the giant tree where it is being cut: a round trunk with a notch in front (+Z,
## the way it is to fall) and the cut from behind. Two blows, one above and one below, take a
## wedge out between them. What is left in the middle is the hinge the tree falls over.
##
## Heights are above the ground. All of it is only numbers and a mesh: the blows themselves are
## in scripts/tree_cutting.gd.

enum Face { FRONT, BACK }

const RADIUS := 1.2
## The part that can be cut, and its middle.
const LOW := 0.35
const HIGH := 1.65
const MIDDLE := 1.0
## How deep the notch is to be, and how much is left when the tree goes.
const NOTCH := 0.7
const HINGE := 0.2
const BACK := RADIUS * 2.0 - NOTCH - HINGE
## The middle of the hinge.
const HINGE_AT := RADIUS - NOTCH - HINGE / 2.0

const ROWS := 40
const AROUND := 96

## Metres cut in from the bark, for each side and row.
var _depth: Array[PackedFloat32Array] = []


func _init() -> void:
	for side in 2:
		var rows := PackedFloat32Array()
		rows.resize(ROWS + 1)
		_depth.append(rows)


func depth(side: Face) -> float:
	var most := 0.0
	for one in _depth[side]:
		most = maxf(most, one)
	return most


## How far this cut has come, 0 to 1.
func share(side: Face) -> float:
	return minf(depth(side) / (NOTCH if side == Face.FRONT else BACK), 1.0)


## How deep it is at a height.
func depth_at(side: Face, high: float) -> float:
	return _depth[side][clampi(roundi((high - LOW) / (HIGH - LOW) * ROWS), 0, ROWS)]


## Takes out the wood between two blows, `bite` deep in the middle.
func take_wedge(side: Face, upper: float, lower: float, bite: float) -> void:
	var middle := (upper + lower) / 2.0
	var half := maxf((upper - lower) / 2.0, 0.01)
	var most := NOTCH if side == Face.FRONT else BACK
	for i in ROWS + 1:
		var off := absf(_height(i) - middle) / half
		if off < 1.0:
			_depth[side][i] = minf(_depth[side][i] + bite * minf((1.0 - off) * 1.7, 1.0), most)


func _height(row: int) -> float:
	return lerpf(LOW, HIGH, float(row) / ROWS)


## Where the wood ends in one direction, seen from the middle of the hinge. `cut` in the third
## number says whether bark (0) or fresh wood (1) is there.
func _edge(row: int, turn: float) -> Vector3:
	var along := cos(turn)
	var across := sin(turn)
	var out := -HINGE_AT * along + sqrt(RADIUS * RADIUS - HINGE_AT * HINGE_AT * across * across)
	var cut := 0.0
	var wall := INF
	if along > 0.001:
		wall = (RADIUS - HINGE_AT - _depth[Face.FRONT][row]) / along
	elif along < -0.001:
		wall = (RADIUS + HINGE_AT - _depth[Face.BACK][row]) / -along
	if wall < out - 0.004:
		out = wall
		cut = 1.0
	return Vector3(across * out, HINGE_AT + along * out, cut)


## The wood from one row to another. Its heights are above the ground.
func mesh(from: int, to: int) -> ArrayMesh:
	var spots := PackedVector3Array()
	var colors := PackedColorArray()
	var rings: Array[PackedVector3Array] = []
	for row in range(from, to + 1):
		var ring := PackedVector3Array()
		for i in AROUND:
			ring.append(_edge(row, TAU * i / AROUND))
		rings.append(ring)
	for k in rings.size() - 1:
		var low := _height(from + k)
		var high := _height(from + k + 1)
		for i in AROUND:
			var j := (i + 1) % AROUND
			var a := rings[k][i]
			var b := rings[k][j]
			var c := rings[k + 1][j]
			var d := rings[k + 1][i]
			var bark := SawShapes.BARK.darkened(0.12 * absf(sin(i * 1.31)))
			var fresh := SawShapes.PALE.lerp(SawShapes.HEART, 0.25 + 0.25 * sin((from + k) * 2.4))
			for three: Array in [[a, low, c, high, b, low], [a, low, d, high, c, high]]:
				var paint: Color = fresh if three[0].z + three[2].z + three[4].z > 1.5 else bark
				for n in 3:
					var p: Vector3 = three[n * 2]
					spots.append(Vector3(p.x, three[n * 2 + 1], p.y))
					colors.append(paint)
	# Only where the stump and the tree part. The other ends are inside the trunk.
	for end in 2:
		if (from if end == 0 else to) != parting():
			continue
		var ring := rings[0] if end == 0 else rings[-1]
		var high := _height(from if end == 0 else to)
		for i in AROUND:
			var a := ring[i]
			var b := ring[(i + 1) % AROUND]
			var three := [Vector3(0, high, HINGE_AT), Vector3(a.x, high, a.y), Vector3(b.x, high, b.y)]
			if end == 1:
				three.reverse()
			for p: Vector3 in three:
				spots.append(p)
				colors.append(SawShapes.PALE)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in spots.size():
		tool.set_color(colors[i])
		tool.add_vertex(spots[i])
	tool.generate_normals()
	return tool.commit()


## The row that parts the stump from the tree.
static func parting() -> int:
	return ROWS / 2
