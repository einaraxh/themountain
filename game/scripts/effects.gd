class_name Effects
extends RefCounted
## Throwaway sparks, smoke, light and noise. Sounds are made up in code, so the
## prototype needs no audio files.

const RATE := 22050

static var _sounds := {}


static func burst(stage: Node3D, at: Vector3, direction: Vector3, count: int, speed: float,
		size: float, color: Color, life: float) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * size * 2.0
	var p := _particles(stage, at, box, color, count, life)
	p.direction = direction
	p.spread = 40.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.angular_velocity_max = 400.0
	p.gravity = Vector3.DOWN * 14.0
	p.emitting = true


## Shows what a blast covered: a hail of sparks over a fan that quickly fades.
static func cone(stage: Node3D, at: Vector3, forward: Vector3, reach: float, degrees: float) -> void:
	var half := deg_to_rad(degrees) / 2.0
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		for v: Vector3 in [Vector3.ZERO,
				forward.rotated(Vector3.UP, lerpf(-half, half, i / 12.0)) * reach,
				forward.rotated(Vector3.UP, lerpf(-half, half, (i + 1) / 12.0)) * reach]:
			fan.set_color(Color(1, 1, 1, 1.0 if v == Vector3.ZERO else 0.15))
			fan.add_vertex(v)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.0, 0.72, 0.3, 0.6)
	var sheet := MeshInstance3D.new()
	sheet.mesh = fan.commit()
	sheet.material_override = material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(sheet)
	sheet.global_position = at
	var tween := sheet.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.3)
	tween.tween_callback(sheet.queue_free)

	var pellet := BoxMesh.new()
	pellet.size = Vector3.ONE * 0.07
	var p := _particles(stage, at + forward * 0.8, pellet, Color(1.0, 0.75, 0.3), 45, 0.3)
	(p.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.direction = forward
	p.spread = degrees / 2.0
	p.flatness = 0.75
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = reach * 1.2
	p.initial_velocity_max = reach * 3.3
	p.emitting = true


## Several pellets in a slight cone round the line from the barrel to `to`, drawn as
## streaks that are gone in a blink. The first one always goes where it was aimed. The
## others fly on until something stops them, and are only for show.
static func pellets(stage: Node3D, from: Vector3, to: Vector3, reach: float, degrees: float, count: int) -> void:
	var straight := (to - from).normalized()
	var side := straight.cross(Vector3.UP).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var space := stage.get_world_3d().direct_space_state
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var end := to
		if i > 0:
			# Spread evenly round the middle, so it never looks like fewer.
			var off := deg_to_rad(degrees / 2.0) * sqrt(randf_range(0.15, 1.0))
			var way := straight.rotated(side, off).rotated(straight, TAU * (i + randf_range(-0.3, 0.3)) / (count - 1))
			end = from + way * reach
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, 5))
			if hit:
				end = hit.position
				burst(stage, end, hit.normal, 3, 3.0, 0.014, Color(1.0, 0.8, 0.45), 0.25)
		_streak(tool, from, end, 0.075 if i > 0 else 0.085)
	var streaks := MeshInstance3D.new()
	streaks.mesh = tool.commit()
	var material := _glowing()
	streaks.material_override = material
	streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streaks.set_meta(&"no_look", true)
	stage.add_child(streaks)
	streaks.global_transform = Transform3D.IDENTITY
	var tween := streaks.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.15)
	tween.tween_callback(streaks.queue_free)
	burst(stage, to, -straight, 6, 3.0, 0.02, Color(1.0, 0.8, 0.4), 0.25)


## Two thin crossed ribbons, see-through at the barrel and bright at the far end.
static func _streak(tool: SurfaceTool, from: Vector3, to: Vector3, width: float) -> void:
	var way := (to - from).normalized()
	var across := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() * width / 2.0
	for wide: Vector3 in [across, across.rotated(way, PI / 2.0)]:
		for corner: Array in [[from, -1, 0.35], [to, -1, 1.0], [to, 1, 1.0], [from, -1, 0.35], [to, 1, 1.0], [from, 1, 0.35]]:
			tool.set_color(Color(1.0, 0.8, 0.4, corner[2]))
			tool.add_vertex(corner[0] + wide * corner[1])


## What comes out of a barrel: a jagged flame for a blink, and a cone of sparks and
## specks of powder that fills at once and is gone in well under a second.
static func muzzle(stage: Node3D, at: Vector3, forward: Vector3, reach: float, degrees: float, count: int) -> void:
	var flame := SurfaceTool.new()
	flame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := forward.cross(Vector3.UP).normalized()
	for i in 9:
		var spin := TAU * i / 9.0
		var off := deg_to_rad(degrees / 2.0) * randf_range(0.2, 1.1)
		var tip := forward.rotated(side, off).rotated(forward, spin) * reach * randf_range(0.3, 0.6)
		var wide := tip.cross(forward).normalized() * reach * 0.035 * clampf(degrees / 25.0, 0.5, 1.0)
		for corner: Array in [[Vector3.ZERO - wide, Color(1.0, 0.95, 0.75)], [Vector3.ZERO + wide, Color(1.0, 0.95, 0.75)], [tip, Color(1.0, 0.5, 0.12)]]:
			flame.set_color(corner[1])
			flame.add_vertex(corner[0])
	var tongue := MeshInstance3D.new()
	tongue.mesh = flame.commit()
	var material := _glowing()
	tongue.material_override = material
	tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tongue.set_meta(&"no_look", true)
	stage.add_child(tongue)
	tongue.global_position = at
	var tween := tongue.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.09)
	tween.tween_callback(tongue.queue_free)

	_specks(stage, at, forward, degrees, count, reach, 0.26, Vector3(0.035, 0.26, 0.035),
			[Color(1.0, 0.97, 0.8), Color(1.0, 0.68, 0.22), Color(0.75, 0.2, 0.05)])
	_specks(stage, at, forward, degrees * 1.25, count, reach * 0.6, 0.5, Vector3(0.05, 0.07, 0.05),
			[Color(0.95, 0.75, 0.5), Color(0.55, 0.52, 0.5), Color(0.3, 0.3, 0.33)])


## They shoot out and brake so hard that the cone stands there from the first moment.
static func _specks(stage: Node3D, at: Vector3, forward: Vector3, degrees: float, count: int, reach: float,
		life: float, size: Vector3, colors: Array[Color]) -> void:
	var box := BoxMesh.new()
	box.size = size
	var p := _particles(stage, at, box, Color.WHITE, count, life)
	p.material_override = _glowing()
	var ramp := Gradient.new()
	ramp.offsets = [0.0, 0.35, 1.0]
	ramp.colors = PackedColorArray(colors)
	p.color_ramp = ramp
	p.particle_flag_align_y = true
	p.direction = forward
	p.spread = degrees / 2.0
	p.gravity = Vector3.DOWN * 1.5
	p.initial_velocity_min = reach * 1.5
	p.initial_velocity_max = reach * 9.0
	p.damping_min = reach * 16.0
	p.damping_max = reach * 26.0
	p.emitting = true


static func _glowing() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.disable_fog = true
	return material


## A small puff of rock dust.
static func dust(stage: Node3D, at: Vector3, direction: Vector3, amount: float, color: Color) -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.09 * amount
	puff.height = 0.16 * amount
	puff.radial_segments = 5
	puff.rings = 2
	var p := _particles(stage, at, puff, color, 4 + roundi(amount * 4.0), 1.0)
	p.direction = direction
	p.spread = 35.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.8
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.gravity = Vector3.DOWN * 1.2
	p.emitting = true


## A burst of light on everything around.
static func flash(stage: Node3D, at: Vector3, color: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 9.0
	light.light_energy = energy
	stage.add_child(light)
	light.global_position = at
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.22)
	tween.tween_callback(light.queue_free)


## Everything stops for a blink, so the eye catches a kill.
static func freeze(tree: SceneTree, seconds: float) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	tree.create_timer(seconds, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)


static func play(stage: Node3D, at: Vector3, sound: AudioStream, pitch := 1.0, volume_db := 0.0) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = sound
	speaker.unit_size = 12.0
	speaker.volume_db = volume_db
	speaker.pitch_scale = pitch * randf_range(0.95, 1.05)
	stage.add_child(speaker)
	speaker.global_position = at
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


static func boom() -> AudioStream:
	return _sound(&"boom", 0.9, func(t: float) -> float:
		var crack := randf_range(-1.0, 1.0) * exp(-t * 16.0)
		return crack + sin(TAU * (38.0 * t + 3.5 * (1.0 - exp(-t * 18.0)))) * exp(-t * 5.0) * 0.9)


static func splat() -> AudioStream:
	return _sound(&"splat", 0.25, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * exp(-t * 22.0) * (0.5 + 0.5 * sin(TAU * 60.0 * t)) * 0.6)


## A white comic star where a blow lands. Drawn on top of everything, gone in a blink.
static func star(stage: Node3D, at: Vector3, size: float) -> void:
	var spikes := SurfaceTool.new()
	spikes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := TAU * i / 8.0
		var tip := Vector3(cos(a), sin(a), 0.0) * (1.0 if i % 2 == 0 else 0.6)
		var side := Vector3(-sin(a), cos(a), 0.0) * 0.12
		for v: Vector3 in [tip, side, -side]:
			spikes.add_vertex(v)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.no_depth_test = true
	material.disable_fog = true
	material.albedo_color = Color.WHITE
	var mark := MeshInstance3D.new()
	mark.mesh = spikes.commit()
	mark.material_override = material
	mark.set_meta(&"no_look", true)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(mark)
	mark.global_position = at
	mark.scale = Vector3.ONE * size * 0.6
	var tween := mark.create_tween()
	tween.tween_property(mark, "scale", Vector3.ONE * size, 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.11)
	tween.tween_callback(mark.queue_free)


## Wood on a hollow head.
static func bonk() -> AudioStream:
	return _sound(&"bonk", 0.3, func(t: float) -> float:
		var fall := 250.0 * t + 8.0 * (1.0 - exp(-t * 32.0))
		return (sin(TAU * fall) * exp(-t * 15.0) + 0.45 * sin(TAU * fall * 2.6) * exp(-t * 34.0)) * 0.85)


## A blade through the air.
static func swish() -> AudioStream:
	return _sound(&"swish", 0.2, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * pow(sin(PI * t / 0.2), 2.0) * 0.55)


## An axe that goes fast: air that rises and falls with the blade, low and soft.
static func whip() -> AudioStream:
	return _sound(&"whip", 0.28, _whistle(230.0, 1250.0, 0.075))


## The same for something long and heavy.
static func whip_heavy() -> AudioStream:
	return _sound(&"whip_heavy", 0.46, _whistle(120.0, 800.0, 0.12))


## Noise through a narrow filter that rises from `low` to `high` and is loudest at `peak`
## seconds. Smooth, without the grain of plain noise.
static func _whistle(low: float, high: float, peak: float) -> Callable:
	var held := {"a": 0.0, "b": 0.0, "c": 0.0, "d": 0.0}
	return func(t: float) -> float:
		var fast := exp(-pow((t - peak) / (peak * (0.42 if t < peak else 0.75)), 2.0))
		var pull := 2.0 * sin(PI * lerpf(low, high, fast) / RATE)
		# The same filter twice, one after the other.
		held.a += pull * held.b
		held.b += pull * (randf_range(-1.0, 1.0) - held.a - 0.32 * held.b)
		held.c += pull * held.d
		held.d += pull * (held.b - held.c - 0.4 * held.d)
		var weight := sin(TAU * (90.0 * t + 2.0 * (1.0 - exp(-t * 30.0)))) * fast * 0.35
		return clampf(tanh(held.d * 2.2) * fast + weight, -1.0, 1.0)


## Hammer on iron: a hard knock with a few bell-like overtones.
static func clang() -> AudioStream:
	return _sound(&"clang", 0.5, func(t: float) -> float:
		var ring := sin(TAU * 1180.0 * t) + 0.7 * sin(TAU * 1930.0 * t) + 0.4 * sin(TAU * 3110.0 * t)
		return ring * exp(-t * 13.0) * 0.45 + randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.8)


## A rope pulled tight.
static func twang() -> AudioStream:
	return _sound(&"twang", 0.5, func(t: float) -> float:
		return sin(TAU * 92.0 * t + 2.0 * sin(TAU * 46.0 * t)) * exp(-t * 9.0) * 0.8)


## The boy, having the time of his life.
static func whee() -> AudioStream:
	return _sound(&"whee", 0.9, func(t: float) -> float:
		return sin(TAU * (620.0 * t + 420.0 * t * t) + 1.5 * sin(TAU * 7.0 * t)) * sin(PI * t / 0.9) * 0.35)


## A mountainside on the move.
static func rumble() -> AudioStream:
	return _sound(&"rumble", 3.2, func(t: float) -> float:
		var swell := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(1.8, 3.2, t))
		var knock := pow(maxf(sin(TAU * 7.0 * t + 3.0 * sin(TAU * 1.7 * t)), 0.0), 6.0)
		return (sin(TAU * 41.0 * t + 4.0 * sin(TAU * 5.0 * t)) * 0.5 + randf_range(-1.0, 1.0) * (0.35 + 0.9 * knock)) * swell)


## Stone giving way.
static func crack() -> AudioStream:
	return _sound(&"crack", 0.35, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * (exp(-t * 60.0) + 0.6 * exp(-absf(t - 0.09) * 70.0)) * 0.9 + sin(TAU * 75.0 * t) * exp(-t * 14.0) * 0.5)


## A heavy iron latch: it opens and falls shut.
static func clack() -> AudioStream:
	return _sound(&"clack", 0.16, func(t: float) -> float:
		var shut := maxf(t - 0.045, 0.0)
		var latch := sin(TAU * 1350.0 * t) * exp(-t * 130.0) * 0.5 + randf_range(-1.0, 1.0) * exp(-t * 300.0) * 0.6
		var body := (sin(TAU * 430.0 * shut) + 0.6 * sin(TAU * 980.0 * shut)) * exp(-shut * 55.0) + randf_range(-1.0, 1.0) * exp(-shut * 160.0)
		return latch + body * float(t > 0.045) * 0.9)


static func click() -> AudioStream:
	return _sound(&"click", 0.06, func(t: float) -> float:
		return sin(TAU * 1800.0 * t) * exp(-t * 90.0) * 0.4)


static func _sound(key: StringName, seconds: float, wave: Callable) -> AudioStream:
	if not _sounds.has(key):
		var data := PackedByteArray()
		var count := int(seconds * RATE)
		data.resize(count * 2)
		var smooth := 0.0
		for i in count:
			smooth = lerpf(smooth, wave.call(float(i) / RATE), 0.45)
			data.encode_s16(i * 2, int(clampf(smooth, -1.0, 1.0) * 32000.0))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.data = data
		_sounds[key] = stream
	return _sounds[key]


static func _particles(stage: Node3D, at: Vector3, mesh: Mesh, color: Color, count: int, life: float) -> CPUParticles3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 0.8))
	shrink.add_point(Vector2(1.0, 0.0))
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.material_override = material
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.scale_amount_curve = shrink
	stage.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	return p
