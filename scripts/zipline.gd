class_name Zipline
extends Node3D
## A start, an end lower down, and the rope between them. Each end is a wooden frame on
## flat ground, or a bracket on a wall. Made by the ZipTool; the boy builds the far end.

const POST_HEIGHT := 2.4
## How far the dwarf's middle hangs below the rope. Near the posts he pulls himself
## up, to clear the edge of the ledge.
const HANG := 1.0
const HANG_AT_POSTS := 0.5
const PULLED_UP_FOR := 4.0
const WOOD := Color(0.42, 0.26, 0.14)
const HEMP := Color(0.78, 0.62, 0.38)
const IRON := Color(0.30, 0.31, 0.35)
const RADIUS := 0.045

## Finished lines, per scene, so that they survive a trip through the mine.
static var _built := {}

var start_ground := Vector3.ZERO
var end_ground := Vector3.ZERO
## Where a bracket sits on a wall: at and normal. Empty for a frame.
var start_wall := {}
var end_wall := {}
## Where the dwarf steps off, and where the boy stands. Both on the ground.
var landing := Vector3.ZERO
var boy_spot := Vector3.ZERO
var sag := 0.03
## False until the boy has tied off the far end.
var finished := false

var _start_post := MeshInstance3D.new()
var _end_post := MeshInstance3D.new()
var _rope := MeshInstance3D.new()
var _trolley := MeshInstance3D.new()


func _ready() -> void:
	add_to_group(&"ziplines")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for post: MeshInstance3D in [_start_post, _end_post]:
		post.material_override = RopeMesh.material(WOOD)
	_rope.material_override = RopeMesh.material(HEMP)
	var wheel := BoxMesh.new()
	wheel.size = Vector3(0.12, 0.2, 0.34)
	_trolley.mesh = wheel
	_trolley.material_override = RopeMesh.material(IRON)
	_trolley.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	for part: Node3D in [_start_post, _end_post, _rope, _trolley]:
		add_child(part)
	_end_post.hide()
	_trolley.hide()


static func forget_all() -> void:
	_built.clear()


static func restore(stage: Node3D) -> void:
	for saved: Dictionary in _built.get(stage.scene_file_path, []):
		var line := Zipline.new()
		stage.add_child(line)
		line.start_at(saved.start, saved.start_wall)
		line.aim_at(saved)
		line.show_end(1.0)
		line._tighten()


## The finished line with either end within reach.
static func closest(tree: SceneTree, at: Vector3, reach: float) -> Zipline:
	var best: Zipline = null
	for line: Zipline in tree.get_nodes_in_group(&"ziplines"):
		if not line.finished:
			continue
		var distance := minf(at.distance_to(line.start_ground), at.distance_to(line.end_ground))
		if distance <= reach:
			reach = distance
			best = line
	return best


# --- Building --------------------------------------------------------------------

func start_at(ground: Vector3, wall := {}) -> void:
	start_ground = ground
	start_wall = wall
	_start_post.mesh = support_mesh(ground, wall)
	_start_post.global_transform = support_transform(ground, Vector3.FORWARD, wall)


## `plan` holds end, end_wall, landing, boy and sag, as worked out by the ZipTool.
func aim_at(plan: Dictionary) -> void:
	end_ground = plan.end
	end_wall = plan.end_wall
	landing = plan.landing
	boy_spot = plan.boy
	sag = plan.sag
	_start_post.global_transform = support_transform(start_ground, end_ground - start_ground, start_wall)
	_end_post.mesh = support_mesh(end_ground, end_wall)
	_end_post.global_transform = support_transform(end_ground, end_ground - start_ground, end_wall)


## The loose rope behind the boy while he flies.
func pull_rope_to(hand: Vector3) -> void:
	_rope.mesh = RopeMesh.tube(curve(top(start_ground), hand, 0.08), RADIUS)


## 0 is a bundle of wood on the ground, 1 is a standing frame or a finished bracket.
func show_end(share: float) -> void:
	_end_post.show()
	if end_wall:
		_end_post.scale = Vector3.ONE * maxf(share, 0.05)
		pull_rope_to((end_ground + Vector3.UP * 0.4).lerp(top(end_ground), share))
		return
	var upright := post_transform(end_ground, end_ground - start_ground)
	_end_post.global_transform = upright * Transform3D(Basis(Vector3.RIGHT, (1.0 - share) * 1.4), Vector3.ZERO)
	pull_rope_to(_end_post.global_transform * (Vector3.UP * POST_HEIGHT))


func finish() -> void:
	_tighten()
	Effects.play(get_parent(), start_ground, Effects.twang())
	Effects.play(get_parent(), end_ground, Effects.twang())
	var stage := get_parent().scene_file_path
	if not _built.has(stage):
		_built[stage] = []
	_built[stage].append({"start": start_ground, "end": end_ground, "landing": landing, "boy": boy_spot, "sag": sag,
			"start_wall": start_wall, "end_wall": end_wall})


func _tighten() -> void:
	finished = true
	_rope.mesh = RopeMesh.tube(curve(top(start_ground), top(end_ground), sag), RADIUS)


func take_down() -> void:
	var list: Array = _built.get(get_parent().scene_file_path, [])
	for i in list.size():
		if list[i].start == start_ground and list[i].end == end_ground:
			list.remove_at(i)
			break
	remove_from_group(&"ziplines")
	queue_free()


# --- Riding ------------------------------------------------------------------------

func length() -> float:
	return start_ground.distance_to(end_ground)


## `share` runs from 0 at the start to 1 at the end.
func point_at(share: float) -> Vector3:
	return _on_curve(top(start_ground), top(end_ground), sag, share)


## Where the dwarf's middle is while riding.
func rider_at(share: float) -> Vector3:
	return point_at(share) + Vector3.DOWN * hang_at(share * length(), length())


static func hang_at(metres: float, whole: float) -> float:
	return lerpf(HANG_AT_POSTS, HANG, smoothstep(0.0, PULLED_UP_FOR, minf(metres, whole - metres)))


## Change in position per unit of share.
func slope_at(share: float) -> Vector3:
	return end_ground - start_ground + Vector3.DOWN * length() * sag * 4.0 * (1.0 - 2.0 * share)


func show_trolley(share: float, riding: bool) -> void:
	if riding:
		_trolley.global_transform = Transform3D(Basis.looking_at(slope_at(share)), point_at(share) + Vector3.DOWN * 0.06)
		if not _trolley.visible:
			_trolley.reset_physics_interpolation()
	_trolley.visible = riding


# --- Shapes --------------------------------------------------------------------------

static func top(ground: Vector3) -> Vector3:
	return ground + Vector3.UP * POST_HEIGHT


static func _on_curve(from: Vector3, to: Vector3, hang: float, t: float) -> Vector3:
	return from.lerp(to, t) + Vector3.DOWN * from.distance_to(to) * hang * 4.0 * t * (1.0 - t)


static func curve(from: Vector3, to: Vector3, hang: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var steps := clampi(ceili(from.distance_to(to) / 1.2), 6, 48)
	for i in steps + 1:
		points.append(_on_curve(from, to, hang, float(i) / steps))
	return points


static func post_transform(ground: Vector3, along: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-along.x, -along.z)), ground)


## A frame, or a bracket when there is a wall to put it on. Either way the rope is tied
## off at the same height above the ground.
static func support_mesh(ground: Vector3, wall: Dictionary) -> Mesh:
	return bracket_mesh(wall.at.distance_to(top(ground))) if wall else post_mesh()


static func support_transform(ground: Vector3, along: Vector3, wall: Dictionary) -> Transform3D:
	if wall.is_empty():
		return post_transform(ground, along)
	return Transform3D(Basis.looking_at(top(ground) - wall.at), wall.at)


## A plank against the wall, an arm of the given length along -Z and a strut under it.
static func bracket_mesh(length: float) -> Mesh:
	var tool := SurfaceTool.new()
	var plank := BoxMesh.new()
	plank.size = Vector3(0.3, 1.1, 0.14)
	tool.append_from(plank, 0, Transform3D(Basis.IDENTITY, Vector3(0, -0.25, 0)))
	var arm := BoxMesh.new()
	arm.size = Vector3(0.14, 0.14, length + 0.12)
	tool.append_from(arm, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -length / 2.0)))
	var foot := Vector3(0, -0.65, 0)
	var tip := Vector3(0, -0.05, -length * 0.8)
	var strut := BoxMesh.new()
	strut.size = Vector3(0.1, 0.1, foot.distance_to(tip))
	tool.append_from(strut, 0, Transform3D(Basis.looking_at(tip - foot, Vector3.RIGHT), (foot + tip) / 2.0))
	return tool.commit()


## Two legs that meet at the top, with a short crossbar.
static func post_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	var leg := CylinderMesh.new()
	leg.top_radius = 0.06
	leg.bottom_radius = 0.08
	leg.height = POST_HEIGHT + 0.25
	leg.radial_segments = 6
	leg.rings = 0
	for side: float in [-1.0, 1.0]:
		tool.append_from(leg, 0, Transform3D(Basis(Vector3.BACK, side * 0.22), Vector3(side * 0.24, POST_HEIGHT * 0.5, 0)))
	var bar := BoxMesh.new()
	bar.size = Vector3(0.75, 0.1, 0.1)
	tool.append_from(bar, 0, Transform3D(Basis.IDENTITY, Vector3(0, POST_HEIGHT * 0.45, 0)))
	return tool.commit()
