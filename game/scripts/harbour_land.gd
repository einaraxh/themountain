class_name HarbourLand
extends Node3D
## Everything that stands still in the cloud harbour: a deep basin in the mountain with
## the sea gate at its north end (-Z), the quay in the south, the tower, the middle rock,
## the bridge and the town at the bottom. Heights are in metres from the high tide.
##
## The barge does not touch the rock itself. It steers clear of the outlines in `solids`,
## which are laid down here together with the rock they stand for.

## The tides: what the clouds stand at with none, one and two horns sounding.
const TIDES: Array[float] = [0.0, -12.0, -24.0]
const GATE_Z := -118.0
const GATE_HALF := 14.0
const DEEP := -62.0
## How far the top course of a quay sticks out.
const KERB := 0.18
const STONE := Color(0.43, 0.46, 0.55)
const STONE_LIGHT := Color(0.52, 0.55, 0.63)
const ROOF := Color(0.27, 0.33, 0.42)
const SNOW := Color(0.88, 0.91, 0.98)
const BRONZE := Color(0.47, 0.43, 0.30)
const VERDIGRIS := Color(0.25, 0.46, 0.42)

## The inside of the basin, clockwise from the west side of the gate.
const OUTLINE: Array[Vector2] = [
	Vector2(-16, -118), Vector2(-33, -117), Vector2(-46, -106), Vector2(-49, -80), Vector2(-48, -50), Vector2(-52, -20),
	Vector2(-47, 15), Vector2(-49, 45), Vector2(-48, 75), Vector2(-40, 97), Vector2(-14, 106), Vector2(16, 106),
	Vector2(38, 96), Vector2(50, 70), Vector2(46, 40), Vector2(54, 10), Vector2(48, -25), Vector2(53, -55),
	Vector2(49, -88), Vector2(36, -112), Vector2(16, -118)]
const ROWS: Array[float] = [-62, -48, -38, -30.5, -25, -20, -15.5, -11, -7, -3, 0.5, 4, 8, 12.5, 17, 22, 28, 34]

## Each: at which tide, where the barge lies, and which way its bow points, in degrees from
## north (-Z) towards west. `side` is where the quay is: 1 to the right of the bow.
const BERTHS: Array[Dictionary] = [
	{"dock": "harbour", "tide": 0, "at": Vector2(-4, 81.2), "turn": 90.0},
	{"dock": "harbour", "tide": 1, "at": Vector2(-31.2, 78), "turn": 0.0},
	{"dock": "harbour", "tide": 2, "at": Vector2(-33.2, 45), "turn": 0.0},
	{"dock": "tower", "tide": 0, "at": Vector2(-19.7, 8), "turn": 0.0},
	{"dock": "rock", "tide": 1, "at": Vector2(14.2, -8), "turn": 0.0},
	{"dock": "rock", "tide": 2, "at": Vector2(14.2, 22), "turn": 0.0},
	{"dock": "town", "tide": 2, "at": Vector2(-31.2, -68), "turn": 0.0},
]

## Outlines the barge keeps clear of. Each: rect (or centre and radius), from, to.
var solids: Array[Dictionary] = []
var basin := PackedVector2Array()
## Places to be put back at, with dry boots.
var refuges: Array[Vector3] = []
var lamps: Array[Vector3] = []

## Small loose things of one plain colour. They share one tint.
var _props := Node3D.new()

var paint := ShaderMaterial.new()
var glow := ShaderMaterial.new()

var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"no_climb")
	_rng.seed = 11
	_noise.seed = 5
	_noise.frequency = 0.05
	paint.shader = preload("res://shaders/harbour_stone.gdshader")
	paint.set_shader_parameter(&"textures", TexturePaint.all())
	glow.shader = preload("res://shaders/harbour_glow.gdshader")
	_props.position = Vector3(-36, -8, -58)
	_props.add_to_group(&"figures")
	add_child(_props)
	_shape_basin()
	_basin()
	_frame()
	for x: float in [-31.0, 31.0]:
		_colossus(x)
	_quay()
	_tower()
	_middle_rock()
	_bridge()
	_town()


func _under(title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.add_to_group(&"no_climb")
	add_child(node)
	return node


func _stone(color := STONE) -> PaintedBuilder:
	var stone := PaintedBuilder.new(_rng.randi() % 1000)
	stone.side_color = color
	stone.top_color = SNOW
	return stone


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


## Solid masonry with upright sides, from the depths up to `top`.
func _masonry(s: PaintedBuilder, rect: Rect2, top: float, from := DEEP) -> void:
	var c := rect.get_center()
	RavineLand.block(s, _at(c.x, from, c.y), rect.size, rect.size, top - from - 0.5)
	# A course of kerb stones that sticks out a little.
	RavineLand.block(s, _at(c.x, top - 0.5, c.y), rect.size + Vector2.ONE * KERB * 2.0, rect.size + Vector2.ONE * KERB * 2.0, 0.5)
	solids.append({"rect": rect, "from": from, "to": top})


# --- The basin ----------------------------------------------------------------------

func _shape_basin() -> void:
	for i in OUTLINE.size() - 1:
		var a := OUTLINE[maxi(i - 1, 0)]
		var b := OUTLINE[i]
		var c := OUTLINE[i + 1]
		var d := OUTLINE[mini(i + 2, OUTLINE.size() - 1)]
		var pieces := maxi(roundi(b.distance_to(c) / 5.0), 1)
		for k in pieces:
			basin.append(b.cubic_interpolate(c, a, d, float(k) / pieces))
	basin.append(OUTLINE[-1])


func _basin() -> void:
	var rock := _stone(Color(0.40, 0.44, 0.55))
	rock.texture_metres = 7.0
	var columns: Array[PackedVector3Array] = []
	var count := basin.size()
	for i in count:
		var here := basin[i]
		var along := (basin[mini(i + 1, count - 1)] - basin[maxi(i - 1, 0)]).normalized()
		var out := Vector2(-along.y, along.x)
		if out.dot(here - Vector2(0, -5)) < 0.0:
			out = -out
		var end := i == 0 or i == count - 1
		if end:
			out = Vector2(0, -1)
		# Buttresses: every few metres the wall steps back or forward from top to bottom.
		var step := 0.0 if end else maxf(_noise.get_noise_2d(i * 23.0, 7.0) * 9.0, 0.0) + _rng.randf_range(0.0, 1.6)
		var column := PackedVector3Array()
		for k in ROWS.size():
			var y := ROWS[k]
			# Never inside the outline, so that the barge can trust it.
			var back := step + (0.0 if end else 0.05 * maxf(y, 0.0) * 1.4 + 1.5 * (k % 2) * (1.0 if y > -28.0 else 0.0) + _rng.randf_range(0.0, 1.2))
			var p := here + out * back
			column.append(Vector3(p.x, y + _rng.randf_range(-1.0, 1.0), p.y))
		# The rim, and the outside of the mountain running down into the clouds.
		var peak := 46.0 + 22.0 * _noise.get_noise_2d(i * 9.0, 40.0) + 16.0 * absf(_noise.get_noise_2d(i * 31.0, 90.0))
		peak += 14.0 * smoothstep(60.0, 105.0, here.y)
		var wide := 8.0 + 8.0 * absf(_noise.get_noise_2d(i * 17.0, 3.0))
		for ring: Array in [[0.55, lerpf(34.0, peak, 0.62)], [1.0, peak], [2.0, peak * 0.8], [3.4, peak * 0.4], [5.2, -2.0], [6.4, -40.0]]:
			var p: Vector2 = here + out * (step + 3.0 + wide * ring[0] * (1.0 if not end else 0.6)) + Vector2(_rng.randf_range(-1.5, 1.5), _rng.randf_range(-1.5, 1.5))
			column.append(Vector3(p.x, ring[1] + _rng.randf_range(-1.5, 1.5), p.y))
		columns.append(column)
	for i in count - 1:
		for k in columns[i].size() - 1:
			var middle := (columns[i][k] + columns[i + 1][k + 1]) / 2.0
			var inward := Vector3(-middle.x, 0, -5.0 - middle.z).normalized()
			var outward := inward + Vector3.UP * 0.6 if k <= ROWS.size() else -inward + Vector3.UP * 0.9
			rock.quad(columns[i][k], columns[i + 1][k], columns[i + 1][k + 1], columns[i][k + 1], outward)
	rock.finish(_under("Basin"), paint)


## The stone round the gate. The doors are in sea_gate.gd.
func _frame() -> void:
	var s := _stone(STONE)
	for x: float in [-1.0, 1.0]:
		RavineLand.block(s, _at(x * 18.0, DEEP, GATE_Z + 1.0), Vector2(8, 10), Vector2(8, 10), 102.0)
		RavineLand.block(s, _at(x * 16.4, DEEP, GATE_Z + 6.5), Vector2(4.8, 3), Vector2(4.0, 2.6), 108.0)
		# Steps outwards, like the inside of a doorway.
		RavineLand.block(s, _at(x * 23.0, DEEP, GATE_Z + 3.5), Vector2(4.6, 7), Vector2(3.8, 6), 114.0)
		for k in 7:
			RavineLand.block(s, _at(x * 16.4, -22.0 + k * 9.0, GATE_Z + 8.1), Vector2(3.0, 0.8), Vector2(2.4, 0.4), 5.6)
	RavineLand.block(s, _at(0, 37, GATE_Z + 1.0), Vector2(46, 11), Vector2(49, 12), 10.0)
	RavineLand.block(s, _at(0, 47, GATE_Z), Vector2(46, 12), Vector2(25, 9), 10.0)
	RavineLand.block(s, _at(0, 57, GATE_Z), Vector2(22, 9), Vector2(3, 3), 13.0)
	# A hammer over the gate, head up.
	RavineLand.block(s, _at(0, 38.5, GATE_Z + 7.2), Vector2(2.4, 1.6), Vector2(2.4, 1.6), 10.0)
	RavineLand.block(s, _at(0, 48.0, GATE_Z + 7.2), Vector2(12, 3), Vector2(11, 2.6), 5.6)
	s.finish(_under("GateFrame"), paint)
	for x: float in [-1.0, 1.0]:
		solids.append({"rect": Rect2(x * 19.0 - 4.0, GATE_Z - 4.0, 8, 14), "from": DEEP, "to": 90.0})
		# The mountain, for whoever comes from outside.
		solids.append({"rect": Rect2(-415.5 if x < 0.0 else 15.5, -160, 400, 44), "from": DEEP, "to": 90.0})
	solids.append({"rect": Rect2(-16, GATE_Z - 2.0, 32, 4), "from": DEEP, "to": 90.0, "gate": true})


## A stone dwarf, 60 metres from its boots in the deep to the top of its helmet, with both
## hands on the shaft of its hammer. At high tide only its head and shoulders stand clear.
func _colossus(x: float) -> void:
	var place := _under("Colossus")
	place.position = Vector3(x, -36.0, -99.0)
	place.rotation.y = -signf(x) * 0.22
	place.scale = Vector3.ONE * 1.72
	var s := _stone(STONE_LIGHT)
	RavineLand.block(s, _at(0, -34, 0), Vector2(17, 14), Vector2(15, 12), 34.0)
	for side: float in [-1.0, 1.0]:
		RavineLand.block(s, _at(side * 3.6, 0, 1.2), Vector2(5.4, 8.4), Vector2(4.6, 6.0), 3.4) # Boots.
		RavineLand.block(s, _at(side * 3.4, 3.2, 0), Vector2(4.6, 5.2), Vector2(5.4, 6.0), 6.0)
		RavineLand.limb(s, Vector3(side * 7.6, 25.5, 0), Vector3(side * 8.0, 18.6, 2.6), 4.6, 3.8)
		RavineLand.limb(s, Vector3(side * 8.0, 19.2, 2.2), Vector3(side * 1.4, 18.2, 7.6), 3.9, 2.9)
		RavineLand.block(s, _at(side * 1.3, 16.6 + side * 0.5, 7.9, 0.0), Vector2(2.6, 3.2), Vector2(2.6, 3.0), 2.9)
		RavineLand.block(s, _at(side * 7.4, 25.0, 0), Vector2(6.4, 6.8), Vector2(3.8, 4.4), 3.4) # Shoulders.
		RavineLand.block(s, _at(side * 7.4, 24.2, 0), Vector2(6.9, 7.3), Vector2(6.9, 7.3), 0.9)
	RavineLand.block(s, _at(0, 8.6, 0), Vector2(13.5, 8.0), Vector2(13.0, 8.4), 3.2)
	RavineLand.block(s, _at(0, 11.4, 0), Vector2(12.4, 8.0), Vector2(15.0, 8.4), 14.4)
	RavineLand.block(s, _at(0, 10.4, 0), Vector2(14.2, 9.0), Vector2(14.2, 9.0), 1.9) # Belt.
	# Head: a big nose under a helmet that hides the eyes.
	RavineLand.block(s, _at(0, 26.0, 0.8), Vector2(7.4, 6.8), Vector2(7.0, 6.4), 5.6)
	RavineLand.block(s, _at(0, 30.6, 0.8), Vector2(8.8, 8.4), Vector2(8.2, 7.8), 1.7)
	RavineLand.block(s, _at(0, 32.2, 0.8), Vector2(7.8, 7.2), Vector2(2.4, 2.4), 5.2)
	RavineLand.block(s, _at(0, 31.2, 4.6), Vector2(1.0, 1.2), Vector2(0.7, 0.7), 5.4) # Ridge.
	RavineLand.block(s, _at(0, 27.6, 4.6), Vector2(2.4, 2.8), Vector2(1.3, 1.2), 3.3)
	for side: float in [-1.0, 1.0]:
		RavineLand.block(s, _at(side * 4.1, 26.4, 1.0), Vector2(1.2, 4.6), Vector2(1.0, 4.2), 4.6) # Cheek plates.
	# The hammer.
	RavineLand.block(s, _at(0, 0, 8.3), Vector2(1.5, 1.5), Vector2(1.5, 1.5), 22.0)
	RavineLand.block(s, _at(0, 0.2, 8.3), Vector2(9.4, 4.4), Vector2(8.8, 4.0), 4.8)
	RavineLand.block(s, _at(0, 21.4, 8.3), Vector2(2.2, 2.2), Vector2(1.2, 1.2), 1.6)
	s.finish(place, paint)
	var beard := _stone(Color(0.60, 0.62, 0.68))
	beard.kind = TexturePaint.WOOD
	RavineLand.block(beard, _at(0, 23.4, 3.6), Vector2(7.6, 3.2), Vector2(7.2, 2.6), 4.6)
	for plait: Array in [[0.0, 12.6, 3.0], [-2.7, 15.6, 2.2], [2.7, 15.6, 2.2]]:
		var y := 24.6
		var k := 0
		while y > plait[1]:
			var w: float = plait[2] * (1.0 - 0.06 * k)
			RavineLand.block(beard, _at(plait[0], y - 1.7, 4.9), Vector2(w * 0.68, 1.4), Vector2(w, 2.1), 1.75)
			y -= 1.7
			k += 1
	for side: float in [-1.0, 1.0]:
		RavineLand.limb(beard, Vector3(side * 0.3, 27.6, 5.0), Vector3(side * 4.4, 25.4, 4.4), 1.7, 0.7)
	var hair := Node3D.new()
	hair.name = "Beard"
	place.add_child(hair)
	beard.finish(hair, paint)
	solids.append({"rect": Rect2(x - 13.5, -118, 27, 34), "from": DEEP, "to": 30.0})


# --- The harbour -----------------------------------------------------------------------

## Steps down along `way`, from the middle of the top step's far edge. The dwarf walks on a
## smooth slope that lies over them.
func _stairs(s: PaintedBuilder, title: String, top: Vector3, way: Vector3, down: float, length: float, width: float) -> void:
	top += way * KERB # From the edge of the kerb, or it would stop him at the last step.
	var steps := roundi(down / 0.5)
	var turn := atan2(way.x, way.z)
	for i in steps:
		var mid := top + way * (length * (i + 0.5) / steps)
		var y := top.y - down * (i + 1.0) / steps
		RavineLand.block(s, Transform3D(Basis(Vector3.UP, turn), Vector3(mid.x, y - 3.0, mid.z)), Vector2(width, length / steps + 0.02),
				Vector2(width, length / steps + 0.02), 3.0)
	# What carries them.
	var side := way.cross(Vector3.UP) * width / 2.0
	var foot := top + way * length + Vector3.DOWN * down
	for d: Vector3 in [side, -side]:
		s.quad(top + d * 0.98 + Vector3.DOWN * 1.0, foot + d * 0.98 + Vector3.DOWN * 1.0,
				Vector3(foot.x, DEEP, foot.z) + d * 0.98, Vector3(top.x, DEEP, top.z) + d * 0.98, d)
	var slope := StaticBody3D.new()
	slope.name = title
	slope.collision_layer = CargoLift.RAIL_LAYER
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	var run := foot - top
	(shape.shape as BoxShape3D).size = Vector3(width, 0.4, run.length() + 0.3)
	slope.add_child(shape)
	add_child(slope)
	var along := run.normalized()
	var across := Vector3.UP.cross(along).normalized()
	var up := along.cross(across)
	slope.global_transform = Transform3D(Basis(across, up, along), (top + foot) / 2.0 - up * 0.17)
	var a := top + side
	var b := foot - side
	solids.append({"rect": Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), (Vector2(a.x, a.z) - Vector2(b.x, b.z)).abs()), "from": DEEP, "to": top.y})


func _quay() -> void:
	var s := _stone(STONE_LIGHT)
	_masonry(s, Rect2(-16, 84, 32, 24), 1.0)
	_stairs(s, "StairsA", Vector3(-16, 1, 88), Vector3.LEFT, 12, 18, 4)
	_masonry(s, Rect2(-46, 72, 12, 20), -11.0)
	_stairs(s, "StairsB", Vector3(-41, -11, 72), Vector3.FORWARD, 12, 18, 4)
	_masonry(s, Rect2(-48, 37, 12, 17), -23.0)
	# The harbour office: nobody has been in for 46 years, but the step is swept.
	_house(s, Vector3(-9.5, 1, 100), 7.0, 6.0, 4.2, PI)
	# Berths for nine more barges, all empty.
	for i in 5:
		var x := -14.0 + i * 6.6
		if absf(x + 4.0) > 3.0:
			RavineLand.block(s, _at(x, 1.0, 84.9), Vector2(0.7, 0.7), Vector2(0.5, 0.5), 1.0)
			RavineLand.block(s, _at(x, 1.9, 84.9), Vector2(1.0, 0.8), Vector2(0.8, 0.6), 0.3)
	for z: float in [74.0, 82.5]:
		RavineLand.block(s, _at(-34.8, -11, z), Vector2(0.7, 0.7), Vector2(0.5, 0.5), 1.0)
	s.finish(_under("Quay"), paint)
	for at: Vector3 in [Vector3(-14.2, 1, 86), Vector3(3.6, 1, 86), Vector3(-36, -11, 90), Vector3(-37.5, -23, 52)]:
		_lamp(at)
	refuges.append_array([Vector3(-4, 1, 88), Vector3(-38, -11, 80), Vector3(-40, -23, 46)])
	_clutter(Vector3(9, 1, 101), 7)


## A tall house by itself, out in the clouds, where the bells and horns were cast.
func _tower() -> void:
	var s := _stone(STONE)
	_masonry(s, Rect2(-31.5, 3.5, 9, 9), 1.0)
	RavineLand.block(s, _at(-27, DEEP, 8), Vector2(12, 12), Vector2(9.6, 9.6), 38.0)
	for level: float in [-20.0, -10.0, -5.0]:
		RavineLand.block(s, _at(-27, level, 8), Vector2(9.7, 9.7), Vector2(9.9, 9.9), 0.6)
	for x: float in [-30.6, -23.4]:
		for z: float in [4.4, 11.6]:
			RavineLand.block(s, _at(x, 1, z), Vector2(0.9, 0.9), Vector2(0.8, 0.8), 4.0)
	_gable(s, Vector3(-27, 5.0, 8), 10.4, 10.4, 5.4, PI / 2.0)
	s.finish(_under("Tower"), paint)
	for y: float in [-17.5, -8.0]:
		for z: float in [5.6, 10.4]:
			_window(Vector3(-22.3, y, z), PI / 2.0, Vector2(0.8, 1.6))
	_lamp(Vector3(-30.2, 1, 5.6))
	refuges.append(Vector3(-25, 1, 9.5))


## A rock with a pier, where the second horn stands.
func _middle_rock() -> void:
	var rock := _stone(FacetBuilder.ROCK)
	var before := PackedVector3Array()
	var rows: Array[float] = [DEEP, -44, -34, -27, -20, -14.5, -11.02]
	var wide: Array[float] = [9.2, 9.6, 8.6, 9.4, 8.4, 9.2, 8.6]
	for k in rows.size():
		var ring := PackedVector3Array()
		for i in 11:
			var angle := TAU * i / 11.0
			var r := wide[k] * _rng.randf_range(0.9, 1.08)
			ring.append(Vector3(31.5 + cos(angle) * r, rows[k], -8 + sin(angle) * r))
		if k > 0:
			for i in 11:
				var j := (i + 1) % 11
				rock.quad(before[i], before[j], ring[j], ring[i], (ring[i] + ring[j]) / 2.0 - Vector3(31.5, rows[k], -8))
		before = ring
	for i in 11:
		rock.tri(before[i], before[(i + 1) % 11], Vector3(31.5, -11.02, -8), Vector3.UP)
	rock.finish(_under("MiddleRock"), paint)
	solids.append({"at": Vector2(31.5, -8), "radius": 9.8, "from": DEEP, "to": -10.0})
	var s := _stone(STONE_LIGHT)
	_masonry(s, Rect2(17, -15, 10, 14), -11.0)
	_stairs(s, "StairsC", Vector3(21, -11, -1), Vector3.BACK, 12, 17, 4)
	_masonry(s, Rect2(17, 16, 10, 13), -23.0)
	for z: float in [-12.5, -3.5]:
		RavineLand.block(s, _at(17.8, -11, z), Vector2(0.7, 0.7), Vector2(0.5, 0.5), 1.0)
	s.finish(_under("Pier"), paint)
	_lamp(Vector3(25.5, -11, -13.6))
	_lamp(Vector3(25.5, -23, 27.6))
	refuges.append_array([Vector3(21, -11, -8), Vector3(21, -23, 22)])


## Three arches from wall to wall. At high tide the barge sails over it, later under it.
func _bridge() -> void:
	var s := _stone(STONE_LIGHT)
	var z := -38.0
	for x: float in [-18.0, 18.0]:
		RavineLand.block(s, _at(x, DEEP, z), Vector2(6.4, 7.4), Vector2(5.0, 6.0), 55.0)
		solids.append({"rect": Rect2(x - 3.2, z - 3.7, 6.4, 7.4), "from": DEEP, "to": -2.0})
	# Each arch is a row of blocks whose underside follows half a circle, more or less.
	for arch: Array in [[-15.6, 15.6], [15.4, 52.0], [-52.0, -15.4]]:
		var from: float = arch[0]
		var to: float = arch[1]
		var pieces := 12
		for i in pieces:
			var a := lerpf(from, to, float(i) / pieces)
			var b := lerpf(from, to, (i + 1.0) / pieces)
			var ends: Array[float] = []
			for x: float in [a, b]:
				var t := (x - from) / (to - from) * 2.0 - 1.0
				ends.append(lerpf(-11.5, -3.6, sqrt(maxf(1.0 - t * t, 0.0))))
			for side: float in [-1.0, 1.0]:
				s.quad(Vector3(a, ends[0], z + side * 2.7), Vector3(b, ends[1], z + side * 2.7), Vector3(b, -2.4, z + side * 2.7), Vector3(a, -2.4, z + side * 2.7), Vector3(0, 0, side))
				s.quad(Vector3(a, -2.4, z + side * 2.7), Vector3(b, -2.4, z + side * 2.7), Vector3(b, -2.0, z + side * 2.3), Vector3(a, -2.0, z + side * 2.3), Vector3(0, 0.5, side))
			s.quad(Vector3(a, ends[0], z - 2.7), Vector3(b, ends[1], z - 2.7), Vector3(b, ends[1], z + 2.7), Vector3(a, ends[0], z + 2.7), Vector3.DOWN)
			s.quad(Vector3(a, -2.2, z - 2.5), Vector3(b, -2.2, z - 2.5), Vector3(b, -2.2, z + 2.5), Vector3(a, -2.2, z + 2.5), Vector3.UP)
	s.finish(_under("Bridge"), paint)
	solids.append({"rect": Rect2(-54, z - 2.9, 108, 5.8), "from": -5.6, "to": -1.8})
	for x: float in [-30.0, -9.0, 9.0, 30.0]:
		_lamp(Vector3(x, -2.1, z - 2.2), 2.0)


# --- The town ---------------------------------------------------------------------------

func _town() -> void:
	var s := _stone(STONE)
	_masonry(s, Rect2(-52, -98, 18, 54), -23.0)
	_masonry(s, Rect2(36, -100, 18, 56), -22.0)
	# West: the street the dwarf walks. Its houses stand against the rock.
	for h: Array in [[-50.5, 7.4, 7.0, 8.0], [-58.5, 6.6, 7.0, 11.0], [-66.5, 7.6, 7.0, 7.0], [-74.0, 6.2, 7.0, 12.5], [-81.5, 7.0, 7.0, 9.0]]:
		_house(s, Vector3(-46.2, -23, h[0]), h[1], h[2], h[3], PI / 2.0)
	# East: seen from across the clouds.
	for h: Array in [[-50.0, 7.0, 7.0, 9.5], [-58.0, 7.8, 7.0, 7.0], [-66.0, 6.4, 7.0, 13.5], [-74.0, 7.6, 7.0, 8.5], [-82.5, 7.0, 8.0, 11.5], [-91.5, 7.8, 7.0, 7.5]]:
		_house(s, Vector3(45.6, -22, h[0]), h[1], h[2], h[3], -PI / 2.0)
	# Roofs of what stands deeper still.
	for h: Array in [[Vector2(12, -66), 7.0, 0.3], [Vector2(-7, -84), 6.0, -0.2], [Vector2(25, 52), 8.0, 0.1]]:
		var at: Vector2 = h[0]
		RavineLand.block(s, _at(at.x, DEEP, at.y, h[2]), Vector2.ONE * h[1], Vector2.ONE * h[1], 37.0)
		_gable(s, Vector3(at.x, -25, at.y), h[1] + 1.2, h[1] + 1.2, 5.0, h[2])
		solids.append({"at": at, "radius": float(h[1]) * 0.72, "from": DEEP, "to": -20.5})
	s.finish(_under("Town"), paint)
	for at: Vector3 in [Vector3(-35, -23, -49), Vector3(-35, -23, -60), Vector3(-35, -23, -76.5), Vector3(37, -22, -55), Vector3(37, -22, -70), Vector3(37, -22, -86)]:
		_lamp(at)
	refuges.append(Vector3(-38, -23, -68))
	_clutter(Vector3(-37.5, -23, -55), 6)
	_boots()


## A house with its front towards `turn` (0 is towards +Z).
func _house(s: PaintedBuilder, at: Vector3, wide: float, deep: float, high: float, turn: float) -> void:
	var here := Transform3D(Basis(Vector3.UP, turn), at)
	RavineLand.block(s, here, Vector2(wide, deep), Vector2(wide * 0.95, deep * 0.95), high)
	RavineLand.block(s, here * _at(0, -0.02, deep / 2.0 + 0.1), Vector2(2.4, 1.2), Vector2(2.2, 1.0), 0.16) # Step.
	_gable(s, here * Vector3(0, high, 0), wide + 1.0, deep + 1.0, wide * 0.62, turn)
	var front := deep / 2.0
	for x: float in [-0.75, 0.75]:
		RavineLand.block(s, here * _at(x, 0, front), Vector2(0.4, 0.5), Vector2(0.4, 0.4), 2.1)
	RavineLand.block(s, here * _at(0, 2.05, front), Vector2(2.2, 0.6), Vector2(1.9, 0.5), 0.4)
	_plate(here * _at(0, 1.0, front + 0.06), Vector3(1.1, 2.0, 0.12), Color(0.24, 0.19, 0.17))
	for x: float in [-0.32, 0.32]:
		_window(here * Vector3(x * wide, 1.7, front - 0.02), turn, Vector2(0.75, 0.9))
	for k in range(1, int(high / 2.9)):
		for x: float in [-0.26, 0.26]:
			_window(here * Vector3(x * wide, 1.6 + k * 2.9, front - 0.05 * (k + 1)), turn, Vector2(0.7, 1.2))


func _gable(s: PaintedBuilder, at: Vector3, wide: float, deep: float, high: float, turn: float) -> void:
	var here := Transform3D(Basis(Vector3.UP, turn), at)
	var w := wide / 2.0
	var d := deep / 2.0
	var walls := s.side_color
	s.side_color = ROOF
	var top := s.top_color
	for side: float in [-1.0, 1.0]:
		s.top_color = ROOF
		s.quad(here * Vector3(side * w, -0.3, -d), here * Vector3(side * w, -0.3, d), here * Vector3(0, high, d), here * Vector3(0, high, -d), here.basis * Vector3(side, 0.8, 0))
		s.side_color = walls
		s.tri(here * Vector3(-w * 0.94, -0.3, side * d * 0.94), here * Vector3(w * 0.94, -0.3, side * d * 0.94), here * Vector3(0, high * 0.95, side * d * 0.94), here.basis * Vector3(0, 0, side))
		s.side_color = ROOF
	s.quad(here * Vector3(-w, -0.3, -d), here * Vector3(w, -0.3, -d), here * Vector3(w, -0.3, d), here * Vector3(-w, -0.3, d), Vector3.DOWN)
	s.side_color = walls
	s.top_color = top


func _window(at: Vector3, turn: float, size: Vector2) -> void:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = Vector3(size.x, size.y, 0.24)
	part.material_override = glow
	part.position = at
	part.rotation.y = turn
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


func _plate(at: Transform3D, size: Vector3, color: Color) -> MeshInstance3D:
	var part := CargoLift._part(_props, at.origin - _props.position, size, CargoLift._plain(color))
	part.basis = at.basis
	return part


## A stone post with a glass that has been dark for a long time.
func _lamp(at: Vector3, high := 3.0) -> void:
	var s := _stone(STONE)
	RavineLand.block(s, _at(at.x, at.y, at.z), Vector2(0.6, 0.6), Vector2(0.32, 0.32), high - 0.3)
	RavineLand.block(s, _at(at.x, at.y + high - 0.3, at.z), Vector2(0.6, 0.6), Vector2(0.7, 0.7), 0.16)
	RavineLand.block(s, _at(at.x, at.y + high + 0.42, at.z), Vector2(0.8, 0.8), Vector2(0.16, 0.16), 0.4)
	# The post is no wall for its own light.
	s.finish(_under("Lamp"), paint, Cargo.SOLID)
	_window(Vector3(at.x, at.y + high + 0.14, at.z), 0.0, Vector2(0.44, 0.56))
	_window(Vector3(at.x, at.y + high + 0.14, at.z), PI / 2.0, Vector2(0.44, 0.56))
	lamps.append(at + Vector3.UP * (high + 0.1))


## Barrels, stacked by somebody who meant to come back.
func _clutter(at: Vector3, count: int) -> void:
	for i in count:
		var barrel := Cargo.create(Cargo.Kind.BARREL)
		barrel.freeze = true
		barrel.position = at + Vector3((i % 3) * 0.86, 0.44, (i / 3) * 0.88)
		add_child(barrel)
		barrel.remove_from_group(&"usable")
		barrel.collision_layer = Cargo.SOLID


## Twenty-three pairs, in a straight row, toes towards the gate.
func _boots() -> void:
	var leather := CargoLift._plain(Color(0.36, 0.23, 0.15))
	var dark := CargoLift._plain(Color(0.25, 0.17, 0.13))
	for i in 23:
		for side: float in [-0.13, 0.13]:
			var at := Vector3(-41.2 + (i % 12) * 0.56 + side, -23, -86.2 + (i / 12) * 0.9)
			var small := 0.6 if i in [7, 8, 19] else 1.0
			CargoLift._part(_props, at - _props.position + Vector3(0, 0.17 * small, 0.04), Vector3(0.17, 0.34, 0.18) * small, leather if i % 3 else dark)
			CargoLift._part(_props, at - _props.position + Vector3(0, 0.06 * small, -0.08), Vector3(0.18, 0.13, 0.34) * small, leather if i % 3 else dark)


# --- Light, and room for the barge ----------------------------------------------------------

func bake(sunward: Vector3, gate: Array[RID]) -> void:
	for part: MeshInstance3D in get_parent().find_children("Mesh", "MeshInstance3D", true, false):
		if part.has_meta(&"painted"):
			(part.get_meta(&"painted") as PaintedBuilder).bake(part, sunward, gate, lamps, 15.0)
			part.remove_meta(&"painted")


## The doors no longer stop anybody.
func open_gate() -> void:
	solids = solids.filter(func(solid: Dictionary) -> bool: return not solid.has("gate"))


## How far a round thing at `at` has to move to stand clear, if it fills the heights
## from `low` to `high`.
func push_out(at: Vector2, radius: float, low: float, high: float) -> Vector2:
	var moved := Vector2.ZERO
	for solid in solids:
		if solid.to < low or solid.from > high:
			continue
		var here := at + moved
		if solid.has("radius"):
			var from: Vector2 = here - solid.at
			var gap: float = from.length() - solid.radius - radius
			if gap < 0.0:
				moved -= from.normalized() * gap
			continue
		var rect: Rect2 = solid.rect
		var nearest := here.clamp(rect.position, rect.end)
		if nearest != here:
			var away := here - nearest
			if away.length() < radius:
				moved += away.normalized() * (radius - away.length())
		else:
			# Inside: out by the nearest side, but never into the wall behind it.
			var ways: Array[Vector2] = [Vector2(rect.position.x - radius - here.x, 0), Vector2(rect.end.x + radius - here.x, 0),
					Vector2(0, rect.position.y - radius - here.y), Vector2(0, rect.end.y + radius - here.y)]
			var best := Vector2.INF
			for way in ways:
				if way.length() < best.length() and Geometry2D.is_point_in_polygon(here + way, basin):
					best = way
			if best != Vector2.INF:
				moved += best
	moved += _keep_inside(at + moved, radius)
	return moved


func _keep_inside(at: Vector2, radius: float) -> Vector2:
	if at.y < GATE_Z + 2.0:
		return Vector2.ZERO # Out through the gate.
	var inside := Geometry2D.is_point_in_polygon(at, basin)
	var nearest := Vector2.INF
	for i in basin.size() - 1:
		var p := Geometry2D.get_closest_point_to_segment(at, basin[i], basin[i + 1])
		if p.distance_squared_to(at) < nearest.distance_squared_to(at):
			nearest = p
	var gap := at.distance_to(nearest)
	if inside and gap >= radius:
		return Vector2.ZERO
	var way := (at - nearest).normalized() if inside else (nearest - at).normalized()
	return way * (radius - gap if inside else radius + gap)
