extends MeshInstance3D
## A round shadow straight below its parent, for maps without a sun. It shows where a jump will
## land, and gets smaller and fainter with the height.

@export var size := 1.5
@export var darkness := 0.45
## For a figure whose local up points away from the surface it stands on.
@export var follows_surface := false
## Metres down to where there is none left.
@export var reach := 12.0

var _paint := StandardMaterial3D.new()


func _ready() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.55, Color(1, 1, 1, 0.8))
	var picture := GradientTexture2D.new()
	picture.gradient = fade
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	_paint.albedo_texture = picture
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	mesh = plane
	material_override = _paint
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	set_meta(&"no_look", true)
	top_level = true


func _physics_process(_delta: float) -> void:
	var body := get_parent() as CollisionObject3D
	var away := body.global_basis.y if follows_surface else Vector3.UP
	var from := body.global_position + away * 0.3
	var ray := PhysicsRayQueryParameters3D.create(from, from - away * reach, body.collision_mask, [body.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	visible = not hit.is_empty()
	if not visible:
		return
	var up: Vector3 = hit.normal
	var left := 1.0 - from.distance_to(hit.position) / reach
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * lerpf(0.5, 1.0, left)), hit.position + up * 0.05)
	_paint.albedo_color = Color(0, 0, 0, darkness * left)
