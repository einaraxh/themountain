extends RefCounted
## Rough lumps and bars with their light painted on: pale above, dark below, and every face a
## shade of its own. For boars, apple trees and food. No class_name: use preload.

var _tool := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()


func _init(seed_number := 1) -> void:
	_rng.seed = seed_number
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## A ball pulled out to `size` (half its width, height and length). `rough` moves its corners.
func lump(at: Transform3D, size: Vector3, color: Color, rough := 0.0, sides := 8, rows := 5) -> void:
	var grid: Array[PackedVector3Array] = []
	for row in rows + 1:
		var up := PI * row / rows
		var ring := PackedVector3Array()
		for side in sides:
			var a := TAU * (side + 0.5 * (row % 2)) / sides
			var p := Vector3(cos(a) * sin(up), cos(up), sin(a) * sin(up))
			ring.append(at * (p * size * (1.0 + _rng.randf_range(-rough, rough))))
		if row == 0 or row == rows:
			for side in sides:
				ring[side] = ring[0]
		grid.append(ring)
	for row in rows:
		for side in sides:
			var next := (side + 1) % sides
			var a := grid[row][side]
			var b := grid[row][next]
			var c := grid[row + 1][side]
			var d := grid[row + 1][next]
			if row % 2 == 0:
				_face(a, b, c, at.origin, color)
				_face(b, d, c, at.origin, color)
			else:
				_face(a, b, d, at.origin, color)
				_face(a, d, c, at.origin, color)


## A bar from one place to another, as thick at each end as you say.
func bar(from: Vector3, to: Vector3, thick: float, thin: float, color: Color, sides := 6) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var over := side.cross(along)
	for i in sides:
		var a := side * cos(TAU * i / sides) + over * sin(TAU * i / sides)
		var b := side * cos(TAU * (i + 1) / sides) + over * sin(TAU * (i + 1) / sides)
		var middle := (from + to) / 2.0
		_face(from + a * thick, from + b * thick, to + b * thin, middle, color)
		_face(from + a * thick, to + b * thin, to + a * thin, middle, color)
		_face(from + a * thick, from + b * thick, from, middle, color)
		_face(to + a * thin, to + b * thin, to, middle, color)


func _face(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	var out := (c - a).cross(b - a)
	if out.length_squared() < 1e-12:
		return
	out = out.normalized()
	if out.dot((a + b + c) / 3.0 - inside) < 0.0:
		out = -out
		var swap := b
		b = c
		c = swap
	var light := 0.78 + 0.24 * out.y + 0.06 * out.x + _rng.randf_range(-0.03, 0.03)
	for p: Vector3 in [a, b, c]:
		_tool.set_color(Color(color.r * light, color.g * light, color.b * light))
		_tool.set_normal(out)
		_tool.add_vertex(p)


func add_to(parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	var part := MeshInstance3D.new()
	part.mesh = _tool.commit()
	part.material_override = paint
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
