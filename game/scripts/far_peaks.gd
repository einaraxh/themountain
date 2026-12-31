class_name FarPeaks
extends MeshInstance3D
## Other mountains, standing up out of the clouds on every side. Nobody has been there.

## Where somebody answers.
const ANSWER := Vector3(255, 118, -900)

var paint := ShaderMaterial.new()
var light := MeshInstance3D.new()
var _glass := StandardMaterial3D.new()


func _ready() -> void:
	set_meta(&"no_look", true)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	paint.shader = preload("res://shaders/harbour_far.gdshader")
	material_override = paint
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var rock := FacetBuilder.new(5)
	rock.side_color = Color(0.42, 0.47, 0.62)
	rock.top_color = Color(0.92, 0.94, 1.0)
	_peak(rock, rng, Vector3(255, 0, -900), 150.0, 116.0)
	for i in 54:
		var turn := TAU * (i + rng.randf_range(-0.3, 0.3)) / 54.0
		var far := rng.randf_range(620.0, 1650.0)
		var at := Vector3(sin(turn) * far, 0, -cos(turn) * far)
		# Room for the sun.
		var north := absf(angle_difference(turn, 0.0))
		var high := rng.randf_range(0.09, 0.26) * far * (0.32 if north < 0.16 else 0.62 if north < 0.4 else 1.0)
		if at.distance_to(Vector3(255, 0, -900)) < 260.0:
			continue
		_peak(rock, rng, at, high * rng.randf_range(1.1, 1.7), high)
	mesh = rock.to_mesh()
	extra_cull_margin = 4000.0

	var ball := QuadMesh.new()
	ball.size = Vector2.ONE * 7.0
	light.mesh = ball
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.albedo_color = Color(1.0, 0.78, 0.4, 0.0)
	_glass.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glass.disable_fog = true
	light.material_override = _glass
	light.set_meta(&"no_look", true)
	light.position = ANSWER + Vector3(0, 6, 8)
	add_child(light)


func _peak(rock: FacetBuilder, rng: RandomNumberGenerator, at: Vector3, wide: float, high: float) -> void:
	var before := PackedVector3Array()
	var sides := 8
	var lean := Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)) * wide
	for k in 5:
		var t := k / 4.0
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			var ridge := 1.25 if i % 2 else 0.8
			var r := wide * pow(1.0 - t, 1.25) * lerpf(ridge, 1.0, t) * rng.randf_range(0.82, 1.18)
			ring.append(at + Vector3(cos(angle) * r + lean.x * t, lerpf(-30.0, high, t) + rng.randf_range(-0.06, 0.06) * high * (1.0 - t), sin(angle) * r + lean.y * t))
		if k > 0:
			for i in sides:
				var j := (i + 1) % sides
				rock.side_color = Color(0.42, 0.47, 0.62).lerp(Color(0.92, 0.94, 1.0), clampf(t * 1.5 - 0.35 + rng.randf_range(-0.25, 0.25), 0.0, 1.0))
				rock.quad(before[i], before[j], ring[j], ring[i], (ring[i] + ring[j]) / 2.0 - at - Vector3(0, high * t, 0) + Vector3.UP * 5.0)
		before = ring


func answer() -> void:
	var tween := create_tween()
	for i in 3:
		tween.tween_property(_glass, "albedo_color:a", 1.0, 1.1)
		tween.tween_interval(1.0)
		tween.tween_property(_glass, "albedo_color:a", 0.25, 1.3)
	tween.tween_property(_glass, "albedo_color:a", 1.0, 1.5)
