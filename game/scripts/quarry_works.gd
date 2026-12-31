extends RefCounted
## The same shapes as HookWorks, finished: painted timber, iron, rope and cut stone (TileBuilder), and
## falls that bulge. The scripts of the quarry build all their machines with these. Red and blue only
## show as paint on wood that is otherwise bare.

const HookWorksIron := Color(0.33, 0.33, 0.36)


static func builder(color: Color, seed_ := 0) -> TileBuilder:
	var b := TileBuilder.new(seed_ if seed_ else randi() % 9999 + 1)
	b.solid_faces = false
	coat(b, color)
	return b


## The materials for the colours that the quarry's scripts know.
static func coat(b: TileBuilder, color: Color) -> void:
	if color.get_luminance() > 0.8:
		b.use(TilePaint.SILVER, Color(1.7, 1.68, 1.6))
	elif color.b > color.r * 1.5:
		b.use(TilePaint.SILVER, Color(0.28, 0.72, 2.0) * (color.get_luminance() / 0.43))
	elif color.r > color.g * 2.2 and color.r > 0.5:
		b.use(TilePaint.SILVER, Color(1.5, 0.42, 0.3) * (color.get_luminance() / 0.35))
	elif color.s < 0.14:
		b.paint(ConceptWorks.STONE if color.get_luminance() > 0.38 else ConceptWorks.IRON)
	else:
		b.paint(ConceptWorks.FRESH if color.get_luminance() > 0.44 else ConceptWorks.TIMBER)


static func water() -> ShaderMaterial:
	var paint := TilePaint.water()
	paint.set_shader_parameter(&"own_light", 1.0)
	return paint


static func show(parent: Node3D, b: TileBuilder, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = b.to_mesh()
	part.material_override = TilePaint.surface()
	part.position = at
	part.set_meta(&"no_look", true)
	parent.add_child(part)
	return part


## Anything built with ConceptWorks or a TileBuilder: `build` gets the ConceptWorks. Solid if asked.
static func built(parent: Node3D, at: Transform3D, build: Callable, is_solid := false, seed_ := 3) -> Node3D:
	var holder: Node3D = StaticBody3D.new() if is_solid else Node3D.new()
	holder.transform = at
	if is_solid:
		holder.add_to_group(&"no_climb")
	TileKit.piece(build, holder, seed_)
	for part in holder.get_children():
		part.set_meta(&"no_look", true)
	parent.add_child(holder)
	return holder


static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var b := builder(color)
	b.box(Transform3D.IDENTITY, size)
	return show(parent, b, at)


static func drum(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, sides := 12) -> MeshInstance3D:
	var b := builder(color)
	var section := PackedVector2Array()
	for i in sides:
		section.append(Vector2.from_angle(TAU * i / sides) * radius)
	b.bar(Vector3.DOWN * height / 2.0, Vector3.UP * height / 2.0, section)
	return show(parent, b, at)


## Its mesh is as long as it is, so the grain is never pulled out.
static func beam(parent: Node3D, from: Vector3, to: Vector3, thick: float, color: Color) -> MeshInstance3D:
	var b := builder(color)
	b.box(Transform3D.IDENTITY, Vector3(thick, thick, from.distance_to(to)))
	var part := show(parent, b)
	var way := (to - from).normalized()
	part.transform = Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.95 else Vector3.UP), (from + to) / 2.0)
	return part


## Eight-sided, of iron or rope, for stretch().
static func cable(parent: Node3D, color := ConceptWorks.IRON) -> MeshInstance3D:
	var b := builder(color)
	b.paint(color)
	var section := PackedVector2Array()
	for i in 6:
		section.append(Vector2.from_angle(TAU * i / 6.0) * 0.5)
	b.bar(Vector3.BACK * 0.5, Vector3.FORWARD * 0.5, section)
	return show(parent, b)


static func stretch(part: MeshInstance3D, from: Vector3, to: Vector3, thick: float) -> void:
	HookWorks.stretch(part, from, to, thick)


## A water wheel, lying down (its axle is Y): two rims with spokes, paddles between them, and the
## clan's paint on every other paddle, on a band round the rims and on the hub.
static func wheel(parent: Node3D, radius: float, wide: float, accent: Color, paddles := 12) -> MeshInstance3D:
	var b := TileBuilder.new(7)
	b.solid_faces = false
	b.frame = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		b.paint(ConceptWorks.TIMBER)
		b.wheel(Transform3D(Basis.IDENTITY, Vector3(side * wide * 0.36, 0, 0)), radius * 0.86, wide * 0.13, radius * 0.13, 12, 4)
		if accent.a > 0.0:
			coat(b, accent)
			b.wheel(Transform3D(Basis.IDENTITY, Vector3(side * wide * 0.46, 0, 0)), radius * 0.82, wide * 0.09, radius * 0.055, 12, 0)
	for i in paddles:
		if accent.a > 0.0 and i % 3 == 0:
			coat(b, accent)
		else:
			b.paint(ConceptWorks.GRAY_WOOD)
		var turned := Transform3D(Basis(Vector3.RIGHT, TAU * (i + 0.5) / paddles), Vector3.ZERO)
		b.box(turned * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3.UP * radius * 0.83), Vector3(wide * 0.98, radius * 0.34, 0.09))
	var hub := func(half: float, thick: float) -> void:
		var section := PackedVector2Array()
		for i in 8:
			section.append(Vector2.from_angle(TAU * i / 8.0) * thick)
		b.bar(Vector3(-half, 0, 0), Vector3(half, 0, 0), section)
	b.paint(ConceptWorks.IRON)
	hub.call(wide * 0.62, radius * 0.17)
	b.paint(ConceptWorks.BARK)
	hub.call(wide * 0.85, radius * 0.09)
	return show(parent, b)


static func cog(parent: Node3D, radius: float, thick: float, color: Color, _teeth := 12) -> void:
	wheel(parent, radius * 1.1, thick * 1.3, color)


static func solid(parent: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	HookWorks.solid(parent, at, size)


static func block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.add_to_group(&"no_climb")
	solid(body, Vector3.ZERO, size)
	box(body, Vector3.ZERO, size, color)
	parent.add_child(body)
	return body


## Boards on two beams, with an edge in `color`. Its top is at the body's own height.
static func deck(parent: Node3D, at: Vector3, size: Vector2, color: Color) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.position = at
	body.add_to_group(&"no_climb")
	solid(body, Vector3.DOWN * 0.3, Vector3(size.x, 0.6, size.y))
	var b := builder(ConceptWorks.GRAY_WOOD, 5)
	b.paint(ConceptWorks.GRAY_WOOD)
	var boards := roundi(size.x / 0.55)
	var wide := size.x / boards
	for i in boards:
		b.box(Transform3D(Basis.IDENTITY, Vector3((i + 0.5) * wide - size.x / 2.0, -0.07 - 0.02 * (i * 7 % 3), 0)), Vector3(wide - 0.05, 0.14, size.y - 0.3))
	b.paint(ConceptWorks.TIMBER)
	for z: float in [-0.3, 0.3]:
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.36, z * size.y)), Vector3(size.x - 0.2, 0.36, 0.34))
	coat(b, color)
	for side: float in [-1.0, 1.0]:
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.17, side * (size.y / 2.0 - 0.09))), Vector3(size.x, 0.4, 0.18))
	b.paint(ConceptWorks.IRON)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(x * (size.x / 2.0 - 0.2), -0.16, z * (size.y / 2.0 - 0.1))), Vector3(0.44, 0.46, 0.26))
	show(body, b)
	parent.add_child(body)
	return body


## Falling water that bulges out towards `out`, in two sheets, and starts in the direction it came.
static func fall(parent: Node3D, from: Vector3, to: Vector3, width: float, out := Vector3.BACK) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (to - from).cross(out).normalized()
	const ACROSS := 6
	const DOWN := 10
	for sheet in 2:
		var wide: float = width * [1.0, 0.62][sheet]
		var place := func(i: int, j: int) -> Vector3:
			var t := float(j) / DOWN
			var x := float(i) / ACROSS * 2.0 - 1.0
			var spot := Vector3(lerpf(from.x, to.x, sqrt(t)), lerpf(from.y, to.y, t), lerpf(from.z, to.z, sqrt(t)))
			return spot + side * x * wide * (0.5 + 0.09 * t) + out * ((1.0 - x * x) * wide * 0.2 + sheet * 0.16)
		for i in ACROSS:
			for j in DOWN:
				for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var at: Vector3 = place.call(i + k.x, j + k.y)
					tool.set_uv(Vector2(float(i + k.x) / ACROSS * wide + sheet * 3.7, from.distance_to(to) * (j + k.y) / DOWN + sheet * 1.3))
					var rim := absf(float(i + k.x) / ACROSS * 2.0 - 1.0)
					tool.set_color(Color(0.3, 1.0, 0.18 + 0.3 * rim * rim + 0.12 * sheet))
					tool.set_normal(out)
					tool.add_vertex(at)
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = water()
	part.set_meta(&"no_look", true)
	parent.add_child(part)
	return part


## A wooden channel with running water in it, open at the top. Its floor goes from `from` to `to`.
static func flume(parent: Node3D, from: Vector3, to: Vector3, width: float, accent := Color(0, 0, 0, 0), wet := true) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	var way := (to - from).normalized()
	holder.transform = Transform3D(Basis.looking_at(way), from)
	var long := from.distance_to(to)
	var b := builder(ConceptWorks.GRAY_WOOD, 9)
	b.paint(ConceptWorks.GRAY_WOOD)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.07, -long / 2.0)), Vector3(width, 0.14, long))
	for side: float in [-1.0, 1.0]:
		b.paint(ConceptWorks.TIMBER)
		b.box(Transform3D(Basis.IDENTITY, Vector3(side * (width / 2.0 + 0.07), 0.2, -long / 2.0)), Vector3(0.14, 0.7, long))
		if accent.a > 0.0:
			coat(b, accent)
			b.box(Transform3D(Basis.IDENTITY, Vector3(side * (width / 2.0 + 0.07), 0.58, -long / 2.0)), Vector3(0.24, 0.12, long))
	b.paint(ConceptWorks.IRON)
	for i in maxi(roundi(long / 2.0), 1) + 1:
		var z := -clampf(i * 2.0, 0.2, long - 0.2)
		for side: float in [-1.0, 1.0]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(side * (width / 2.0 + 0.16), 0.18, z)), Vector3(0.06, 0.8, 0.2))
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.19, z)), Vector3(width + 0.36, 0.1, 0.2))
	show(holder, b)
	if wet:
		run(holder, Vector3(0, 0.28, 0), Vector3(0, 0.28, -long), width)
	return holder


## A flat sheet of water that runs from one place to another.
static func run(parent: Node3D, from: Vector3, to: Vector3, width: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (to - from).cross(Vector3.UP).normalized() * width / 2.0
	var long := from.distance_to(to)
	for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
		tool.set_uv(Vector2((k.x + 1.0) * width / 2.0, k.y * long))
		tool.set_color(Color(0.25, 0.8, 0.12))
		tool.set_normal(Vector3.UP)
		tool.add_vertex(from.lerp(to, k.y) + side * k.x)
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = water()
	part.set_meta(&"no_look", true)
	parent.add_child(part)
	return part


## Still water, `size` metres wide and long, that knows how deep it is.
static func pool(size: Vector2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		tool.set_uv(k * size / 2.0)
		tool.set_color(Color(0, 0, 0))
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(k.x * size.x / 2.0, 0, k.y * size.y / 2.0))
	return tool.commit()


## An iron axle with painted collars where it turns a corner.
static func shaft(parent: Node3D, places: Array[Vector3], accent: Color) -> void:
	for i in range(1, places.size()):
		beam(parent, places[i - 1], places[i], 0.22, HookWorksIron)
	for spot in places:
		box(parent, spot, Vector3.ONE * 0.5, accent)


## The mouth of an old drain: cut stones round a dark hole. It looks along Z.
static func drain(parent: Node3D, at: Transform3D) -> void:
	built(parent, at, func(works: ConceptWorks) -> void:
		works.b.solid_faces = false
		works.b.paint(ConceptWorks.DARK)
		works.b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -0.9)), Vector3(2.7, 2.2, 1.0))
		works.b.paint(ConceptWorks.STONE, ConceptWorks.STONE_TOP)
		works.pillar(Vector3(-1.75, -0.5, 0), 0.95, 1.7, 2.3, 0.15)
		works.pillar(Vector3(1.75, -0.5, 0), 0.95, 1.7, 2.3, -0.15)
		works.lintel(Vector3(0, 2.2, 0.05), 5.0, 0.95, 1.9)
		works.b.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.75, 0)), Vector3(4.4, 0.6, 1.7)))


## A round board to shoot at, painted, with a wooden rim. It looks along Z.
static func target(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.basis = Basis(Vector3.RIGHT, PI / 2.0)
	parent.add_child(holder)
	drum(holder, Vector3(0, -0.06, 0), radius, 0.2, ConceptWorks.TIMBER, 12)
	for ring in 2:
		var b := TileBuilder.new(4)
		b.solid_faces = false
		b.use(TilePaint.STEEL, [[Color(0.35, 0.75, 1.6), Color(1.9, 0.42, 0.3), Color(1.75, 1.7, 1.55)][0 if color.b > color.r * 1.5 else 1 if color.r > color.g * 2.0 else 2], Color(1.75, 1.7, 1.55) if color.get_luminance() < 0.8 else Color(0.35, 0.35, 0.36)][ring])
		var section := PackedVector2Array()
		for i in 12:
			section.append(Vector2.from_angle(TAU * i / 12.0) * radius * [0.84, 0.28][ring])
		b.bar(Vector3.ZERO, Vector3.UP * (0.12 + 0.05 * ring), section)
		show(holder, b)
