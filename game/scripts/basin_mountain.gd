class_name BasinMountain
extends Node3D
## The mountain behind the terraces, the ridges round the lake and the clouds. Huge, and
## made of few, large facets: nobody gets there, for now. Far up lies a gate, with a chain
## of lanterns leading to it that light up when the lift runs again.

const SUMMIT := Vector3(560, 700, -470)
const SPREAD := 760.0
const ROCK := Color(0.44, 0.45, 0.52)
const SNOW := Color(0.95, 0.96, 1.0)
const WOODS := Color(0.24, 0.33, 0.25)
## Seen from the basin the gate and its lanterns lie in this direction, on the rock itself.
const LOOK_FROM := Vector3(20, 10, -30)
const GATE_SEEN := Vector3(440, 330, -330)

var _rng := RandomNumberGenerator.new()
var _builder: FacetBuilder
var _lamps: Array[MeshInstance3D] = []
var _clouds := Node3D.new()
var _slope := TriangleMesh.new()
var _facing := Basis.IDENTITY


func build() -> void:
	_rng.seed = 8
	_builder = FacetBuilder.new(8)
	_peak(SUMMIT, SPREAD, 7, 0.4)
	_peak(Vector3(270, 330, -560), 420.0, 5, 1.7)
	_peak(Vector3(860, 430, -60), 520.0, 6, 0.9)
	_peak(Vector3(-160, 210, -900), 520.0, 6, 2.2)
	_slope.create_from_faces(_builder._verts)
	_show(_builder, 120.0, 3200.0, 60.0)
	_builder = FacetBuilder.new(9)
	_ridges(2300.0, 330.0, 0.62)
	_ridges(3300.0, 560.0, 0.5)
	_show(_builder, 200.0, 3000.0, 120.0)
	_make_clouds()
	_make_gate()


## A peak with sharp ridges running down from it, and gullies in between.
func _peak(top: Vector3, spread: float, ridges: int, turn: float) -> void:
	var around := ridges * 6
	var rings := 11
	var rows: Array[PackedVector3Array] = []
	for r in rings + 1:
		var out := float(r) / rings
		var row := PackedVector3Array()
		for i in around:
			var ridge := 1.0 - absf(fposmod(float(i) / 6.0, 1.0) * 2.0 - 1.0)
			var own := 0.5 + 0.5 * sin(floorf(float(i) / 6.0 + 0.5) * 2.4 + turn)
			var angle := TAU * i / around + turn + sin(out * 5.0 + turn) * 0.16 + _rng.randf_range(-0.05, 0.05)
			var height := pow(1.0 - out, 1.32) * (1.0 + (ridge - 0.55) * (0.55 + 0.5 * own) * smoothstep(0.0, 0.3, out) * (1.0 - out * 0.4))
			height += _rng.randf_range(-0.022, 0.022) * smoothstep(0.0, 0.1, out)
			# Shoulders: the ridge drops in steps.
			height += 0.035 * sin(out * 17.0 + own * 6.0) * smoothstep(0.1, 0.3, out) * ridge
			var way := Vector2.from_angle(angle) * spread * out * _rng.randf_range(0.96, 1.04)
			var at := Vector3(top.x + way.x, top.y * height if r else top.y, top.z + way.y)
			# It starts behind the terraces and behind the forest, not on top of them.
			var close := Vector2(at.x, at.z).distance_to(Vector2(20, -70))
			at.y = lerpf(-60.0, at.y, smoothstep(230.0, 400.0, close))
			row.append(at)
		rows.append(row)
	for r in rings:
		for i in around:
			var j := (i + 1) % around
			var a := rows[r][i]
			var b := rows[r][j]
			var c := rows[r + 1][j]
			var d := rows[r + 1][i]
			if (i + r) % 2:
				_slab(a, b, c, top)
				_slab(a, c, d, top)
			else:
				_slab(a, b, d, top)
				_slab(b, c, d, top)


func _slab(a: Vector3, b: Vector3, c: Vector3, top: Vector3) -> void:
	var across := (b - a).cross(c - a)
	if across.length() < 0.1:
		return
	var steep := absf(across.normalized().y)
	var middle := (a + b + c) / 3.0
	var snow := middle.y + (steep - 0.6) * 330.0 + BasinPlan.noise(middle.x * 0.6, middle.z * 0.6) * 110.0
	var color := ROCK.lightened(_rng.randf_range(-0.05, 0.07))
	if snow > 190.0:
		color = SNOW
	elif middle.y < 95.0:
		color = WOODS.lightened(_rng.randf_range(0.0, 0.06))
	_builder.top_color = color
	_builder.side_color = color
	_builder.tri(a, b, c, (middle - top) * Vector3(1, 0, 1) + Vector3.UP * 200.0)


## Ranges all the way round the lake, lower to the south, where the light comes from.
func _ridges(far: float, high: float, step: float) -> void:
	var count := roundi(TAU / (step * 0.12))
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in count:
		var angle := TAU * i / count
		var south := maxf(sin(angle) * 0.8 - cos(angle) * 0.6, 0.0)
		var tall := high * (0.45 + 0.75 * absf(BasinPlan.noise(cos(angle) * 160.0 + far, sin(angle) * 160.0)) * 2.0) * (1.0 - south * 0.55) * (1.25 if i % 2 else 0.8) * _rng.randf_range(0.85, 1.15)
		var way := Vector3(cos(angle), 0, sin(angle))
		rows[0].append(way * (far + tall * 1.3) + Vector3.UP * tall)
		rows[1].append(way * (far + tall * 0.55) * _rng.randf_range(0.97, 1.03) + Vector3.UP * tall * _rng.randf_range(0.35, 0.6))
		rows[2].append(way * far * _rng.randf_range(0.93, 1.0) + Vector3.DOWN * 5.0)
	for r in 2:
		for i in count:
			var j := (i + 1) % count
			for corners: Array in [[rows[r][i], rows[r][j], rows[r + 1][i]], [rows[r][j], rows[r + 1][j], rows[r + 1][i]]]:
				var middle: Vector3 = (corners[0] + corners[1] + corners[2]) / 3.0
				var color := SNOW if middle.y > high * 0.62 else ROCK.lerp(WOODS, 0.6 * float(r))
				_builder.top_color = color
				_builder.side_color = color
				_builder.tri(corners[0], corners[1], corners[2], -middle * Vector3(1, 0, 1) + Vector3.UP * 100.0)


func _show(what: FacetBuilder, haze_from: float, haze_to: float, mist_top: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = what.to_mesh()
	part.material_override = _paint(haze_from, haze_to, mist_top)
	_far(part)
	add_child(part)


func _paint(haze_from: float, haze_to: float, mist_top: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/basin_far.gdshader")
	paint.set_shader_parameter(&"haze_from", haze_from)
	paint.set_shader_parameter(&"haze_to", haze_to)
	paint.set_shader_parameter(&"mist_top", mist_top)
	return paint


func _far(part: GeometryInstance3D) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta(&"no_look", true)


## Flat underneath and lumpy on top. They hang below the summit and drift along.
func _make_clouds() -> void:
	add_child(_clouds)
	var paint := _paint(500.0, 5200.0, -100.0)
	paint.set_shader_parameter(&"shade", Color(0.78, 0.80, 0.90))
	paint.set_shader_parameter(&"sun_light", Color(0.42, 0.34, 0.24))
	for i in 14:
		var puff := FacetBuilder.new(50 + i)
		puff.top_color = Color.WHITE
		puff.side_color = Color.WHITE
		var long := _rng.randf_range(70, 170)
		for k in 6:
			var share := k / 5.0 - 0.5
			var size := long * 0.34 * (1.1 - absf(share) * 1.5) * _rng.randf_range(0.8, 1.2)
			_puff(puff, Vector3(share * long, 0, _rng.randf_range(-0.12, 0.12) * long), Vector3(size, size * 0.5, size * 0.7))
		var part := MeshInstance3D.new()
		part.mesh = puff.to_mesh()
		part.material_override = paint
		_far(part)
		var angle := TAU * i / 14.0 + _rng.randf_range(-0.2, 0.2)
		part.position = Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(620, 1500) + Vector3.UP * _rng.randf_range(210, 420)
		part.rotation.y = -angle + PI / 2.0
		_clouds.add_child(part)


func _puff(into: FacetBuilder, at: Vector3, size: Vector3) -> void:
	var rings: Array[PackedVector3Array] = []
	for level: Array in [[-0.12, 0.9], [0.25, 1.0], [0.72, 0.66]]:
		var ring := PackedVector3Array()
		for i in 7:
			ring.append(at + (Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0) * level[1] * _rng.randf_range(0.88, 1.12) + Vector3.UP * level[0]) * size)
		rings.append(ring)
	for i in 7:
		var j := (i + 1) % 7
		for k in 2:
			into.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], (rings[k][i] - at) + Vector3.UP * size.y * k)
		into.tri(rings[2][i], rings[2][j], at + Vector3.UP * size.y, Vector3.UP)
		into.tri(rings[0][i], rings[0][j], at + Vector3.DOWN * size.y * 0.12, Vector3.DOWN)


## The rock behind a point, as seen from the basin.
func _on_slope(seen: Vector3) -> Vector3:
	var hit := _slope.intersect_ray(LOOK_FROM, (seen - LOOK_FROM).normalized())
	return hit.position if not hit.is_empty() else seen


## Tall as a cathedral, and still only a speck from down here.
func _make_gate() -> void:
	var stone := FacetBuilder.new(4)
	stone.top_color = Color(0.62, 0.6, 0.62)
	stone.side_color = Color(0.30, 0.30, 0.36)
	var at := _on_slope(GATE_SEEN)
	_facing = Basis.looking_at((at - LOOK_FROM) * Vector3(1, 0, 1), Vector3.UP)
	for piece: Array in [[Vector3(-15, 14, 0), Vector3(9, 44, 46)], [Vector3(15, 14, 0), Vector3(9, 44, 46)], [Vector3(0, 40, 0), Vector3(46, 9, 50)], [Vector3(0, 48, -2), Vector3(30, 8, 44)],
			# The steps it stands on, let down into the slope below.
			[Vector3(0, -12, 0), Vector3(54, 10, 58)], [Vector3(0, -42, -12), Vector3(72, 52, 66)], [Vector3(0, -90, -26), Vector3(92, 60, 72)]]:
		stone.box(Transform3D(_facing, at + _facing * piece[0]), piece[1])
	stone.side_color = Color(0.10, 0.10, 0.15) # And the dark behind the doors.
	stone.top_color = stone.side_color
	stone.box(Transform3D(_facing, at + _facing * Vector3(0, 14, -8)), Vector3(24, 46, 40))
	_show(stone, 200.0, 4200.0, 30.0)
	_lamp(at + _facing * Vector3(0, 13, 13.5), Vector3(20, 42, 2), Color(1.0, 0.62, 0.25))
	# From above the lift up to the gate, back and forth.
	var from := Vector3(300, 172, -150)
	const MANY := 44
	for i in MANY:
		var share := i / float(MANY)
		var seen := from.lerp(GATE_SEEN, share) + _facing.x * sin(share * 15.0) * 74.0 * (1.0 - share * 0.75)
		var spot := _on_slope(seen)
		_lamp(spot + (LOOK_FROM - spot).normalized() * 6.0 + Vector3.UP * 5.0, Vector3.ONE * spot.distance_to(LOOK_FROM) * 0.0065, Color(1.0, 0.72, 0.32))
	for lamp in _lamps:
		lamp.visible = false


func _lamp(at: Vector3, size: Vector3, color: Color) -> void:
	var lamp := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	lamp.mesh = cube
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	paint.disable_fog = true
	lamp.material_override = paint
	_far(lamp)
	add_child(lamp)
	lamp.global_transform = Transform3D(_facing, at)
	_lamps.append(lamp)


## One after the other from the bottom up, and at last the gate.
func light_up() -> void:
	var order := _lamps.slice(1) + [_lamps[0]]
	for i in order.size():
		get_tree().create_timer(0.5 + i * 0.17, false).timeout.connect(order[i].show)


func _process(delta: float) -> void:
	_clouds.rotation.y += delta * 0.0012
