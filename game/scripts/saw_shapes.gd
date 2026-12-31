@tool
class_name SawShapes
extends RefCounted
## The basic shapes the saw machine is made of: boxes, rods, wheels with teeth, and wood
## that is being carved. Plain matte colours, no textures.

const TIMBER := Color(0.50, 0.35, 0.23)
const PLANK := Color(0.63, 0.47, 0.31)
const BARK := Color(0.36, 0.25, 0.18)
const PALE := Color(0.85, 0.68, 0.43)
const HEART := Color(0.70, 0.50, 0.29)
const IRON := Color(0.33, 0.35, 0.40)
const STEEL := Color(0.70, 0.73, 0.77)
const BRASS := Color(0.76, 0.56, 0.24)
const RED := Color(0.75, 0.24, 0.16)
const LEATHER := Color(0.27, 0.19, 0.15)

## Which way the axle of something round points: it is made standing along Y.
const ALONG_Y := Basis.IDENTITY
const ALONG_X := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
const ALONG_Z := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))

## How many corners a carved piece has around it.
const AROUND := 120
## How long each stump is that a log is cut into.
const STUMP := 1.0

## The logs that come down the stream. More stumps mean more sawing, and more spares after.
const LOGS: Array[Dictionary] = [
	{"title": "Thin log", "about": "Two stumps, quick to work", "radius": 0.72, "stumps": 2},
	{"title": "Middling log", "about": "Three stumps", "radius": 0.77, "stumps": 3},
	{"title": "Thick log", "about": "Four stumps, slow and heavy", "radius": 0.84, "stumps": 4},
]

## What the machine can make. `teeth` is 0 for a smooth rim; `tip` and `root` are how far out
## the teeth and the gaps between them are, `inner` where the hole inside the rim begins.
## `rim` and `core` are for the lathe: half the width of the rim, and how far in the wood on
## both sides of it is shaved.
const GOODS: Array[Dictionary] = [
	{"title": "cog", "about": "Ten teeth and a wide hub, for a lift that has lost one.", "teeth": 10, "tip": 0.68, "root": 0.54, "inner": 0.40, "spokes": 3, "thick": 0.24, "hub": 0.19, "rim": 0.12, "core": 0.34},
	{"title": "wheel", "about": "Round, with six thin spokes. It rolls, which is all it promises.", "teeth": 0, "tip": 0.66, "root": 0.66, "inner": 0.53, "spokes": 3, "thick": 0.18, "hub": 0.14, "rim": 0.09, "core": 0.26},
]

static var _paints := {}


static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var matte := StandardMaterial3D.new()
		matte.albedo_color = color
		matte.roughness = 1.0
		matte.metallic_specular = 0.0
		_paints[color] = matte
	return _paints[color]


static func part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, turn := Basis.IDENTITY) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.mesh = mesh
	one.material_override = paint(color)
	one.transform = Transform3D(turn, at)
	# Keeps its own colours in every graphics style.
	one.set_meta(&"no_look", true)
	parent.add_child(one)
	return one


static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, at, color, turn)


static func round_bar(parent: Node3D, at: Vector3, radius: float, long: float, color: Color, axle := ALONG_Y, sides := 12) -> MeshInstance3D:
	var outline := PackedFloat32Array()
	outline.resize(sides)
	outline.fill(radius)
	return part(parent, ring(outline, 0.0, long), at, color, axle)


## A bar from one place to another.
static func rod(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var bar := round_bar(parent, Vector3.ZERO, radius, 1.0, color, ALONG_Y, 8)
	span(bar, from, to)
	return bar


## Lays a rod between two places, so that belts and cables can follow what they hold.
static func span(bar: Node3D, from: Vector3, to: Vector3) -> void:
	var way := to - from
	var long := maxf(way.length(), 0.001)
	var up := way / long
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	bar.transform = Transform3D(Basis(side, up * long, side.cross(up)), (from + to) / 2.0)


## A wheel on an axle. Returns the part that turns: turn it about its own Y.
static func gear(parent: Node3D, at: Vector3, radius: float, teeth: int, thick: float, color: Color, axle: Basis) -> Node3D:
	var stand := Node3D.new()
	stand.transform = Transform3D(axle, at)
	parent.add_child(stand)
	var turning := Node3D.new()
	stand.add_child(turning)
	var outline := toothed(teeth, radius + 0.07, radius - 0.07) if teeth else toothed(0, radius, radius)
	var inner := radius * 0.72 if radius > 0.5 else 0.0
	part(turning, ring(outline, inner, thick), Vector3.ZERO, color)
	if inner > 0.0:
		for i in 3:
			box(turning, Vector3.ZERO, Vector3(radius * 1.6, thick * 0.7, radius * 0.17), color.darkened(0.2), Basis(Vector3.UP, PI * i / 3.0))
		round_bar(turning, Vector3.ZERO, radius * 0.2, thick * 1.5, IRON)
	else:
		# Something to see it turn by.
		box(turning, Vector3.ZERO, Vector3(radius * 1.5, thick * 1.12, radius * 0.25), color.darkened(0.3))
	return turning


## How far out the rim is, all the way round. The teeth are a little narrower at the tip.
static func toothed(teeth: int, tip: float, root: float) -> PackedFloat32Array:
	var outline := PackedFloat32Array()
	for i in AROUND:
		var place := fposmod(float(i) / AROUND * maxi(teeth, 1), 1.0)
		var off := absf(place - 0.5) * 2.0
		outline.append(root if teeth == 0 else lerpf(tip, root, smoothstep(0.38, 0.62, off)))
	return outline


## A flat round piece with any outline and a round hole, if `inner` is above 0.
static func ring(outline: PackedFloat32Array, inner: float, high: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	_sides(tool, outline, high, 1.0)
	_ends(tool, outline, inner, high)
	if inner > 0.0:
		var hole := PackedFloat32Array()
		hole.resize(outline.size())
		hole.fill(inner)
		_sides(tool, hole, high, -1.0)
	tool.generate_normals()
	return tool.commit()


static func _corner(outline: PackedFloat32Array, i: int, y: float) -> Vector3:
	var turn := TAU * i / outline.size()
	var out := outline[i % outline.size()]
	return Vector3(cos(turn) * out, y, sin(turn) * out)


static func _sides(tool: SurfaceTool, outline: PackedFloat32Array, high: float, way: float) -> void:
	for i in outline.size():
		var a := _corner(outline, i, -high / 2.0)
		var b := _corner(outline, i + 1, -high / 2.0)
		var up := Vector3.UP * high
		for corner: Vector3 in ([a, b, b + up, a, b + up, a + up] if way > 0.0 else [a, b + up, b, a, a + up, b + up]):
			tool.add_vertex(corner)


static func _ends(tool: SurfaceTool, outline: PackedFloat32Array, inner: float, high: float) -> void:
	for end: float in [1.0, -1.0]:
		var y := end * high / 2.0
		for i in outline.size():
			var a := _corner(outline, i, y)
			var b := _corner(outline, i + 1, y)
			var c := Vector3(b.x, 0, b.z).normalized() * inner + Vector3.UP * y
			var d := Vector3(a.x, 0, a.z).normalized() * inner + Vector3.UP * y
			var four := [a, b, c, a, c, d] if inner > 0.0 else [a, b, c]
			if end < 0.0:
				four.reverse()
			for corner: Vector3 in four:
				tool.add_vertex(corner)


## One stump with bark on, its grain along Y. How thick it is stays with it as "radius".
static func stump(radius: float) -> Node3D:
	var whole := Node3D.new()
	whole.set_meta(&"radius", radius)
	round_bar(whole, Vector3.ZERO, radius, STUMP, BARK, ALONG_Y, 14)
	for end: float in [-0.5, 0.5]:
		round_bar(whole, Vector3.UP * end * STUMP, radius - 0.06, 0.012, PALE, ALONG_Y, 14)
		round_bar(whole, Vector3.UP * end * STUMP, radius * 0.45, 0.02, HEART, ALONG_Y, 14)
	return whole


## The finished thing, lying flat with its axle along Y.
static func finished(parent: Node3D, goods: Dictionary) -> void:
	var thick: float = goods.thick
	part(parent, ring(toothed(goods.teeth, goods.tip, goods.root), goods.inner, thick), Vector3.ZERO, PALE)
	for i: int in goods.spokes:
		box(parent, Vector3.ZERO, Vector3(goods.inner * 2.04, thick * 0.75, 0.15 if goods.teeth else 0.09), HEART, Basis(Vector3.UP, PI * i / goods.spokes))
	round_bar(parent, Vector3.ZERO, goods.hub, thick * 1.25, IRON)
