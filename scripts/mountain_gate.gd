extends Node3D
## What the title screen looks at: the clan's gate in the side of a mountain, with a platform in
## front of it over a sea of clouds. The first time, the camera comes down to it out of the sky.
## Only what the camera sees is there. The mountain is a wall, and has no back.
##
## The gate is the one in the showroom, ConceptWorks.great_gate(). Its foot is at the origin, and
## it looks towards +Z.

## Stone and snow. The faces of the tiles have worn edges, but snow has none.
class Stone extends TileBuilder:
	func put(points: Array, outward: Vector3, face: Face, more: Array, tone := 1.0, kinds := Vector3(-1, 0, 0), uvs := [], lit := Vector3.ZERO) -> void:
		var n: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
		var up := (n if n.dot(outward) > 0.0 else -n).y > top_from
		if (top_kind if up else kind) == TilePaint.SNOW:
			face = Face.GROUND
			more = [Vector4(1, 0, 0, 0), Vector4(1, 0, 0, 0), Vector4(1, 0, 0, 0)]
		super(points, outward, face, more, tone, kinds, uvs, lit)


## The camera is there.
signal arrived

## Seconds from the sky to the gate. It is at full speed at once, and slows down into the end:
## more so the higher EASE is.
const PAN := 4.6
const EASE := 2.4
## Seconds left of the way when somebody does not want to wait.
const HURRY := 0.7
## Where the camera ends, what it looks at, and how wide it sees (in degrees, up and down).
const EYE := Vector3(2.0, 7.0, 36.0)
const LOOKS_AT := Vector3(-7.2, 5.6, 0.0)
const WIDE := 42.0
## Where it begins: this much higher and further out, looking up by so many degrees.
const RISE := Vector3(-5.0, 40.0, 14.0)
const LOOK_UP := 34.0

const SNOW := Color(0.86, 0.86, 0.88)
const ROCK := Color(1.08, 1.10, 1.18)
## How strongly the fires light what is round them, and how far.
const GLOW := 3.2
const GLOW_REACH := 11.0
## The sky from the top down, and what far things fade into.
const ZENITH := Color(0.16, 0.24, 0.45)
const MID := Color(0.40, 0.49, 0.68)
const HORIZON := Color(0.96, 0.76, 0.62)
const HAZE := Color(0.72, 0.71, 0.80)
## The clouds, where they are thick and where they are thin.
const CLOUD := Color(0.86, 0.83, 0.88)
const CLOUD_SHADE := Color(0.52, 0.58, 0.75)

var camera := Camera3D.new()

var _lamps: Array[OmniLight3D] = []
var _way := 0.0
var _speed := 1.0 / PAN
var _there := false
var _clock := 0.0


func _ready() -> void:
	_air()
	_peaks()
	_clouds()
	var b := Stone.new(1)
	b.wobble = 0.03
	_mountain(b)
	_platform(b)
	ConceptWorks.new(b, ConceptBuilder.new(1)).great_gate()
	_snow_on_gate(b)
	b.commit(self)
	for side: float in [-1.0, 1.0]:
		_fire(Vector3(side * 3.9, 1.72, 3.9), side)
	# Colder than in the basin, and calm where the wall is far away.
	var paint: ShaderMaterial = TilePaint.surface().duplicate()
	paint.set_shader_parameter(&"calm_far", 0.75)
	paint.set_shader_parameter(&"calm_between", Vector2(10.0, 45.0))
	paint.set_shader_parameter(&"from_above", Color(0.98, 0.985, 1.0))
	paint.set_shader_parameter(&"from_below", Color(0.47, 0.50, 0.61))
	b._mesh.material_override = paint
	camera.fov = WIDE
	camera.far = 4000.0
	add_child(camera)
	camera.make_current()
	_place()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		b.shade(get_world_3d().direct_space_state)


func _process(delta: float) -> void:
	_clock += delta
	if not _there:
		# The first pictures can take long to make, and it should not jump.
		_way = minf(_way + minf(delta, 0.034) * _speed, 1.0)
		if _way == 1.0:
			_there = true
			arrived.emit()
	for i in _lamps.size():
		var beat := 0.10 * sin(_clock * 7.3 + i * 2.1) + 0.07 * sin(_clock * 12.7 + i * 4.0) + 0.05 * sin(_clock * 3.1 + i)
		_lamps[i].light_energy = GLOW * (1.0 + beat)
	_place()


## To the gate at once, or in a moment.
func skip(at_once := false) -> void:
	if at_once:
		_way = 1.0
		_there = true
		_place()
	else:
		_speed = maxf(_speed, (1.0 - _way) / HURRY)


## How much of the way is left, from 1 to 0.
func left() -> float:
	return 1.0 - _way


func _place() -> void:
	var t := 1.0 - pow(1.0 - _way, EASE)
	var eye := EYE + RISE * (1.0 - t)
	var aim := (LOOKS_AT - EYE).normalized()
	var turn := atan2(-aim.x, -aim.z)
	var pitch := lerpf(deg_to_rad(LOOK_UP), asin(aim.y), t)
	# Never quite still.
	turn += 0.006 * sin(_clock * 0.23)
	pitch += 0.004 * sin(_clock * 0.31)
	camera.transform = Transform3D(Basis.from_euler(Vector3(pitch, turn, 0.0)), eye)


# --- Rock ----------------------------------------------------------------------------------

## One great split of the mountain. `foot` is the middle of its front, `size` how wide, high and
## deep it is, `turn` which way it looks. `lean` is how much it falls back on its way up, and
## `slant` how its top slopes to the sides. Its corners are cut by `left_cut` and `right_cut`.
## `breaks` takes something off its upper part, on the left (below 0) or the right, and how much.
func _split(b: TileBuilder, foot: Vector3, size: Vector3, turn := 0.0, lean := 0.08, slant := 0.2, left_cut := 0.25, right_cut := 0.25, breaks := 0.0) -> void:
	var planes: Array[Plane] = []
	var put := func(n: Vector3, through: Vector3) -> void: planes.append(Plane(n.normalized(), through))
	var half := size.x / 2.0
	put.call(Vector3(0, lean, 1), Vector3.ZERO)
	put.call(Vector3(-0.8, lean * 1.6, 1), Vector3(-half + size.x * left_cut, 0, 0))
	put.call(Vector3(0.8, lean * 1.6, 1), Vector3(half - size.x * right_cut, 0, 0))
	put.call(Vector3(-1, 0.05, 0), Vector3(-half, 0, 0))
	put.call(Vector3(1, 0.05, 0), Vector3(half, 0, 0))
	put.call(Vector3.FORWARD, Vector3(0, 0, -size.z))
	put.call(Vector3(slant, 1, 0.42), Vector3(0, size.y, 0))
	put.call(Vector3.DOWN, Vector3.ZERO)
	# Where a corner has come off at the top, and a long slanting break further down.
	if breaks != 0.0:
		var side := signf(breaks)
		put.call(Vector3(side * 0.55, 0.42 + lean, 1), Vector3(side * half * 0.1, size.y - 13.0 * absf(breaks), -lean * size.y))
		put.call(Vector3(-side * 0.38, 0.13 + lean, 1), Vector3(-side * half * 0.2, size.y - 21.0 * absf(breaks), -lean * (size.y - 21.0 * absf(breaks))))
	b.solid(planes, Transform3D(Basis(Vector3.UP, turn), foot))


func _mountain(b: TileBuilder) -> void:
	b.top_from = 0.72
	b.use(TilePaint.DARK_ROCK, ROCK, TilePaint.SNOW, SNOW)
	# The wall behind it all, in broad steps that go back.
	_split(b, Vector3(10, -40, -3.2), Vector3(44, 78, 30), 0.0, 0.05, 0.12, 0.2, 0.2, 0.7)
	_split(b, Vector3(3, -40, -9), Vector3(30, 100, 30), 0.12, 0.05, -0.22, 0.3, 0.2, -1.2)
	_split(b, Vector3(26, -40, -8), Vector3(34, 118, 30), -0.1, 0.06, 0.25, 0.3, 0.2, -1.6)
	_split(b, Vector3(-11, -40, -14), Vector3(20, 72, 24), 0.35, 0.07, -0.35, 0.25, 0.3, -0.8)
	# On either side of the gate.
	_split(b, Vector3(-11.4, -40, 3.4), Vector3(8.5, 58.5, 16), 0.16, 0.035, -0.3, 0.3, 0.12, -0.55)
	_split(b, Vector3(-16.6, -40, 0.4), Vector3(8, 48, 14), 0.4, 0.05, -0.34, 0.3, 0.2)
	_split(b, Vector3(12.0, -40, 4.0), Vector3(9, 62, 16), -0.14, 0.035, 0.22, 0.12, 0.3, 0.7)
	_split(b, Vector3(19.5, -40, 7.0), Vector3(10, 53, 18), -0.3, 0.05, 0.3, 0.3, 0.2)
	_split(b, Vector3(28.0, -40, 10.0), Vector3(13, 66, 20), -0.35, 0.05, 0.2, 0.3, 0.2, -0.8)
	# Steps at their feet, where the snow lies.
	_split(b, Vector3(-13.6, -40, 5.6), Vector3(6.5, 43.4, 14), 0.3, 0.03, -0.25, 0.3, 0.2)
	_split(b, Vector3(-19.5, -40, 3.4), Vector3(6, 36.5, 12), 0.5, 0.04, -0.3, 0.3, 0.2)
	_split(b, Vector3(15.2, -40, 8.6), Vector3(7, 46.5, 14), -0.25, 0.03, 0.2, 0.25, 0.3)
	_split(b, Vector3(9.4, -40, 5.6), Vector3(4, 43.2, 10), -0.1, 0.03, 0.2, 0.25, 0.25)
	_split(b, Vector3(-8.7, -40, 4.6), Vector3(3.4, 45.4, 10), 0.1, 0.03, -0.3, 0.3, 0.2)
	# The brow above the gate.
	_brow(b, Vector3(0.6, 15.7, 4.6), Vector3(21, 9.5, 14), 0.05, -0.12)
	_brow(b, Vector3(6.5, 21.5, 2.2), Vector3(17, 9.0, 14), -0.1, 0.24)


## Rock that hangs out over something: its underside slants up and out. `foot` is the lowest edge.
func _brow(b: TileBuilder, foot: Vector3, size: Vector3, turn: float, slant: float) -> void:
	var planes: Array[Plane] = []
	var put := func(n: Vector3, through: Vector3) -> void: planes.append(Plane(n.normalized(), through))
	put.call(Vector3(0, 0.1, 1), Vector3(0, 2.0, 0))
	put.call(Vector3(-0.6, 0.14, 1), Vector3(-size.x * 0.22, 2.0, 0))
	put.call(Vector3(0.6, 0.14, 1), Vector3(size.x * 0.22, 2.0, 0))
	put.call(Vector3(slant * 0.8, -1, 0.42), Vector3(0, 0.6, 0))
	put.call(Vector3(slant, 1, 0.5), Vector3(0, size.y, 0))
	put.call(Vector3.LEFT, Vector3(-size.x / 2, 0, 0))
	put.call(Vector3.RIGHT, Vector3(size.x / 2, 0, 0))
	put.call(Vector3.FORWARD, Vector3(0, 0, -size.z))
	b.solid(planes, Transform3D(Basis(Vector3.UP, turn), foot))


func _platform(b: TileBuilder) -> void:
	# The rock it stands on, hanging out over the clouds.
	b.use(TilePaint.DARK_ROCK, ROCK, TilePaint.SNOW, SNOW)
	var planes: Array[Plane] = []
	var put := func(n: Vector3, through: Vector3) -> void: planes.append(Plane(n.normalized(), through))
	put.call(Vector3.UP, Vector3(0, -0.22, 0))
	put.call(Vector3(0.05, -0.32, 1), Vector3(0, 0, 15.5))
	put.call(Vector3(-0.75, -0.38, 0.8), Vector3(-9.5, 0, 12.5))
	put.call(Vector3(0.7, -0.35, 0.8), Vector3(10, 0, 12.8))
	put.call(Vector3(-1, -0.3, 0.12), Vector3(-13.0, 0, 6))
	put.call(Vector3(1, -0.3, 0.1), Vector3(14, 0, 6))
	put.call(Vector3.FORWARD, Vector3(0, 0, -4))
	put.call(Vector3.DOWN, Vector3(0, -30, 0))
	b.solid(planes)
	# What the clan laid on it: a few very large stones, trodden bare in the middle.
	b.use(TilePaint.CUT_STONE, Color(0.95, 0.96, 1.0), TilePaint.CUT_STONE, Color(1.08, 1.09, 1.12))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for row in 3:
		var z := 5.2 + row * 3.3
		for i in 3:
			var x := (i - 1) * 3.5
			_stone_plate(b, Vector3(x + rng.randf_range(-0.06, 0.06), 0.0, z + 1.6), Vector2(3.36, 3.14), rng.randf_range(-0.012, 0.012))
	# Two standing stones at the brink.
	var works := ConceptWorks.new(b, ConceptBuilder.new(1))
	for side: float in [-1.0, 1.0]:
		b.use(TilePaint.CUT_STONE, Color(0.92, 0.93, 0.98))
		works.pillar(Vector3(side * 8.0, 0, 11.6), 1.7, 1.6, 3.6 if side < 0.0 else 3.2, -side * 0.35)
		b.use(TilePaint.SNOW, SNOW)
		_drift(b, Vector3(side * 7.65, 3.55 if side < 0.0 else 3.15, 11.6), Vector3(0.8, 0.4, 0.8), 0.3)
		_drift(b, Vector3(side * 8.1, -0.3, 11.9), Vector3(1.9, 0.75, 1.6), side * 0.4)
	# Snow that the wind has laid against the rock.
	b.use(TilePaint.SNOW, SNOW)
	for drift: Array in [[Vector3(-9.6, -0.3, 6.0), Vector3(3.0, 1.0, 4.6), 0.1], [Vector3(-8.4, -0.3, 10.4), Vector3(2.4, 0.5, 2.6), 0.5],
			[Vector3(9.9, -0.3, 6.6), Vector3(3.0, 1.2, 4.4), -0.1], [Vector3(9.6, -0.3, 11.0), Vector3(2.6, 0.55, 2.0), -0.4],
			[Vector3(-6.6, -0.3, 4.4), Vector3(1.7, 0.75, 2.0), 0.0], [Vector3(6.9, -0.3, 4.4), Vector3(1.8, 0.85, 2.2), 0.0]]:
		_drift(b, drift[0], drift[1], drift[2])


func _stone_plate(b: TileBuilder, at: Vector3, size: Vector2, tilt: float) -> void:
	var cut: Array[Plane] = [Plane(Vector3.UP, 0.0), Plane(Vector3.DOWN, 0.5)]
	for side: float in [-1.0, 1.0]:
		cut.append(Plane(Vector3(side, 0, 0), size.x / 2.0))
		cut.append(Plane(Vector3(0, 0, side), size.y / 2.0))
		cut.append(Plane(Vector3(side, 1, 0).normalized(), (size.x / 2.0 - 0.1) / sqrt(2.0)))
		cut.append(Plane(Vector3(0, 1, side).normalized(), (size.y / 2.0 - 0.1) / sqrt(2.0)))
	b.solid(cut, Transform3D(Basis(Vector3.BACK, tilt), at))


## A low heap with a few broad faces. `size` is half as wide, high and deep as it is.
func _drift(b: TileBuilder, at: Vector3, size: Vector3, turn: float) -> void:
	var cut: Array[Plane] = [Plane(Vector3.DOWN, 0.0), Plane(Vector3(0.1, 1, 0.12).normalized(), 0.72)]
	for i in 7:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0)
		cut.append(Plane((out + Vector3.UP * 1.1).normalized(), 0.74))
	b.solid(cut, Transform3D(Basis(Vector3.UP, turn).scaled_local(size), at))


func _snow_on_gate(b: TileBuilder) -> void:
	b.use(TilePaint.SNOW, SNOW)
	_lintel(b, Vector3(0, 13.98, 0.8), 12.3, 0.55, 4.5)
	# On the shoulders of the outer stones. The bowls burn.
	for side: float in [-1.0, 1.0]:
		_drift(b, Vector3(side * 6.75, 8.12, 0.5), Vector3(1.05, 0.5, 1.4), 0.2)


static func _lintel(b: TileBuilder, middle: Vector3, wide: float, tall: float, deep: float) -> void:
	ConceptWorks.new(b, ConceptBuilder.new(1)).lintel(middle, wide, tall, deep)


# --- Fire --------------------------------------------------------------------------------------

## A fire in a bowl: tongues that lean on each other, sparks, and a lamp without shadows.
func _fire(at: Vector3, seed_: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(seed_ * 7 + 20)
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The embers fill the bowl.
	for i in 8:
		var rim := func(k: int) -> Vector3: return Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 8.0) * 0.86
		for v: Vector3 in [Vector3.ZERO, rim.call(i), rim.call(i + 1)]:
			made.set_color(Color(0, 0, 0.5))
			made.set_uv(Vector2(0, 0.4))
			made.add_vertex(v)
	_tongue(made, rng, Vector3.ZERO, 0.50, 2.35)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0 + rng.randf_range(-0.3, 0.3))
		_tongue(made, rng, out * rng.randf_range(0.40, 0.54), rng.randf_range(0.24, 0.33), rng.randf_range(0.95, 1.65))
	var fire := MeshInstance3D.new()
	fire.mesh = made.commit()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/flame.gdshader")
	fire.material_override = paint
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.extra_cull_margin = 2.0
	fire.position = at
	add_child(fire)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.56, 0.24)
	lamp.light_energy = GLOW
	lamp.omni_range = GLOW_REACH
	lamp.omni_attenuation = 1.3
	lamp.position = at + Vector3(0, 1.1, 0.5)
	add_child(lamp)
	_lamps.append(lamp)
	_sparks(at + Vector3.UP * 0.6)


## One tongue: thickest a little over its foot, and five flat sides.
func _tongue(made: SurfaceTool, rng: RandomNumberGenerator, foot: Vector3, wide: float, high: float) -> void:
	const SIDES := 5
	const SHAPE: Array[Vector2] = [Vector2(0.0, 0.7), Vector2(0.22, 1.0), Vector2(0.55, 0.62), Vector2(1.0, 0.0)]
	var own := rng.randf()
	var turn := rng.randf() * TAU
	for k in SHAPE.size() - 1:
		for i in SIDES:
			var corner := func(level: int, j: int) -> Vector3:
				return foot + Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * j / SIDES) * wide * SHAPE[level].y + Vector3.UP * high * SHAPE[level].x
			var tone := Color(own, minf(high / 2.0, 1.0), [0.2, 1.0, 0.5, 0.8, 0.0][i])
			for step: Array in [[k, i], [k, i + 1], [k + 1, i + 1], [k, i], [k + 1, i + 1], [k + 1, i]]:
				made.set_color(tone)
				made.set_uv(Vector2(0, SHAPE[step[0]].x))
				made.add_vertex(corner.call(step[0], step[1]))


func _sparks(at: Vector3) -> void:
	var sparks := CPUParticles3D.new()
	var bit := QuadMesh.new()
	bit.size = Vector2.ONE * 0.07
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.albedo_color = Color(1.0, 0.66, 0.24)
	bit.material = paint
	sparks.mesh = bit
	sparks.amount = 14
	sparks.lifetime = 2.4
	sparks.preprocess = 2.4
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.45
	sparks.direction = Vector3(-0.25, 1, 0.1)
	sparks.spread = 16.0
	sparks.gravity = Vector3(-0.5, 0.3, 0.1)
	sparks.initial_velocity_min = 0.9
	sparks.initial_velocity_max = 2.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = shrink
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.position = at
	add_child(sparks)


# --- Far away --------------------------------------------------------------------------------

func _air() -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_SKY
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/sky.gdshader")
	for key: Array in [[&"zenith", ZENITH], [&"mid", MID], [&"horizon", HORIZON], [&"haze", HAZE]]:
		paint.set_shader_parameter(key[0], key[1])
	air.sky = Sky.new()
	air.sky.sky_material = paint
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color.WHITE
	var world := WorldEnvironment.new()
	world.environment = air
	add_child(world)
	var snow := Motes.new()
	snow.amount = 2600
	snow.size = 0.038
	snow.drift = Vector3(-0.9, -1.1, 0.25)
	snow.area = Vector3(46, 28, 46)
	add_child(snow)


## Other mountains, white and still. Each is one mesh of large faces, lighter on one side, and
## paler the further away it is.
func _peaks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Which way (degrees to the left of straight ahead), how far, how high over the clouds, how wide.
	for peak: Array in [[14, 1500, 400, 420], [21, 1150, 300, 330], [27, 1650, 560, 520], [35, 1000, 235, 300], [41, 1500, 470, 430], [49, 1200, 330, 380], [58, 1600, 420, 460], [5, 1400, 280, 400], [-5, 1600, 420, 460], [-16, 1500, 350, 460], [-27, 1500, 460, 460], [-40, 1400, 360, 460]]:
		var turn := deg_to_rad(peak[0])
		_peak(made, rng, Vector3(-sin(turn) * peak[1], -60.0, -cos(turn) * peak[1]), peak[3], peak[2] + 60.0, peak[1])
	var seen := MeshInstance3D.new()
	seen.mesh = made.commit()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	seen.material_override = paint
	add_child(seen)


## A summit with two shoulders. The snow lies on what is not too steep.
func _peak(made: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, wide: float, high: float, far: float) -> void:
	_cone(made, rng, at, wide, high, far)
	for side: float in [-1.0, 1.0]:
		var share := rng.randf_range(0.45, 0.72)
		_cone(made, rng, at + Vector3(side * wide * rng.randf_range(0.45, 0.7), 0, wide * rng.randf_range(0.0, 0.3)), wide * share * 1.15, high * share, far)


func _cone(made: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, wide: float, high: float, far: float) -> void:
	const SIDES := 11
	const LEVELS: Array[float] = [0.0, 0.22, 0.45, 0.66, 0.85, 1.0]
	var rings: Array[PackedVector3Array] = []
	var spin := rng.randf() * TAU
	var tip := Vector3(rng.randf_range(-0.2, 0.2) * wide, high, rng.randf_range(-0.1, 0.1) * wide)
	var ridges := PackedFloat32Array()
	for i in SIDES:
		ridges.append(rng.randf_range(1.12, 1.4) if i % 2 == 0 else rng.randf_range(0.62, 0.85))
	for k in LEVELS.size():
		var t := LEVELS[k]
		var ring := PackedVector3Array()
		for i in SIDES:
			var out := Vector3.RIGHT.rotated(Vector3.UP, spin + TAU * (i + t * 0.5) / SIDES)
			var r := wide * pow(1.0 - t, 1.2) * lerpf(ridges[i], 1.0, t * 0.6) * rng.randf_range(0.88, 1.12)
			ring.append(at + out * r + tip * t + Vector3.UP * (rng.randf_range(-0.05, 0.05) * high if t > 0.0 and t < 1.0 else 0.0))
		rings.append(ring)
	var away := clampf(inverse_lerp(800.0, 2000.0, far), 0.0, 1.0)
	for k in LEVELS.size() - 1:
		for i in SIDES:
			var j := (i + 1) % SIDES
			for three: Array in [[rings[k][i], rings[k][j], rings[k + 1][j]], [rings[k][i], rings[k + 1][j], rings[k + 1][i]]]:
				var n: Vector3 = (three[2] - three[0]).cross(three[1] - three[0]).normalized()
				if n.y < 0.0:
					n = -n
				var lit := smoothstep(-0.5, 0.6, n.x * 0.85 + n.z * 0.15 + n.y * 0.2)
				var tone := Color(0.46, 0.53, 0.72).lerp(Color(0.97, 0.90, 0.90), lit)
				if n.y < 0.52:
					tone = Color(0.27, 0.31, 0.45).lerp(Color(0.52, 0.49, 0.57), lit)
				for v: Vector3 in three:
					var low := 1.0 - clampf((v.y - at.y) / 330.0, 0.0, 1.0)
					made.set_color(tone.lerp(HAZE, clampf(0.05 + away * 0.35 + low * 0.55, 0.0, 1.0)))
					made.add_vertex(v)


## A sea of cloud under the platform in a few layers, and thin ones over the mountain that the
## camera comes down through.
func _clouds() -> void:
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.width = 512
	noise.height = 512
	noise.generate_mipmaps = true
	var kind := FastNoiseLite.new()
	kind.seed = 7
	kind.frequency = 0.008
	kind.fractal_octaves = 5
	noise.noise = kind
	# How high, how thick, how far out it is whole, where it has broken up, and which comes first.
	for sheet: Array in [[-46.0, 1.0, 1500.0, 3000.0, -4], [-30.0, 0.9, 200.0, 900.0, -3], [-19.0, 0.75, 30.0, 330.0, -2], [-11.0, 0.55, 5.0, 170.0, -1], [100.0, 0.5, -400.0, 260.0, 1], [150.0, 0.55, -500.0, 300.0, 0]]:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/clouds.gdshader")
		paint.render_priority = sheet[4]
		for key: Array in [[&"noise", noise], [&"opacity", sheet[1]], [&"solid_radius", sheet[2]], [&"open_radius", sheet[3]], [&"end_radius", 2600.0],
				[&"tint", CLOUD], [&"shade", CLOUD_SHADE], [&"drift", Vector2(0.0032, 0.0014)]]:
			paint.set_shader_parameter(key[0], key[1])
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 5200.0
		var layer := MeshInstance3D.new()
		layer.mesh = plane
		layer.material_override = paint
		layer.position.y = sheet[0]
		add_child(layer)
