class_name CatchMark
extends MeshInstance3D
## While the dwarf falls past rope that he could catch: a ring that closes on it as he
## turns towards it. Closed and bright means now.

const CLOSED := Color(1.0, 0.85, 0.35, 1.0)
const OPEN := Color(1.0, 1.0, 1.0, 0.55)

@export var player: Player

var _paint := RopeMesh.material(CLOSED, true)


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.38
	ring.rings = 24
	ring.ring_segments = 5
	mesh = ring
	_paint.no_depth_test = true
	material_override = _paint
	hide()


func _process(_delta: float) -> void:
	visible = player.catch_at != Vector3.INF
	if not visible:
		return
	var camera := get_viewport().get_camera_3d()
	var now := player.catch_wait <= 0.0
	_paint.albedo_color = CLOSED if now else OPEN
	# A flat ring that faces the camera.
	var turned := camera.global_basis.orthonormalized() * Basis(Vector3.RIGHT, PI / 2.0)
	global_transform = Transform3D(turned.scaled(Vector3.ONE * (1.0 + player.catch_wait * 2.5)), player.catch_at)
