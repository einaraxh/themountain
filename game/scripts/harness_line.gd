class_name HarnessLine
extends MeshInstance3D
## The harness: an iron hook that slides along the thick rope, dragged a little
## behind the dwarf by a heavy line from his belt, or locked to a nail while he climbs
## freely. Decoration only; it never holds
## the dwarf back.

const COUNT := 10
## Metres per second along the rope to the nail that the harness is locked to.
const SNAP_SPEED := 45.0
const LEATHER := Color(0.78, 0.16, 0.12)

@export var player: Player
@export var radius := 0.04
## The hook starts sliding once the dwarf is this far away from it.
@export var trail := 1.5
## How far in front of itself each part of the line looks for the rock behind it.
@export var feel := 1.2
## Extra line, so it hangs a little when the dwarf is still.
@export var slack := 0.12
@export var weight := 22.0

var _now := PackedVector3Array()
var _before := PackedVector3Array()
var _hook := 0.0
var _rope: RopeBase
var _line := MeshInstance3D.new()
var _buckle := MeshInstance3D.new()

@onready var _figure := player.get_node(^"Visual/Dwarf") as Node3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _hook_mesh()
	material_override = _iron()
	_line.material_override = RopeMesh.material(LEATHER)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.045
	ring.outer_radius = 0.09
	ring.rings = 10
	ring.ring_segments = 5
	_buckle.mesh = ring
	_buckle.material_override = _iron()
	for part: MeshInstance3D in [_line, _buckle]:
		part.top_level = true
		add_child(part)


func _process(delta: float) -> void:
	visible = player.harness != null
	if not visible:
		_now.clear()
		return
	var rope := player.harness
	var body := _figure.get_global_transform_interpolated().origin + Vector3.DOWN * 0.12
	var fresh := _now.is_empty()
	if fresh or rope != _rope:
		_rope = rope
		_hook = rope.nearest_offset(body)
	_drag_hook(rope, body, fresh)

	var clip := rope.point_at(_hook)
	var normal := rope.normal_at(_hook)
	# Leave the belt on the side that faces the hook, where it can be seen.
	var side := (clip - body) * Vector3(1, 0, 1)
	side = side.normalized() if side.length() > 0.15 else normal
	var belt := body + side * 0.41
	_simulate(belt, clip + normal * 0.1, normal, minf(delta, 0.033), fresh)

	_line.global_transform = Transform3D.IDENTITY
	_line.mesh = RopeMesh.tube(_now, radius, 6)
	_buckle.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, side.cross(Vector3.UP).normalized())), belt)
	var along := rope.tangent_at(_hook)
	if along.length() > 0.5 and absf(along.dot(normal)) < 0.95:
		global_transform = Transform3D(Basis.looking_at(along, normal), clip)
	else:
		global_transform = Transform3D(Basis.IDENTITY, clip)


## Slide the hook only as far as the line pulls it, with a clack at every nail.
func _drag_hook(rope: RopeBase, body: Vector3, silent: bool) -> void:
	_hook = clampf(_hook, 0.0, rope.used())
	if not player.is_gliding():
		# Locked to a nail: it shoots over there.
		_hook = move_toward(_hook, player.nail_offset(), SNAP_SPEED * get_process_delta_time())
		return
	var goal := rope.nearest_offset(body)
	var from := _hook
	for i in 200:
		if body.distance_to(rope.point_at(_hook)) <= trail or is_equal_approx(_hook, goal):
			break
		_hook = move_toward(_hook, goal, 0.05)
	if silent:
		return
	for nail in rope.nails:
		if (nail.offset - from) * (nail.offset - _hook) < 0.0:
			Effects.play(player.get_parent(), nail.position, Effects.clang(), 1.7, -14.0)


func _simulate(belt: Vector3, clip: Vector3, normal: Vector3, step: float, fresh: bool) -> void:
	if fresh:
		for i in COUNT:
			_now.append(belt.lerp(clip, float(i) / (COUNT - 1)))
		_before = _now.duplicate()
	var keep := pow(0.04, step) # Heavy line: swings die out quickly.
	for i in range(1, COUNT - 1):
		var speed := (_now[i] - _before[i]) * keep
		_before[i] = _now[i]
		_now[i] += speed + Vector3.DOWN * weight * step * step
	# Round a corner the line has further to go than straight through the rock.
	var way := PackedVector3Array()
	for i in COUNT:
		way.append(belt.lerp(clip, float(i) / (COUNT - 1)))
	var around := _rock_behind(way, normal)
	for i: int in around:
		way[i] -= (around[i] as Plane).normal * minf((around[i] as Plane).distance_to(way[i]), 0.0)
	var far := 0.0
	for i in COUNT - 1:
		far += way[i].distance_to(way[i + 1])
	var link := (far * 1.01 + slack) / (COUNT - 1)
	var rock := _rock_behind(_now, normal)
	for pass_number in 24:
		_now[0] = belt
		_now[COUNT - 1] = clip
		for i in COUNT - 1:
			var gap := _now[i + 1] - _now[i]
			var length := gap.length()
			if length > link:
				var fix := gap * (0.5 * (length - link) / length)
				_now[i] += fix
				_now[i + 1] -= fix
		# Rest against the rock instead of sinking into it.
		for i: int in rock:
			var face: Plane = rock[i]
			var depth := face.distance_to(_now[i])
			if depth < 0.0:
				_now[i] -= face.normal * depth
	_now[0] = belt
	_now[COUNT - 1] = clip


## The face of the rock at each part of a line that is close to it or in it, moved out by
## the thickness of the line. Seen from the open air: the way the rock faces where he hangs
## at one end, and where the hook sits at the other.
func _rock_behind(line: PackedVector3Array, normal: Vector3) -> Dictionary:
	var faces := {}
	var at_him := player.wall_normal if player.is_on_wall_side() else (normal + Vector3.UP).normalized()
	for i in range(1, COUNT - 1):
		var out := at_him.lerp(normal, float(i) / (COUNT - 1))
		if out.length() < 0.1:
			continue
		out = out.normalized()
		var hit := player.probe(line[i] + out * feel, -out * (feel + 0.3))
		if not hit.is_empty() and out.dot(hit.normal) > 0.05:
			faces[i] = Plane(hit.normal, hit.position + hit.normal * (radius + 0.02))
	return faces


## A chunky iron ring around the rope with an eye for the line. -Z runs along the rope.
func _hook_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.075
	ring.outer_radius = 0.135
	ring.rings = 10
	ring.ring_segments = 5
	var upright := Basis(Vector3.RIGHT, PI / 2)
	tool.append_from(ring, 0, Transform3D(upright, Vector3(0, 0, -0.08)))
	tool.append_from(ring, 0, Transform3D(upright, Vector3(0, 0, 0.08)))
	var block := BoxMesh.new()
	block.size = Vector3(0.09, 0.09, 0.26)
	tool.append_from(block, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)))
	return tool.commit()


func _iron() -> StandardMaterial3D:
	var iron := RopeMesh.material(Color(0.52, 0.54, 0.6))
	iron.metallic = 0.3
	iron.roughness = 0.5
	return iron
