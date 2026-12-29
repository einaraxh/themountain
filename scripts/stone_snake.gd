extends Node3D
## How the fire snake looks and bends: a long body of nested stone plates over embers. Only the head is
## animated (fire_snake.gd moves `head`). A smooth line is laid from the hole, once round it on the
## floor, up in an S and to the back of the head, and the plates are threaded on that line. The bends of
## the neck follow the head a little later the further down they are, and a slow wave runs along it.
## When it hides, the whole body is pulled back along the same line into the hole.

const Works := preload("res://scripts/quarry_works.gd")

## The coil round the hole: its radius, how high it lies, and how far round it goes.
const COIL := 2.95
const COIL_UP := 0.95
const ROUND := TAU * 0.86
## Metres between two plates, and how many there are.
const APART := 0.56
const MOST := 52
const BITE := Color(1.0, 0.62, 0.16)

## In metres, the middle of its floor being the origin.
var head := Node3D.new()
var jaw := Node3D.new()
## Where it looks, on the ground.
var way := Vector3.BACK
## 0 pulled into the hole, 1 all out, and how far it has sunk to the ground, knocked out.
var out := 0.0
var down := 0.0

var _line := Curve3D.new()
var _plates: Array[MeshInstance3D] = []
var _bends: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
## The coil turns after the head, slowly: an angle, and the same as a direction.
var _facing := 0.0
var _turn := Vector3.BACK
var _time := 0.0
var _tongue := Node3D.new()
var _embers := _glow(BITE)
var _eyes := _glow(Color(1.0, 0.86, 0.3))


static func _glow(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint


func _ready() -> void:
	_line.bake_interval = 0.3
	var plates: Array[Mesh] = [_plate(1), _plate(2), _plate(3)]
	var core := CylinderMesh.new()
	core.top_radius = 0.8
	core.bottom_radius = 0.8
	core.height = 1.0
	core.radial_segments = 8
	core.rings = 1
	for i in MOST:
		var plate := MeshInstance3D.new()
		plate.mesh = plates[i * 5 % 3]
		plate.material_override = TilePaint.surface()
		plate.set_meta(&"no_look", true)
		add_child(plate)
		_plates.append(plate)
		var ember := MeshInstance3D.new()
		ember.mesh = core
		ember.rotation.x = PI / 2.0
		ember.material_override = _embers
		ember.set_meta(&"no_look", true)
		plate.add_child(ember)
	_build_head()


# --- Its shapes ----------------------------------------------------------------------------------

## A ring of stone for a body with radius 1, open at both ends. Its back edge is wider and lies over the
## front of the next one. Slate on the back, warmer stone under the belly.
func _plate(seed_: int) -> Mesh:
	var b := TileBuilder.new(seed_)
	b.solid_faces = false
	b.wobble = 0.1
	const SIDES := 10
	var ring := func(z: float, size: float, ridge: float) -> PackedVector3Array:
		var points := PackedVector3Array()
		for i in SIDES:
			var a := TAU * i / SIDES + PI / 2.0
			var tall := 1.0 + (ridge if i == 0 else ridge * 0.25 if i in [1, 9] else 0.0)
			points.append(Vector3(cos(a), sin(a) * (0.92 if sin(a) > 0.0 else 0.78) * tall, z) * Vector3(size, size, 1.0))
		return points
	var front: PackedVector3Array = ring.call(-0.62, 0.84, 0.0)
	var middle: PackedVector3Array = ring.call(-0.12, 1.0, 0.1)
	var back: PackedVector3Array = ring.call(0.62, 1.1, 0.36)
	var inside: PackedVector3Array = ring.call(0.5, 0.9, 0.0)
	for i in SIDES:
		var next := (i + 1) % SIDES
		var under := i in [4, 5]
		if under:
			b.use(TilePaint.STONE, Color(1.25, 0.98, 0.78))
		else:
			b.use(TilePaint.DARK_ROCK, Color(1.25, 1.1, 1.1) if i in [0, 9] else Color(0.95, 0.88, 0.92))
		var away := middle[i] + middle[next]
		b.quad(front[i], front[next], middle[next], middle[i], away)
		b.quad(middle[i], middle[next], back[next], back[i], away)
		b.use(TilePaint.DARK_ROCK, Color(0.6, 0.5, 0.5))
		b.quad(back[i], back[next], inside[next], inside[i], Vector3.BACK)
	return b.to_mesh()


## Skin over six-sided cuts. Each cut: z, half its width, top, bottom.
func _skin(b: TileBuilder, cuts: Array[Vector4], sharp := 0.5) -> void:
	var rings: Array[PackedVector3Array] = []
	for cut in cuts:
		var side := lerpf(cut.w, cut.z, 0.42)
		rings.append(PackedVector3Array([Vector3(-cut.y * 0.8, cut.w, cut.x), Vector3(-cut.y, side, cut.x), Vector3(-cut.y * sharp, cut.z, cut.x), Vector3(cut.y * sharp, cut.z, cut.x), Vector3(cut.y, side, cut.x), Vector3(cut.y * 0.8, cut.w, cut.x)]))
	for k in range(1, rings.size()):
		for i in 6:
			var next := (i + 1) % 6
			var middle := Vector3(0, (cuts[k].z + cuts[k].w) / 2.0, cuts[k].x)
			var out_of := (rings[k][i] + rings[k][next]) / 2.0 - middle
			b.tri(rings[k - 1][i], rings[k - 1][next], rings[k][next], out_of)
			b.tri(rings[k - 1][i], rings[k][next], rings[k][i], out_of)
	b.flat(rings[0], Vector3.BACK)
	b.flat(rings[-1], Vector3.FORWARD)


func _build_head() -> void:
	add_child(head)
	var b := TileBuilder.new(5)
	b.solid_faces = false
	b.wobble = 0.08
	b.use(TilePaint.DARK_ROCK, Color(1.2, 1.05, 1.05))
	# An arrowhead: narrow neck, wide behind the jaws, flat snout.
	_skin(b, [Vector4(1.1, 0.62, 0.5, -0.4), Vector4(0.45, 1.12, 0.72, -0.3), Vector4(-0.1, 1.28, 0.8, -0.16), Vector4(-0.9, 1.0, 0.84, -0.08), Vector4(-1.7, 0.72, 0.5, -0.04), Vector4(-2.5, 0.46, 0.26, 0.0)] as Array[Vector4])
	# Brows that frown over the eyes, and a crest of splinters that lies back.
	b.use(TilePaint.DARK_ROCK, Color(0.85, 0.75, 0.78))
	var spike := func(from: Vector3, to: Vector3, thick: float) -> void:
		b.bar(from, to, PackedVector2Array([Vector2(-thick, -thick * 0.5), Vector2(thick, -thick * 0.5), Vector2(0, thick)]), 0.1)
	for side: float in [-1.0, 1.0]:
		b.box(Transform3D(Basis(Vector3.UP, side * 0.32) * Basis(Vector3.BACK, side * -0.42) * Basis(Vector3.RIGHT, -0.24), Vector3(side * 0.74, 0.74, -0.95)), Vector3(0.5, 0.2, 1.25))
		spike.call(Vector3(side * 0.62, 0.62, 0.1), Vector3(side * 1.05, 1.15, 1.7), 0.26)
		spike.call(Vector3(side * 1.05, 0.25, 0.25), Vector3(side * 1.65, 0.35, 1.5), 0.22)
		spike.call(Vector3(side * 1.0, -0.05, 0.4), Vector3(side * 1.35, -0.35, 1.3), 0.15)
	spike.call(Vector3(0, 0.7, 0.1), Vector3(0, 1.3, 1.5), 0.2)
	# Fangs.
	b.use(TilePaint.BONE, Color(1.15, 1.1, 1.0))
	for side: float in [-1.0, 1.0]:
		b.bar(Vector3(side * 0.42, 0.02, -2.15), Vector3(side * 0.4, -0.78, -1.92), PackedVector2Array([Vector2(-0.1, -0.1), Vector2(0.1, -0.1), Vector2(0.1, 0.1), Vector2(-0.1, 0.1)]), 0.12)
	Works.show(head, b)
	var low := TileBuilder.new(6)
	low.solid_faces = false
	low.use(TilePaint.STONE, Color(1.05, 0.85, 0.72))
	jaw.position = Vector3(0, -0.12, 0.35)
	head.add_child(jaw)
	_skin(low, [Vector4(0.3, 0.8, -0.05, -0.42), Vector4(-0.5, 1.05, 0.0, -0.4), Vector4(-1.6, 0.74, 0.02, -0.3), Vector4(-2.65, 0.4, 0.04, -0.14)] as Array[Vector4], 0.92)
	Works.show(jaw, low)
	# Fire in its throat, eyes, and a split tongue.
	_box(jaw, Vector3(0, 0.05, -1.1), Vector3(1.15, 0.05, 2.1), _embers)
	for side: float in [-1.0, 1.0]:
		var eye := _box(head, Vector3(side * 0.83, 0.42, -1.12), Vector3(0.24, 0.24, 0.5), _eyes)
		eye.basis = Basis(Vector3.UP, side * 0.32) * Basis(Vector3.RIGHT, -0.24)
		var slit := _box(eye, Vector3(side * 0.09, 0.0, -0.06), Vector3(0.1, 0.26, 0.09), _glow(Color(0.12, 0.03, 0.02)))
		slit.position.z = -0.2
		var fork := _box(_tongue, Vector3(side * 0.12, 0, -1.25), Vector3(0.07, 0.05, 0.6), _embers)
		fork.rotation.y = -side * 0.4
	_box(_tongue, Vector3(0, 0, -0.5), Vector3(0.12, 0.06, 1.1), _embers)
	_tongue.position = Vector3(0, 0.0, -1.9)
	head.add_child(_tongue)


func _box(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = paint
	part.set_meta(&"no_look", true)
	parent.add_child(part)
	return part


# --- How it moves -------------------------------------------------------------------------------

## Where the head goes when `out` is less than 1: back along the line. Call before the head is turned.
func follow(goal: Vector3, delta: float, speed: float) -> void:
	_time += delta
	var soft := func(rate: float) -> float: return 1.0 - exp(-rate * delta) if delta > 0.0 else 1.0
	_facing = lerp_angle(_facing, atan2(way.x, way.z), soft.call(1.6))
	_turn = Vector3(sin(_facing), 0, cos(_facing))
	_lay_line(goal)
	if out >= 0.999:
		head.position = head.position.lerp(goal, soft.call(speed))
	else:
		head.position = _line.sample_baked(maxf(_line.get_baked_length() * out, 0.5), true)
	# The bends come after, the lowest last.
	var before := head.position
	for i in 3:
		_bends[i] = _bends[i].lerp(before, soft.call([9.0, 6.0, 4.0][i]))
		before = _bends[i]


func _lay_line(tip: Vector3) -> void:
	var points: Array[Vector3] = [Vector3(0, -7.0, 0), Vector3(0, -2.5, 0)]
	var last := atan2(_turn.z, _turn.x) + PI
	for i in 7:
		var a := last - ROUND * (1.0 - i / 6.0)
		points.append(Vector3(cos(a) * COIL, COIL_UP + 0.12 * sin(_time * 1.3 + i * 1.7), sin(a) * COIL))
	points[2] = points[2] * Vector3(0.8, 0.75, 0.8)
	var tall := tip.y
	var sway := _turn.cross(Vector3.UP) * sin(_time * 0.9)
	# Up in an S behind the head: forward, back, and forward again.
	var up: Array[Vector3] = [
		_turn * 0.15 + Vector3.UP * (1.7 + tall * 0.1) + sway * 0.6,
		_turn * -1.25 + Vector3.UP * tall * 0.6 - sway * 0.6,
		_bends[1] * Vector3(0.6, 0, 0.6) - _turn * 1.5 + Vector3.UP * tall * 0.88]
	var lying := Vector3(tip.x, 0, tip.z)
	var flat: Array[Vector3] = [lying * 0.05 - _turn * 1.2 + Vector3.UP * 1.7, lying * 0.42 + Vector3.UP * 2.1, lying * 0.75 + Vector3.UP * 1.2]
	for i in 3:
		points.append(up[i].lerp(flat[i], down))
	points.append(tip)
	_line.clear_points()
	for i in points.size():
		var a := points[maxi(i - 1, 0)]
		var c := points[mini(i + 1, points.size() - 1)]
		var lean := (c - a) / 6.0
		if i == points.size() - 1:
			lean = -head.basis.z * 0.7
		_line.add_point(points[i], -lean, lean)


## Threads the plates on the line, up to the back of the head. Call when the head has been turned.
func thread() -> void:
	_lay_line(head.position + head.basis.z * 0.7 if out >= 0.999 else head.position)
	var long := _line.get_baked_length()
	# Pulled in, the line still goes the whole way, and only the first part of it is used.
	if out < 0.999:
		_lay_line(_rest)
		long = _line.get_baked_length() * out
	else:
		_rest = head.position + head.basis.z * 0.7
	var glows := 0.72 + 0.2 * sin(_time * 2.1) + 0.08 * sin(_time * 7.3)
	_embers.albedo_color = Color(1.0, 0.5, 0.12).lerp(Color(1.0, 0.72, 0.25), glows) if down < 0.5 else Color(0.5, 0.16, 0.08)
	_eyes.albedo_color = Color(1.0, 0.86, 0.3).lerp(Color(0.3, 0.12, 0.08), down)
	_tongue.visible = down < 0.5 and fmod(_time, 2.9) < 0.75
	_tongue.scale = Vector3(1, 1, 0.3 + absf(sin(fmod(_time, 2.9) / 0.75 * PI * 2.0)))
	_tongue.rotation.x = sin(_time * 26.0) * 0.18
	head.visible = out > 0.12
	for i in MOST:
		var back := i * APART
		var s := long - back
		var plate := _plates[i]
		plate.visible = s > 3.0
		if not plate.visible:
			continue
		var at := _line.sample_baked(s, true)
		var along := (_line.sample_baked(minf(s + 0.35, _line.get_baked_length()), true) - _line.sample_baked(s - 0.35, true)).normalized()
		var over := (Vector3.UP * (1.0 - absf(along.y)) - _turn * along.y).slide(along).normalized()
		var side := along.cross(over).normalized()
		# The wave dies out towards the head and in the hole.
		var wave := sin(s * 0.85 - _time * 2.6) * 0.26 * smoothstep(0.6, 4.0, back) * smoothstep(4.0, 8.0, s) * (1.0 - 0.8 * down)
		var girth := lerpf(0.62, 0.86, smoothstep(1.5, 9.0, back))
		# A hood, like a cobra's, that folds up when it is out cold.
		var hood := exp(-pow((back - 2.1) / 1.3, 2.0)) * (1.0 - down)
		plate.transform = Transform3D(Basis(side * girth * (1.0 + hood * 1.25), over * girth * (1.0 - hood * 0.12), -along * 0.78), at + side * wave)


var _rest := Vector3(0, 6, 0)
