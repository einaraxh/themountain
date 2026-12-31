@tool
class_name Track
extends Path3D
## Rails for the cart. Drag the points of the path to move them; on land they follow
## the height of the ground. Where a drawbridge lies in the way the bridge has rails of
## its own, and there is a gap while it is open.

const GAUGE := 1.1
const STEP := 0.8

@export var land: QuarryLand
@export var bridges: Array[Drawbridge] = []

## The path with its heights filled in.
var line := Curve3D.new()
## Each: from, to (metres along the track) and bridge.
var _gaps: Array[Dictionary] = []


func _ready() -> void:
	rebuild()
	if Engine.is_editor_hint():
		curve_changed.connect(rebuild)


func rebuild() -> void:
	if curve == null or land == null:
		return
	line = Curve3D.new()
	line.bake_interval = 0.1
	var count := ceili(curve.get_baked_length() / STEP)
	for i in count + 1:
		var p := global_transform * curve.sample_baked(curve.get_baked_length() * i / count, true)
		line.add_point(Vector3(p.x, land.height_at(p.z), p.z))
	_gaps.clear()
	for bridge in bridges:
		var ends := [line.get_closest_offset(bridge.global_position), line.get_closest_offset(bridge.tip_when_level())]
		_gaps.append({"from": minf(ends[0], ends[1]), "to": maxf(ends[0], ends[1]), "hinge": ends[0], "bridge": bridge})
	_build()


func length() -> float:
	return line.get_baked_length()


## Goes straight on beyond both ends.
func point_at(offset: float) -> Vector3:
	var inside := clampf(offset, 0.0, length())
	return line.sample_baked(inside) + along_at(inside) * (offset - inside)


func along_at(offset: float) -> Vector3:
	var a := clampf(offset - 0.4, 0.0, length() - 0.8)
	return (line.sample_baked(a + 0.8) - line.sample_baked(a)).normalized()


func gaps() -> Array[Dictionary]:
	return _gaps


func bridge_at(offset: float) -> Drawbridge:
	for gap in _gaps:
		if offset > gap.from + 0.15 and offset < gap.to - 0.15:
			return gap.bridge
	return null


func _build() -> void:
	var iron := FacetBuilder.new(1)
	iron.side_color = Drawbridge.IRON
	iron.top_color = Drawbridge.IRON.lightened(0.2)
	var wood := FacetBuilder.new(2)
	wood.side_color = MineHall.WOOD
	wood.top_color = MineHall.WOOD_TOP
	var pieces := ceili(length() / STEP)
	for i in pieces:
		var a := length() * i / pieces
		var b := length() * (i + 1) / pieces
		if bridge_at((a + b) / 2.0):
			continue
		var side_a := along_at(a).cross(Vector3.UP).normalized() * GAUGE / 2.0
		var side_b := along_at(b).cross(Vector3.UP).normalized() * GAUGE / 2.0
		for hand: float in [-1.0, 1.0]:
			var from := point_at(a) + side_a * hand + Vector3.UP * 0.15
			var to := point_at(b) + side_b * hand + Vector3.UP * 0.15
			iron.box(Transform3D(Basis.looking_at(to - from), (from + to) / 2.0), Vector3(0.09, 0.1, from.distance_to(to) + 0.02))
		wood.box(Transform3D(Basis.looking_at(along_at(a)), point_at(a) + Vector3.UP * 0.05), Vector3(1.7, 0.1, 0.26))
	# Buffers at both ends.
	for end: float in [0.0, length()]:
		var frame := Transform3D(Basis.looking_at(along_at(end)), point_at(end))
		wood.box(frame * Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0)), Vector3(1.6, 0.28, 0.28))
		for x: float in [-0.55, 0.55]:
			wood.box(frame * Transform3D(Basis.IDENTITY, Vector3(x, 0.25, 0)), Vector3(0.22, 0.6, 0.22))
	iron.commit(_holder("Iron"), 0)
	wood.commit(_holder("Timber"), 0)


func _holder(title: String) -> Node3D:
	var holder := get_node_or_null(title) as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = title
		add_child(holder, false, INTERNAL_MODE_BACK)
		holder.top_level = true
		holder.global_transform = Transform3D.IDENTITY
	return holder
