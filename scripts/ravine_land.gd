@tool
class_name RavineLand
extends Node3D
## Everything that stands still in the ravine: the two cliffs with a ledge cut into each,
## the stone dwarf that holds the cable, the old hall behind it and the broken bridge.
## Home is south (+Z) and the hall is north, a little higher.

@export var width := 60.0
@export var far_height := 5.0
@export var ledge_depth := 22.0
@export var shape_seed := 5

## Where each column of rock stands, mirrored for the other half.
const COLUMNS: Array[float] = [0, 2.5, 5, 7.5, 10, 13, 16, 18, 20, 23.5, 27, 31, 35, 40, 46, 53, 61, 70, 82]
const DOWN: Array[float] = [-80, -56, -40, -28, -19, -12, -6.5, -2.5]
const UP: Array[float] = [2.2, 5.5, 10, 15.5, 22, 30, 39, 42]
const STONE := Color(0.47, 0.50, 0.57)
const STONE_TOP := Color(0.88, 0.91, 0.98)
const GOLD := Color(0.85, 0.60, 0.22)
const FLOORS := 7

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = shape_seed
	_cliffs()
	_stone_dwarf()
	_hall()
	_bridge()
	_chain()
	_timber()
	_ice()
	_crystals()


func _under(title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.add_to_group(&"no_climb")
	add_child(node, false, INTERNAL_MODE_BACK)
	return node


# --- Rock ------------------------------------------------------------------------

func _cliffs() -> void:
	for side: float in [1.0, -1.0]:
		var rock := FacetBuilder.new(shape_seed)
		var level := 0.0 if side > 0.0 else far_height
		var lines: Array[PackedVector3Array] = []
		var xs: Array[float] = []
		for x in COLUMNS:
			xs.append(x)
			if x > 0.0:
				xs.push_front(-x)
		for x in xs:
			lines.append(_line(x, side, level))
		for i in lines.size() - 1:
			for k in lines[i].size() - 1:
				var ledge := k >= DOWN.size() and k < DOWN.size() + FLOORS
				var outward := Vector3.UP if ledge else Vector3(0, 0.35, -side)
				rock.quad(lines[i][k], lines[i + 1][k], lines[i + 1][k + 1], lines[i][k + 1], outward)
		var home := _under("CliffHome" if side > 0.0 else "CliffFar")
		rock.commit(home)


## From the depths, over the edge, across the ledge and up the wall behind it.
func _line(x: float, side: float, level: float) -> PackedVector3Array:
	var far := absf(x)
	var flat := far < 7.0
	var lip := width / 2.0 + maxf(far - 24.0, 0.0) * 0.3 + (0.0 if flat else _rng.randf_range(-0.9, 0.9))
	var depth := lerpf(0.8, ledge_depth, 1.0 - smoothstep(16.0, 20.0, far))
	var line := PackedVector3Array()
	for k in DOWN.size():
		var y := DOWN[k]
		# Layers of rock that stick out by turns, and a cliff that draws back below.
		var out := -0.9 * (k % 2) + 0.07 * absf(y) + _rng.randf_range(-1.1, 1.1)
		line.append(Vector3(x + _rng.randf_range(-1, 1) * (0.6 if flat else 1.3), y + level + _rng.randf_range(-1, 1), side * (lip + maxf(out, 0.25))))
	var step := 0.0 if far < 19.0 else _rng.randf_range(-2.0, 2.0)
	for k in FLOORS + 1:
		var bumpy := 0.0 if far < 11.0 and k < FLOORS - 1 else 0.08
		line.append(Vector3(x, level + step + _rng.randf_range(-bumpy, bumpy), side * (lip + depth * k / FLOORS)))
	# Calmer where the wall turns the corner at either end of the ledge.
	var calm := 0.25 if far > 12.0 and far < 22.0 else 1.0
	for k in UP.size():
		var y := UP[k]
		var back := 0.24 * y + _rng.randf_range(-1.2, 1.2) * (0.5 if y < 4.0 else 1.3) * calm + (0.9 * calm if k % 2 else 0.0)
		if k == UP.size() - 1:
			back += 16.0
		line.append(Vector3(x + _rng.randf_range(-1, 1) * calm, y + level + _rng.randf_range(-1.2, 1.2) * (0.4 if y < 4.0 else 1.2), side * (lip + depth + back)))
	return line


# --- Stone work ---------------------------------------------------------------------

func _stone() -> FacetBuilder:
	var stone := FacetBuilder.new(shape_seed + 1)
	stone.side_color = STONE
	stone.top_color = STONE_TOP
	return stone


## A block that may be narrower at one end. It stands on `at`; sizes are across and deep.
static func block(rock: FacetBuilder, at: Transform3D, bottom: Vector2, top: Vector2, height: float) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		low.append(at * Vector3(c.x * bottom.x / 2, 0, c.y * bottom.y / 2))
		high.append(at * Vector3(c.x * top.x / 2, height, c.y * top.y / 2))
	var middle := at * Vector3(0, height / 2, 0)
	for i in 4:
		var j := (i + 1) % 4
		rock.quad(low[i], low[j], high[j], high[i], (low[i] + low[j] + high[i] + high[j]) / 4.0 - middle)
	rock.quad(high[0], high[1], high[2], high[3], at.basis.y)
	rock.quad(low[0], low[1], low[2], low[3], -at.basis.y)


## A block from one point to another, for arms and struts.
static func limb(rock: FacetBuilder, from: Vector3, to: Vector3, thick: float, thin: float) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.UP).normalized()
	block(rock, Transform3D(Basis(side, up, side.cross(up)), from), Vector2.ONE * thick, Vector2.ONE * thin, from.distance_to(to))


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


## As tall as a house, legs apart over the way in, with the cable in its fists.
func _stone_dwarf() -> void:
	var place := _under("StoneDwarf")
	place.position = Vector3(0, far_height, -width / 2.0 - 11.0)
	var s := _stone()
	for x: float in [-1.0, 1.0]:
		block(s, _at(x * 3.5, -0.3, 0.7), Vector2(3.3, 4.8), Vector2(2.9, 3.6), 1.7)
		block(s, _at(x * 3.4, 1.4, 0), Vector2(2.9, 3.1), Vector2(3.3, 3.5), 3.9)
		limb(s, Vector3(x * 5.4, 11.6, 0.2), Vector3(x * 6.1, 7.6, 1.9), 2.9, 2.4)
		limb(s, Vector3(x * 6.1, 7.9, 1.6), Vector3(x * 1.7, 6.6, 6.0), 2.5, 1.9)
		block(s, _at(x * 0.95, 5.6, 6.2), Vector2(1.6, 2.1), Vector2(1.6, 2.1), 1.9) # Fists.
		for k in 4:
			block(s, _at(x * 0.95, 5.75 + k * 0.43, 7.2), Vector2(1.5, 0.5), Vector2(1.5, 0.4), 0.36) # Fingers.
		block(s, _at(x * 5.3, 11.2, 0), Vector2(4.0, 4.2), Vector2(2.4, 2.6), 2.0) # Shoulder plates.
	block(s, _at(0, 5.2, 0), Vector2(10.0, 4.6), Vector2(10.4, 4.9), 1.7)
	block(s, _at(0, 6.9, 0), Vector2(9.6, 4.4), Vector2(11.0, 4.6), 5.2)
	# Head, helmet and nose.
	block(s, _at(0, 12.1, 0.4), Vector2(5.0, 4.4), Vector2(4.8, 4.2), 3.0)
	block(s, _at(0, 14.9, 0.4), Vector2(5.8, 5.2), Vector2(5.4, 4.8), 1.0)
	block(s, _at(0, 15.9, 0.4), Vector2(5.0, 4.5), Vector2(1.6, 1.6), 2.4)
	block(s, _at(0, 13.0, 2.9), Vector2(1.3, 1.5), Vector2(0.7, 0.6), 1.9)
	var beard := FacetBuilder.new(7)
	beard.side_color = Color(0.72, 0.73, 0.78)
	beard.top_color = STONE_TOP
	# The beard: three plaits, the middle one longest.
	block(beard, _at(0, 11.0, 2.0), Vector2(5.4, 2.4), Vector2(5.2, 1.6), 2.2)
	for plait: Array in [[0.0, 5.0, 2.0], [-1.9, 6.9, 1.5], [1.9, 6.9, 1.5]]:
		var y := 11.0
		var k := 0
		while y > plait[1]:
			var w: float = plait[2] * (1.0 - 0.09 * k)
			block(beard, _at(plait[0], y - 1.15, 2.7), Vector2(w * 0.72, 1.0), Vector2(w, 1.4), 1.2)
			y -= 1.15
			k += 1
	for x: float in [-1.0, 1.0]: # Moustache.
		limb(beard, Vector3(x * 0.2, 13.0, 3.1), Vector3(x * 3.1, 11.6, 2.7), 1.1, 0.5)
	s.commit(place)
	var hair := Node3D.new()
	place.add_child(hair)
	beard.commit(hair, 0)
	var gold := FacetBuilder.new(2)
	gold.side_color = GOLD
	gold.top_color = GOLD.lightened(0.2)
	block(gold, _at(0, 5.3, 2.45), Vector2(2.6, 0.5), Vector2(2.6, 0.5), 1.4)
	for x: float in [-2.2, 0.0, 2.2]:
		block(gold, _at(x * 1.0, 14.95, 2.95), Vector2(0.8, 0.4), Vector2(0.3, 0.4), 1.1)
	var trim := Node3D.new()
	place.add_child(trim)
	gold.commit(trim, 0)
	for x: float in [-1.35, 1.35]:
		_glow(place, Vector3(x, 14.1, 2.62), Vector3(0.95, 0.34, 0.12))


func _glow(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	var part := MeshInstance3D.new()
	part.mesh = box
	part.position = at
	part.material_override = _ember()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


var _ember_kept: StandardMaterial3D

func _ember() -> StandardMaterial3D:
	if _ember_kept == null:
		_ember_kept = StandardMaterial3D.new()
		_ember_kept.albedo_color = Color(1, 0.62, 0.24)
		_ember_kept.emission_enabled = true
		_ember_kept.emission = Color(1, 0.62, 0.24)
		_ember_kept.emission_energy_multiplier = 2.2
		_ember_kept.disable_fog = true
	return _ember_kept


## The front of the old hall: a gate between the stone dwarf's legs, and towers high up in
## the rock where somebody still keeps the lights burning.
func _hall() -> void:
	var place := _under("Hall")
	var back := -width / 2.0 - ledge_depth
	place.position = Vector3(0, far_height, back)
	var s := _stone()
	block(s, _at(0, -0.3, 0.2), Vector2(11, 3.4), Vector2(10.4, 3.0), 0.5)
	for x: float in [-1.0, 1.0]:
		block(s, _at(x * 3.3, 0, 0.3), Vector2(2.2, 2.4), Vector2(1.8, 2.0), 6.4)
		block(s, _at(x * 5.2, 0, -0.2), Vector2(2.0, 2.4), Vector2(1.5, 1.6), 4.4)
		limb(s, Vector3(x * 3.3, 5.9, 0.4), Vector3(0, 8.4, 0.4), 1.7, 1.7)
	block(s, _at(0, 5.2, 0.1), Vector2(6.0, 1.8), Vector2(5.0, 1.6), 1.2)
	block(s, _at(0, 0, -0.5), Vector2(5.0, 1.0), Vector2(5.0, 1.0), 5.4)
	for x: float in [-1.0, 1.0]:
		_glow(place, Vector3(x * 0.95, 2.35, 0.03), Vector3(0.12, 3.9, 0.06))
	_glow(place, Vector3(0, 4.35, 0.03), Vector3(2.0, 0.12, 0.06))
	# Towers and balconies that grow out of the cliff.
	for t: Array in [[-13.5, 9.0, 3.6, 9.0], [-19.0, 24.0, 3.0, 7.0], [12.5, 11.0, 3.8, 10.0], [17.5, 19.0, 3.0, 6.0], [-24.0, 12.0, 4.0, 11.0], [26.0, 8.0, 3.6, 8.0], [8.0, 23.0, 2.6, 5.0]]:
		var z: float = -0.24 * t[1] + 1.2 + (ledge_depth - 1.0 if absf(t[0]) > 19.0 else 6.0 if absf(t[0]) > 17.0 else 0.0)
		var w: float = t[2]
		block(s, _at(t[0], t[1] - 3.0, z - 1.0), Vector2(w * 0.3, 1.0), Vector2(w, w + 1.0), 3.0)
		block(s, _at(t[0], t[1], z - 1.0), Vector2(w, w + 1.0), Vector2(w * 0.86, w + 0.4), t[3])
		block(s, _at(t[0], t[1] + t[3], z - 1.0), Vector2(w * 1.25, w + 2.0), Vector2(0.3, 0.6), w * 0.8)
		for k in int(t[3] / 2.6):
			for x: float in [-0.24, 0.24]:
				if _rng.randf() < 0.75:
					_glow(place, Vector3(t[0] + x * w, t[1] + 1.4 + k * 2.4, z - 1.0 + (w + 1.0) / 2.0 - 0.06 - 0.02 * k), Vector3(0.42, 0.95, 0.24))
	s.commit(place)


## It once went all the way across. That is why there is a lift.
func _bridge() -> void:
	var place := _under("Bridge")
	place.position = Vector3(-12.5, 0, 0)
	var s := _stone()
	var edge := width / 2.0
	for side: float in [1.0, -1.0]:
		var level := 0.0 if side > 0.0 else far_height
		for k in 5:
			var z := side * (edge - 0.5 - k * 2.0)
			var ragged := 0.0 if k < 4 else 1.1
			var thick := 4.6 - k * 0.75
			block(s, _at(ragged * 0.7, level - thick, z), Vector2(3.6 - ragged, 2.0), Vector2(4.2 - ragged, 2.05), thick + 0.02)
			for x: float in [-1.0, 1.0]:
				if k < 4 and (k + int(x)) % 3 != 1:
					block(s, _at(x * 1.9, level, z), Vector2(0.45, 1.8), Vector2(0.4, 1.7), 0.9)
	# The one pier that still stands, with what is left of the road on top.
	block(s, _at(0, -70, 0, 0.06), Vector2(10, 9), Vector2(5.4, 5.0), 62.0)
	block(s, _at(0, -8, 0, 0.06), Vector2(5.0, 4.6), Vector2(4.4, 4.0), 7.0)
	block(s, _at(0.1, -1, 0, 0.02), Vector2(4.6, 4.4), Vector2(5.0, 9.5), 2.6)
	block(s, _at(0.3, 1.6, -0.6, 0.02), Vector2(4.6, 7.4), Vector2(4.2, 7.0), 0.5)
	# A small shrine. Somebody lights the lantern, and it is not the boy.
	block(s, _at(-0.6, 2.1, 0.4, 0.3), Vector2(1.5, 1.5), Vector2(1.2, 1.2), 0.6)
	block(s, _at(-0.6, 4.0, 0.4, 0.3), Vector2(1.9, 1.9), Vector2(0.4, 0.4), 0.9)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot := Vector3(-0.6, 2.7, 0.4) + Vector3(c.x * 0.45, 0, c.y * 0.45).rotated(Vector3.UP, 0.3)
		limb(s, foot, foot + Vector3.UP * 1.35, 0.2, 0.2)
	s.commit(place)


## An anchor chain for something enormous. Nobody remembers what.
func _chain() -> void:
	var place := _under("Chain")
	var iron := FacetBuilder.new(9)
	iron.side_color = Color(0.36, 0.33, 0.36)
	iron.top_color = STONE_TOP
	var from := Vector3(24, 21, 42)
	var to := Vector3(33, 27, -44)
	var points: Array[Vector3] = []
	var links := 27
	for i in links + 1:
		var t := float(i) / links
		points.append(from.lerp(to, t) + Vector3.DOWN * 13.0 * 4.0 * t * (1.0 - t))
	for i in links:
		var along := (points[i + 1] - points[i]).normalized()
		var basis := Basis.looking_at(along) * Basis(Vector3.BACK, 0.35 + PI / 2.0 * (i % 2))
		var at := Transform3D(basis, (points[i] + points[i + 1]) / 2.0)
		var length := points[i].distance_to(points[i + 1]) * 1.28
		for x: float in [-1.0, 1.0]:
			iron.box(at * Transform3D(Basis.IDENTITY, Vector3(x * 0.85, 0, 0)), Vector3(0.45, 0.45, length))
			iron.box(at * Transform3D(Basis.IDENTITY, Vector3(0, 0, x * (length / 2.0 - 0.22))), Vector3(1.3, 0.45, 0.45))
	iron.commit(place, 0)


# --- Wood, ice and crystal --------------------------------------------------------------

## The tower that holds the cable at home, and a roof for the barrels.
func _timber() -> void:
	var timber := _under("Timber")
	var wood := FacetBuilder.new(4)
	wood.side_color = MineHall.WOOD
	wood.top_color = STONE_TOP
	var z := width / 2.0 + 3.4
	for x: float in [-1.0, 1.0]:
		limb(wood, Vector3(x * 3.5, -0.4, z - 1.6), Vector3(x * 1.1, 7.4, z), 0.5, 0.4)
		limb(wood, Vector3(x * 3.5, -0.4, z + 3.2), Vector3(x * 1.1, 7.4, z + 0.3), 0.5, 0.4)
		limb(wood, Vector3(x * 2.95, 1.8, z - 1.3), Vector3(x * 2.95, 1.8, z + 2.5), 0.26, 0.26)
		limb(wood, Vector3(x * 2.2, 4.1, z - 0.8), Vector3(x * 2.2, 4.1, z + 1.6), 0.26, 0.26)
	limb(wood, Vector3(-3.1, 4.1, z - 0.75), Vector3(3.1, 4.1, z - 0.75), 0.34, 0.34)
	for dz: float in [-0.55, 0.75]:
		limb(wood, Vector3(-1.9, 7.2, z + dz), Vector3(1.9, 7.2, z + dz), 0.42, 0.42)
	# The barrel store: a roof against the snow.
	for x: float in [-10.2, -5.4]:
		limb(wood, Vector3(x, -0.3, 34.2), Vector3(x, 2.9, 34.2), 0.28, 0.24)
		limb(wood, Vector3(x, -0.3, 38.0), Vector3(x, 3.7, 38.0), 0.28, 0.24)
	wood.box(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(-7.8, 3.35, 36.0)), Vector3(6.0, 0.16, 5.4))
	# Trestle for the axle of the water wheel.
	for dz: float in [31.4, 33.4]:
		for x: float in [-0.9, 0.9]:
			limb(wood, Vector3(15.0 + x, -0.3, dz), Vector3(15.0, 1.5, dz), 0.28, 0.24)
	wood.commit(timber, Cargo.SOLID)
	_pines()


func _pines() -> void:
	var green := FacetBuilder.new(12)
	green.side_color = Color(0.17, 0.29, 0.29)
	green.top_color = STONE_TOP
	for p: Vector3 in [Vector3(-14.5, 0, 45), Vector3(-11, 0, 48.5), Vector3(12.5, 0, 46.5), Vector3(8.5, 0, 49), Vector3(15.5, 0, 42), Vector3(-15.5, far_height, -46), Vector3(14.5, far_height, -47.5), Vector3(15.5, far_height, -41)]:
		var tall := _rng.randf_range(0.8, 1.35)
		var y := p.y - 0.2
		limb(green, Vector3(p.x, y, p.z), Vector3(p.x, y + 1.6, p.z), 0.4, 0.3)
		for k in 4:
			var w := (3.3 - k * 0.75) * tall
			block(green, _at(p.x, y + (0.9 + k * 1.15) * tall, p.z, k * 0.7 + p.x), Vector2(w, w), Vector2(w * 0.18, w * 0.18), 1.75 * tall)
	green.commit(_under("Pines"))


## Icicles under both edges, the bridge and the fists.
func _ice() -> void:
	var ice := FacetBuilder.new(3)
	ice.side_color = Color(0.68, 0.85, 0.96)
	ice.top_color = ice.side_color
	for side: float in [1.0, -1.0]:
		var level := 0.0 if side > 0.0 else far_height
		for i in 46:
			var x := _rng.randf_range(-17.0, 17.0)
			_icicle(ice, Vector3(x, level - 0.12, side * (width / 2.0 + _rng.randf_range(-0.12, 0.1))), _rng.randf_range(0.5, 2.6))
		for i in 7:
			_icicle(ice, Vector3(-12.5 + _rng.randf_range(-1.7, 1.7), level - 2.2, side * (width / 2.0 - _rng.randf_range(6.0, 9.0))), _rng.randf_range(0.8, 2.4))
	for i in 12:
		_icicle(ice, Vector3(-12.5 + _rng.randf_range(-2.2, 2.2), 1.0, _rng.randf_range(-4.2, 4.2)), _rng.randf_range(0.8, 2.6))
	ice.commit(_under("Ice"), 0)


func _icicle(ice: FacetBuilder, top: Vector3, length: float) -> void:
	var w := 0.1 + length * 0.09
	var tip := top + Vector3.DOWN * length
	for i in 3:
		var a := top + Vector3(w, 0, 0).rotated(Vector3.UP, TAU * i / 3)
		var b := top + Vector3(w, 0, 0).rotated(Vector3.UP, TAU * (i + 1) / 3)
		ice.tri(a, b, tip, (a + b) / 2.0 - top)


## Something glows down in the mist.
func _crystals() -> void:
	var place := _under("Crystals")
	var shine: Array[StandardMaterial3D] = []
	for color: Color in [Color(0.25, 0.85, 0.95), Color(0.55, 0.45, 1.0)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.4
		shine.append(m)
	var prism := CylinderMesh.new()
	prism.top_radius = 0.0
	prism.bottom_radius = 0.5
	prism.height = 1.0
	prism.radial_segments = 5
	prism.rings = 0
	for spot: Vector3 in [Vector3(-6, -9, 1), Vector3(9, -15, 1), Vector3(-22, -12, 1), Vector3(24, -8, 1), Vector3(5, -6, -1), Vector3(-9, -13, -1), Vector3(18, -9, -1), Vector3(-27, -5, -1), Vector3(-13.5, -11, 0), Vector3(36, -14, -1), Vector3(-38, -16, 1)]:
		var root := Vector3(spot.x, spot.y + (far_height if spot.z < 0.0 else 0.0), spot.z * (width / 2.0 + maxf(absf(spot.x) - 24.0, 0.0) * 0.3 + 0.8) if spot.z != 0.0 else 2.9)
		var out := Vector3(0, 0.35, -spot.z if spot.z != 0.0 else 1.0).normalized()
		for k in 7:
			var way := (out + Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.3, 0.7), 0)).normalized()
			var length := _rng.randf_range(1.6, 5.5)
			var part := MeshInstance3D.new()
			part.mesh = prism
			part.material_override = shine[1 if k == 0 or int(spot.x) % 4 == 0 else 0]
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.transform = Transform3D(Basis(Quaternion(Vector3.UP, way)) * Basis.from_scale(Vector3(length * 0.3, length, length * 0.3)), root + way * length * 0.4 + Vector3(_rng.randf_range(-0.8, 0.8), 0, 0))
			place.add_child(part)
