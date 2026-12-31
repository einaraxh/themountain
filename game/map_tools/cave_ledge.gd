@tool
class_name CaveLedge
extends Node3D
## A cliff that sticks out of a cave wall, flat on top. This node is the middle of its front edge, and
## its blue arrow (Z) points out over the drop. The back and the sides go into the rock by themselves,
## however round the wall is.
##
## Under the CaveMap it stands alone. Under a CaveTunnel the floor of the tunnel joins it at the back,
## Depth metres or more behind the front edge. Turn it the way the tunnel comes out, whatever lies below.

@export var width := 5.0
## Metres from front to back. Only for the one that joins a tunnel's floor.
@export var depth := 4.0
## How far down the rock goes. Let it go well into what lies below, if there is anything.
@export var height := 5.0
## How far it still sticks out down there, as a share: 0 runs back into the wall, 1 goes straight down,
## and more than 1 spreads out at the foot.
@export_range(0.0, 2.0, 0.05) var foot := 0.1
## How uneven it is, in metres. The top stays flat.
@export_range(0.0, 3.0, 0.05) var roughness := 0.6
@export var chance := 1

## How much wider it gets for every metre inwards, to grow out of the wall.
const SPREAD := 0.3


func is_joined() -> bool:
	return get_parent() is CaveTunnel


func back_edge() -> CaveFloor.Edge:
	var at := on_map()
	return CaveFloor.Edge.new(at.origin - at.basis.z * depth, at.basis.x, width / 2.0)


## Always level.
func on_map() -> Transform3D:
	var at: Transform3D = get_parent().transform * transform if is_joined() else transform
	var way := Vector3(at.basis.z.x, 0.0, at.basis.z.z).normalized()
	return Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), at.origin)


## How far back it goes: at least Depth, and under a tunnel to where that widens (CaveFloor).
var back := 0.0


## The line round its front from left to right, on the map, from the wall and back to it.
func brink(spacing: float) -> PackedVector3Array:
	return _round(_reach_back(null), spacing)


## The way round it, from the back on the left to the back on the right. Level, on the map.
func _round(deep: float, spacing: float) -> PackedVector3Array:
	var at := on_map()
	var half := width / 2.0
	# How far in from the front the corners begin to round off.
	var bend := minf(half * 0.6, 2.4)
	var fine := PackedVector2Array()
	for k in 41:
		var z := lerpf(-deep, -bend, k / 40.0)
		fine.append(Vector2(-half - SPREAD * (-z - bend), z))
	for k in range(1, 40):
		var turned := PI * k / 40.0
		# Flatter than a circle, so that the front stays wide.
		var x := -signf(cos(turned)) * pow(absf(cos(turned)), 0.55)
		fine.append(Vector2(x * half, -bend + bend * pow(sin(turned), 0.55)))
	for k in 41:
		var z := lerpf(-bend, -deep, k / 40.0)
		fine.append(Vector2(half + SPREAD * (-z - bend), z))
	var length := 0.0
	for k in range(1, fine.size()):
		length += fine[k].distance_to(fine[k - 1])
	var many := maxi(roundi(length / spacing), 4)
	var relief := _relief()
	var found := PackedVector3Array()
	var gone := 0.0
	var k := 1
	for i in many + 1:
		var goal := length * i / many
		while k < fine.size() - 1 and gone + fine[k].distance_to(fine[k - 1]) < goal:
			gone += fine[k].distance_to(fine[k - 1])
			k += 1
		var q := fine[k - 1].lerp(fine[k], clampf((goal - gone) / maxf(fine[k].distance_to(fine[k - 1]), 0.001), 0.0, 1.0))
		var p := at * Vector3(q.x, 0.0, q.y)
		if relief and i > 0 and i < many:
			var out := (p - at * Vector3(0, 0, -deep)).normalized()
			p += out * clampf(relief.bulge(p * Vector3(1, 0, 1)), -0.6, 0.5) * 0.6
		found.append(p)
	return found


func _relief() -> CaveShape.Hollow:
	if roughness <= 0.0:
		return null
	var made := CaveShape.Hollow.new()
	made.roughen(roughness, chance, clampf(width / 12.0, 0.45, 1.0))
	return made


var _deep := 4.0

## Metres from the front to where it is in the rock all the way across.
func _reach_back(close: CaveShape) -> float:
	if is_joined():
		return maxf(back, depth)
	if close:
		var at := on_map()
		_deep = 1.5
		for k in 7:
			var x := width * (k / 6.0 - 0.5) * 1.3
			_deep = maxf(_deep, 1.0 + close.into_rock(at * Vector3(x * 0.8, 0, -1.0), -at.basis.z, CaveFloor.margin_in(close), CaveFloor.MOST))
	return _deep


func build(shape: CaveShape, spacing: float) -> CavePart:
	var part := CavePart.new(shape)
	var at := on_map()
	var deep := _reach_back(shape.near(at.origin, width + 12.0 + back))
	var relief := _relief()
	var line := _round(deep, spacing)
	# The top, with its back edge on the same steps as the tunnel's floor.
	var edge := PackedVector2Array()
	for p in line:
		edge.append(Vector2(p.x, p.z))
	var half := width / 2.0 + SPREAD * deep
	for k in range(floori(half / spacing), -ceili(half / spacing), -1):
		var p := at * Vector3(k * spacing, 0, -deep)
		if absf(k * spacing) < half - spacing * 0.3:
			edge.append(Vector2(p.x, p.z))
	part.color = CavePart.FLOOR if is_joined() else CavePart.LEDGE
	CaveFloor.fill(part, edge, at.origin.y, spacing, Vector3.UP)
	part.color = CavePart.ROCK
	var rows := maxi(roundi(height / spacing), 1)
	var before := line
	for row in range(1, rows + 1):
		var t := float(row) / rows
		# It keeps its size a little way down, and then goes in or out.
		var much := lerpf(1.0, foot, smoothstep(0.0, 1.0, t) if foot < 1.0 else t * t)
		var ring := PackedVector3Array()
		for i in line.size():
			var q := at.affine_inverse() * line[i]
			var p := at * Vector3(q.x * lerpf(1.0, much, 0.45), -height * t, -deep + (q.z + deep) * much)
			if relief:
				var out := (line[i] - at * Vector3(0, 0, -deep - 2.0)).normalized()
				p += out * relief.bulge(p) * smoothstep(0.0, 2.0, height * t)
			ring.append(p)
		for i in range(1, ring.size()):
			var out := (before[i] + before[i - 1]) / 2.0 - at * Vector3(0, 0, -deep)
			out.y = 0.0
			part.quad(before[i - 1], before[i], ring[i], ring[i - 1], out)
		before = ring
	# Closed below, for where it ends in the open.
	var centre := Vector3.ZERO
	for p in before:
		centre += p / before.size()
	for i in range(1, before.size()):
		part.tri(before[i - 1], before[i], centre, Vector3.DOWN)
	part.round_off(relief)
	return part


func state() -> Array:
	return [transform, width, depth, height, foot, roughness, chance]
