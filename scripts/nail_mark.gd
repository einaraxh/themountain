class_name NailMark
extends Node3D
## Shows what the harness is locked to while the dwarf climbs freely: a glowing ring on
## that nail, and dots on the rock where the line runs out. The dots only come up close
## to the edge. Decoration only.

const DOTS := 96
const GOLD := Color(1.0, 0.82, 0.35)
## The dots start to show this many metres before the line runs out.
const NEAR_EDGE := 1.3

@export var player: Player

var _nail := Vector3.INF
var _flash := 0.0
var _spots := PackedVector3Array()
var _ring := MeshInstance3D.new()
var _ring_paint := RopeMesh.material(GOLD, true)
var _dots := MultiMeshInstance3D.new()


func _ready() -> void:
	top_level = true
	transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ring := TorusMesh.new()
	ring.inner_radius = 0.15
	ring.outer_radius = 0.2
	ring.rings = 16
	ring.ring_segments = 5
	_ring.mesh = ring
	_ring.material_override = _ring_paint
	var dot := BoxMesh.new()
	dot.size = Vector3(0.09, 0.09, 0.03)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = dot
	many.instance_count = DOTS
	_dots.multimesh = many
	var paint := RopeMesh.material(Color.WHITE, true)
	paint.vertex_color_use_as_albedo = true
	_dots.material_override = paint
	for part: GeometryInstance3D in [_ring, _dots]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func _physics_process(_delta: float) -> void:
	visible = player.is_locked()
	if not visible:
		_nail = Vector3.INF
	elif not player.nail_position().is_equal_approx(_nail):
		_nail = player.nail_position()
		_flash = 1.0
		_find_edge()


func _process(delta: float) -> void:
	if not visible or _nail == Vector3.INF:
		return
	_flash = move_toward(_flash, 0.0, delta * 3.0)
	_ring.scale = Vector3.ONE * (1.0 + _flash * 1.6)
	_ring_paint.albedo_color = Color(GOLD, 0.9)
	var dwarf := player.get_global_transform_interpolated().origin
	var close := smoothstep(player.tether - NEAR_EDGE, player.tether - 0.15, dwarf.distance_to(_nail))
	for i in DOTS:
		var nearby := 1.0 - smoothstep(1.2, 3.6, dwarf.distance_to(_spots[i])) if _spots[i] != Vector3.INF else 0.0
		_dots.multimesh.set_instance_color(i, Color(GOLD, close * nearby))


## Feels along the wall for where the dwarf would hang when the line is tight.
func _find_edge() -> void:
	var line := player.harness
	var normal := line.normal_at(player.nail_offset())
	var right := Vector3.UP.cross(normal).normalized()
	var up := normal.cross(right).normalized()
	_ring.global_transform = Transform3D(Basis(right, normal, right.cross(normal)), _nail + normal * 0.16)
	_spots.resize(DOTS)
	for i in DOTS:
		var way := right * cos(TAU * i / DOTS) + up * sin(TAU * i / DOTS)
		var reach := player.tether
		var hit := {}
		for attempt in 4:
			hit = player.probe(_nail + way * reach + normal * 3.0, -normal * 7.0)
			if hit.is_empty():
				break
			var hanging: Vector3 = hit.position + hit.normal * player.wall_gap
			reach *= clampf(player.tether / hanging.distance_to(_nail), 0.7, 1.3)
		if hit.is_empty() or hit.normal.y > Player.WALKABLE_Y:
			_spots[i] = Vector3.INF
			_dots.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), _nail))
			continue
		_spots[i] = hit.position + hit.normal * 0.05
		var side := hit.normal.cross(Vector3.UP).normalized() as Vector3
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis(side, hit.normal.cross(side), hit.normal), _spots[i]))
