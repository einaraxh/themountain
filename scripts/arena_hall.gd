@tool
class_name ArenaHall
extends Node3D
## The great cavern: a round fighting floor under a hole in the roof, rock terraces
## to the west, a raised gate to the north, mine platforms to the east, and bridges
## that join them into one loop. Change the numbers in the Inspector and it rebuilds.
##
## Directions: north is -Z, east is +X. Angles go from east (0) over south (90).

const STONE := Color(0.33, 0.34, 0.42)
const STONE_TOP := Color(0.40, 0.38, 0.40)
const CARVED := Color(0.41, 0.42, 0.50)
const CARVED_TOP := Color(0.50, 0.49, 0.52)
const PAVING: Array[Color] = [Color(0.55, 0.53, 0.55), Color(0.46, 0.45, 0.49)]
const RIM := Color(0.30, 0.29, 0.34)
const SNOW := Color(0.80, 0.83, 0.90)
const DARK := Color(0.015, 0.015, 0.025)
const WOOD := Color(0.46, 0.31, 0.19)
const WOOD_TOP := Color(0.56, 0.40, 0.25)
const IRON := Color(0.26, 0.26, 0.30)

const ROCK_LAYER := 1
const TIMBER_LAYER := 4
## Smooth slopes laid over the steps. Only those who walk notice them.
const SLOPE_LAYER := 8

## Half the width and half the length of the cavern, and its height, in metres.
@export var cavern := Vector3(37.0, 24.0, 33.0): set = _set_cavern
@export var arena_radius := 13.0: set = _set_arena_radius
## The hole in the roof.
@export var skylight_radius := 6.5: set = _set_skylight
@export_range(0.0, 2.0) var roughness := 1.0: set = _set_roughness
@export var shape_seed := 7: set = _set_seed
@export_group("Heights")
@export var low_terrace := 3.0: set = _set_low
@export var high_terrace := 6.5: set = _set_high
@export var gate_height := 5.0: set = _set_gate
@export var low_platform := 3.5: set = _set_low_platform
@export var high_platform := 7.0: set = _set_high_platform

var _queued := false
var _rng := RandomNumberGenerator.new()
var _rock: FacetBuilder
var _wood: FacetBuilder
var _deck: FacetBuilder
var _iron: FacetBuilder
var _slopes: StaticBody3D


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_queued = false
	_rng.seed = shape_seed
	_rock = FacetBuilder.new(shape_seed)
	_wood = _builder(WOOD, WOOD_TOP)
	_deck = _builder(WOOD, WOOD_TOP)
	_iron = _builder(IRON, IRON.lightened(0.15))
	if _slopes:
		_slopes.free()
	_slopes = StaticBody3D.new()
	_slopes.name = "Slopes"
	_slopes.collision_layer = SLOPE_LAYER
	_slopes.add_to_group(&"no_climb")
	add_child(_slopes, false, INTERNAL_MODE_BACK)

	_build_cave()
	_build_floor()
	_build_terraces()
	_build_gate()
	_build_pillars()
	_build_platforms()
	_build_bridges()
	_build_mine_works()

	_rock.commit(self, ROCK_LAYER)
	# The light baker knows wood by a parent called Timber. The camera passes through
	# posts, but not through decks.
	_wood.commit(_holder("Posts/Timber"), TIMBER_LAYER)
	_deck.commit(_holder("Decks/Timber"), ROCK_LAYER)
	_iron.commit(_holder("Iron"), 0)
	# Sunlight only enters through the hole.
	(get_node(^"Generated").get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED


# --- Rock -----------------------------------------------------------------------------

## Distance from the middle to the wall in some direction, before roughness.
func wall_at(degrees: float) -> float:
	var a := deg_to_rad(degrees)
	return pow(pow(absf(cos(a)) / cavern.x, 2.6) + pow(absf(sin(a)) / cavern.z, 2.6), -1.0 / 2.6)


func _build_cave() -> void:
	_paint(STONE, STONE_TOP)
	var columns := 52
	# x = share of the way from the hole to the wall, y = share of the height.
	var profile: Array[Vector2] = [Vector2(1.0, 0), Vector2(1.03, 0.15), Vector2(1.04, 0.33), Vector2(1.0, 0.52),
			Vector2(0.88, 0.70), Vector2(0.66, 0.85), Vector2(0.36, 0.95), Vector2(0.0, 1.0)]
	var rings: Array[PackedVector3Array] = []
	for k in profile.size() + 2:
		var ring := PackedVector3Array()
		for i in columns:
			var degrees := 360.0 * (i + 0.5 * (k % 2)) / columns
			var out := Vector3(cos(deg_to_rad(degrees)), 0, sin(deg_to_rad(degrees)))
			var p: Vector3
			if k < profile.size():
				p = out * lerpf(skylight_radius, wall_at(degrees), profile[k].x) + Vector3.UP * cavern.y * profile[k].y
			else:
				# The chimney up to the open air.
				p = out * (skylight_radius + (k - profile.size()) * 1.2) + Vector3.UP * (cavern.y + 6.0 * (k - profile.size() + 1))
			if k > 0:
				# Buttresses: every few columns the wall swells or gives way.
				var swell := sin(deg_to_rad(degrees) * 7.0 + k * 0.4) * 0.7
				p += (out * (swell + _rng.randf_range(-1, 1)) + Vector3.UP * _rng.randf_range(-0.8, 0.8)) \
						* roughness * (0.5 if k >= profile.size() - 1 else 1.0)
			ring.append(p)
		rings.append(ring)
	for k in rings.size() - 1:
		for i in columns:
			var j := (i + 1) % columns
			var a := rings[k][i]
			var b := rings[k][j]
			var c := rings[k + 1][j]
			var d := rings[k + 1][i]
			var middle := (a + c) / 2.0
			var inward := Vector3(0, minf(middle.y, cavern.y * 0.45), 0) - middle
			if k % 2 == 0:
				_rock.tri(a, b, d, inward)
				_rock.tri(b, c, d, inward)
			else:
				_rock.tri(a, b, c, inward)
				_rock.tri(a, c, d, inward)
	_build_stalactites()


func _build_stalactites() -> void:
	for i in 34:
		var degrees := _rng.randf() * 360.0
		var share := _rng.randf_range(0.42, 0.8)
		var at := _polar(degrees, lerpf(skylight_radius, wall_at(degrees), share))
		at.y = cavern.y * (1.02 - 0.32 * share * share)
		var length := _rng.randf_range(2.0, 6.0)
		_spike(at, Vector3.DOWN * length, length * 0.2)


func _spike(at: Vector3, tip: Vector3, radius: float) -> void:
	for i in 5:
		var a := _polar(i * 72.0, radius)
		var b := _polar((i + 1) * 72.0, radius)
		_rock.tri(at + a, at + b, at + tip, a + b)


func _build_floor() -> void:
	var columns := 48
	var radii: Array[float] = [2.2, 4.4, 6.6, 8.8, 11.0, arena_radius - 0.7, arena_radius]
	var rings: Array[PackedVector3Array] = []
	for k in radii.size() + 5:
		var ring := PackedVector3Array()
		for i in columns:
			var degrees := 360.0 * i / columns
			var r := radii[k] if k < radii.size() else lerpf(arena_radius, wall_at(degrees) + 1.5, (k - radii.size() + 1) / 5.0)
			var p := _polar(degrees, r)
			if k >= radii.size():
				p.y = _rng.randf_range(-0.06, 0.04)
			ring.append(p)
		rings.append(ring)
	# Snow that fell in through the hole, in fewer and larger facets than the slabs.
	_paint(SNOW, SNOW)
	for i in range(0, columns, 4):
		var a := rings[0][i]
		var b := rings[0][(i + 4) % columns]
		_rock.tri(Vector3.ZERO, a, b, Vector3.UP)
		_rock.tri(a, b, rings[1][i + 2], Vector3.UP)
		for k in 2:
			_rock.tri(a, rings[1][i + k], rings[1][i + k + 1], Vector3.UP)
			_rock.tri(b, rings[1][i + k + 2], rings[1][(i + k + 3) % columns], Vector3.UP)
	for i in columns:
		var j := (i + 1) % columns
		for k in range(1, rings.size() - 1):
			var tone := STONE_TOP
			if k < 5:
				# Big slabs, three columns wide, laid like bricks.
				tone = PAVING[(k + (i + k) / 3) % 2]
				if k == 1 and _rng.randf() < 0.65:
					tone = SNOW
			elif k == 5:
				tone = RIM
			_paint(tone, tone)
			_rock.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], Vector3.UP)


func _build_terraces() -> void:
	_terrace(150, 216, 18.5, low_terrace)
	_terrace(158, 216, 27.0, high_terrace)
	_terrace(244, 296, 22.0, gate_height)
	_stairs(_polar(180, 18.5), _polar(0, 1), 0.0, low_terrace, 4.0, false)
	_stairs(_polar(201, 27.1), _polar(21, 1), low_terrace, high_terrace, 3.0, false)
	_stairs(_polar(270, 21.6), _polar(90, 1), 0.0, gate_height, 9.0, false)
	# Low walls on both sides of the great stairs, with plinths for the lanterns.
	for side: float in [-5.0, 5.0]:
		_paint(CARVED, CARVED_TOP)
		_rock.box(Transform3D(Basis.IDENTITY, Vector3(side, 0.7, -13.6)), Vector3(1.4, 1.4, 1.4))
		_rock.box(Transform3D(Basis.IDENTITY, Vector3(side, gate_height * 0.5 + 0.5, -21.8)), Vector3(1.4, gate_height + 1.0, 1.4))
		var low := Vector3(side, 0.55, -14.2)
		var high := Vector3(side, gate_height + 0.35, -21.2)
		_bar(_rock, low, high, 0.7)


## Part of a ring of rock against the wall, with a flat top.
func _terrace(from: float, to: float, inner: float, height: float) -> void:
	var columns := roundi((to - from) / 5.0)
	var steps := 4
	var top: Array[PackedVector3Array] = []
	var feet := PackedVector3Array()
	for i in columns + 1:
		var degrees := lerpf(from, to, float(i) / columns)
		var line := PackedVector3Array()
		var edge := inner + _rng.randf_range(-0.25, 0.25)
		for k in steps + 1:
			line.append(_polar(degrees, lerpf(edge, wall_at(degrees) + 2.0, float(k) / steps)) + Vector3.UP * height)
		top.append(line)
		feet.append(_polar(degrees, edge - _rng.randf_range(0.2, 0.6)) + Vector3.DOWN * 0.1)
	_paint(STONE, STONE_TOP)
	for i in columns:
		var out := (feet[i] + feet[i + 1]) * Vector3(-1, 0, -1)
		for k in steps:
			_rock.quad(top[i][k], top[i + 1][k], top[i + 1][k + 1], top[i][k + 1], Vector3.UP)
		var middle_a := top[i][0].lerp(feet[i], 0.5) - out.normalized() * 0.15
		var middle_b := top[i + 1][0].lerp(feet[i + 1], 0.5) - out.normalized() * 0.15
		_rock.quad(top[i][0], top[i + 1][0], middle_b, middle_a, out)
		_rock.quad(middle_a, middle_b, feet[i + 1], feet[i], out)
	for end: int in [0, columns]:
		var out := top[end][0] - top[1 if end == 0 else columns - 1][0]
		for k in steps:
			var a := top[end][k]
			var b := top[end][k + 1]
			_rock.quad(a, b, Vector3(b.x, -0.1, b.z), Vector3(a.x, -0.1, a.z), out)


# --- Gate, statues and pillars ------------------------------------------------------------

func _build_gate() -> void:
	var y := gate_height
	var z := -30.0
	_paint(CARVED, CARVED_TOP)
	for side: float in [-1.0, 1.0]:
		_rock.box(Transform3D(Basis.IDENTITY, Vector3(side * 5.0, y + 5.5, z)), Vector3(2.4, 11.0, 2.6))
		_rock.box(Transform3D(Basis.IDENTITY, Vector3(side * 5.0, y + 0.6, z + 0.2)), Vector3(3.0, 1.2, 3.2))
		_rock.box(Transform3D(Basis.IDENTITY, Vector3(side * 3.3, y + 4.4, z - 0.4)), Vector3(1.0, 8.8, 1.8))
		_statue(Vector3(side * 8.6, y, z + 2.4), 1.0)
	_rock.box(Transform3D(Basis.IDENTITY, Vector3(0, y + 11.6, z)), Vector3(13.6, 1.3, 3.2))
	_rock.box(Transform3D(Basis.IDENTITY, Vector3(0, y + 12.7, z)), Vector3(9.6, 1.0, 2.8))
	_rock.box(Transform3D(Basis.IDENTITY, Vector3(0, y + 13.6, z)), Vector3(5.6, 0.9, 2.4))
	_rock.box(Transform3D(Basis.IDENTITY, Vector3(0, y + 9.7, z - 0.4)), Vector3(8.0, 2.6, 1.8))
	# Two door leaves with iron bands. The light between them is in the scene.
	for side: float in [-1.0, 1.0]:
		_paint(RIM, RIM)
		_rock.box(Transform3D(Basis.IDENTITY, Vector3(side * 1.5, y + 4.2, z - 0.7)), Vector3(2.8, 8.6, 0.6))
		for band: float in [1.2, 4.2, 7.2]:
			_iron.box(Transform3D(Basis.IDENTITY, Vector3(side * 1.5, y + band, z - 0.35)), Vector3(2.7, 0.45, 0.2))
		_iron.box(Transform3D(Basis(Vector3.BACK, PI / 4), Vector3(side * 0.95, y + 4.2, z - 0.25)), Vector3(0.7, 0.7, 0.25))


## A dwarf in stone, leaning on his hammer, facing south.
func _statue(at: Vector3, share: float) -> void:
	_paint(CARVED, CARVED_TOP)
	var parts: Array[Array] = [
		[Vector3(0, 0.5, 0), Vector3(3.2, 1.0, 3.0)], # Plinth.
		[Vector3(-0.6, 1.7, 0), Vector3(0.9, 1.5, 1.1)], [Vector3(0.6, 1.7, 0), Vector3(0.9, 1.5, 1.1)],
		[Vector3(0, 3.4, 0), Vector3(2.5, 2.1, 1.6)],
		[Vector3(-1.5, 3.5, 0.3), Vector3(0.7, 1.9, 0.9)], [Vector3(1.5, 3.5, 0.3), Vector3(0.7, 1.9, 0.9)],
		[Vector3(0, 2.7, 1.1), Vector3(2.9, 0.55, 0.6)], # Hands on the shaft.
		[Vector3(0, 5.1, 0.1), Vector3(1.4, 1.4, 1.3)],
		[Vector3(0, 5.05, 0.85), Vector3(0.4, 0.5, 0.3)], # Nose.
		[Vector3(0, 5.75, 0.1), Vector3(1.75, 0.4, 1.65)], [Vector3(0, 6.2, 0.1), Vector3(1.3, 0.6, 1.2)],
		[Vector3(0, 1.5, 1.25), Vector3(0.3, 2.2, 0.3)], [Vector3(0, 1.4, 1.25), Vector3(1.6, 0.8, 0.8)],
	]
	for part in parts:
		_rock.box(Transform3D(Basis.IDENTITY, at + part[0] * share), part[1] * share)
	# The beard: a wedge from the chin down to the belt.
	var chin := at + Vector3(0, 4.75, 0.85) * share
	var tip := at + Vector3(0, 2.9, 1.15) * share
	var left := chin + Vector3(-0.8, 0.1, -0.15) * share
	var right := chin + Vector3(0.8, 0.1, -0.15) * share
	var front := chin + Vector3(0, 0, 0.35) * share
	_rock.tri(left, front, tip, Vector3(-1, 0, 1))
	_rock.tri(right, front, tip, Vector3(1, 0, 1))
	_rock.tri(left, right, front, Vector3.UP)


func _build_pillars() -> void:
	for degrees: float in [50, 130, 212, 240, 300]:
		_pillar(_polar(degrees, 16.6), 1.25, cavern.y)
	# One that gave way: a stump, and its drums as cover on the floor.
	_pillar(_polar(8, 16.0), 1.25, 2.6)
	_paint(CARVED, CARVED_TOP)
	_drum(Vector3(9.2, 1.15, 13.2), Vector3(1, 0, -0.35), 1.15, 3.0)
	_drum(Vector3(-13.2, 1.15, -1.0 + 10.0), Vector3(0.3, 0, 1), 1.15, 2.6)


func _pillar(at: Vector3, radius: float, height: float) -> void:
	_paint(CARVED, CARVED_TOP)
	_rock.box(Transform3D(Basis(Vector3.UP, atan2(at.x, at.z)), at + Vector3.UP * 0.5), Vector3(radius * 2.6, 1.0, radius * 2.6))
	var whole := height > 10.0
	var sides := 8
	var cuts: Array[float] = [1.0, height]
	if whole:
		cuts = [1.0, height * 0.25, height * 0.5, height * 0.72, height]
	for i in sides:
		for k in cuts.size() - 1:
			var spread := 1.35 if whole and k == cuts.size() - 2 else 1.0
			var a := _polar(i * 45.0, radius)
			var b := _polar((i + 1) * 45.0, radius)
			var jag := Vector3.UP * (0.0 if whole else 0.5 * sin(i * 2.3))
			var jag_b := Vector3.UP * (0.0 if whole else 0.5 * sin(((i + 1) % sides) * 2.3))
			_rock.quad(at + a + Vector3.UP * cuts[k], at + b + Vector3.UP * cuts[k],
					at + b * spread + Vector3.UP * cuts[k + 1] + jag_b, at + a * spread + Vector3.UP * cuts[k + 1] + jag, a + b)
			if not whole:
				_rock.tri(at + a + Vector3.UP * height + jag, at + b + Vector3.UP * height + jag_b, at + Vector3.UP * (height - 0.2), Vector3.UP)
	if whole:
		for band: float in [height * 0.25, height * 0.5]:
			_rock.box(Transform3D(Basis(Vector3.UP, PI / 8), at + Vector3.UP * band), Vector3(radius * 2.1, 0.5, radius * 2.1))
			_rock.box(Transform3D(Basis(Vector3.UP, PI / 8 + PI / 4), at + Vector3.UP * band), Vector3(radius * 2.1, 0.5, radius * 2.1))


## A piece of fallen pillar, lying down.
func _drum(at: Vector3, along: Vector3, radius: float, length: float) -> void:
	var frame := Basis.looking_at(along.normalized(), Vector3.UP)
	for i in 8:
		var a := frame * Vector3(cos(i * TAU / 8), sin(i * TAU / 8), 0) * radius
		var b := frame * Vector3(cos((i + 1) * TAU / 8), sin((i + 1) * TAU / 8), 0) * radius
		var half := along.normalized() * length / 2.0
		_rock.quad(at + a - half, at + b - half, at + b + half, at + a + half, a + b)
		_rock.tri(at + half, at + a + half, at + b + half, half)
		_rock.tri(at - half, at + a - half, at + b - half, -half)


# --- Timber ----------------------------------------------------------------------------

func _build_platforms() -> void:
	_platform(Rect2(17, -11, 11, 16), low_platform, [Vector2(17, -7), Vector2(25, 1)])
	_platform(Rect2(25, -4, 9, 14), high_platform, [Vector2(25, 1), Vector2(25, 7.5)])
	_stairs(Vector3(17.1, 0, -7), Vector3.LEFT, 0.0, low_platform, 3.2, true)
	_stairs(Vector3(25.1, 0, 1), Vector3.LEFT, low_platform, high_platform, 2.8, true)


## A deck on posts, with rails along the edges. Openings are gaps in the rails.
func _platform(area: Rect2, height: float, openings: Array[Vector2]) -> void:
	var boards := ceili(area.size.y / 2.0)
	for i in boards:
		var wide := area.size.y / boards
		_deck.box(Transform3D(Basis.IDENTITY, Vector3(area.get_center().x, height - 0.1, area.position.y + (i + 0.5) * wide)),
				Vector3(area.size.x, 0.2, wide))
	var corners: Array[Vector3] = []
	for x: float in [area.position.x + 0.3, area.get_center().x, area.end.x - 0.3]:
		for z: float in [area.position.y + 0.3, area.get_center().y, area.end.y - 0.3]:
			var top := Vector3(x, height - 0.2, z)
			_beam(Vector3(x, -0.1, z), top, 0.42)
			if absf(x - area.get_center().x) > 1.0:
				_beam(top + Vector3.DOWN * 1.3, top + Vector3(1.3 * signf(area.get_center().x - x), 0, 0), 0.22)
		_beam(Vector3(x, height - 0.35, area.position.y), Vector3(x, height - 0.35, area.end.y), 0.3)
	corners.append_array([Vector3(area.position.x, height, area.position.y), Vector3(area.position.x, height, area.end.y),
			Vector3(area.end.x, height, area.end.y), Vector3(area.end.x, height, area.position.y)])
	for i in 4:
		_rail(corners[i], corners[(i + 1) % 4], openings)


func _rail(from: Vector3, to: Vector3, openings: Array[Vector2]) -> void:
	var count := maxi(1, roundi(from.distance_to(to) / 1.6))
	for i in count:
		var a := from.lerp(to, float(i) / count)
		var b := from.lerp(to, float(i + 1) / count)
		var middle := (a + b) / 2.0
		var open := false
		for gap in openings:
			open = open or Vector2(middle.x, middle.z).distance_to(gap) < 2.0
		if open:
			continue
		_beam(a, a + Vector3.UP * 1.0, 0.14)
		_beam(b, b + Vector3.UP * 1.0, 0.14)
		_beam(a + Vector3.UP * 0.95, b + Vector3.UP * 0.95, 0.12)


func _build_bridges() -> void:
	# High over the arena, from terrace to platform.
	_bridge(Vector3(-25.6, high_terrace, 7.5), Vector3(25.1, high_platform, 7.5), 2.4, 1.1, true)
	# Platform to gate, and terrace to gate, which closes the loop.
	_bridge(Vector3(23.5, low_platform, -11.0), _polar(296.3, 25.0) + Vector3.UP * gate_height, 2.4, 0.3, false)
	_bridge(_polar(216.3, 29.5) + Vector3.UP * high_terrace, _polar(243.7, 26.0) + Vector3.UP * gate_height, 2.4, 0.3, false)


## Planks in a gentle curve, with rope rails. Long ones hang from two pairs of masts.
func _bridge(from: Vector3, to: Vector3, width: float, sag: float, masts: bool) -> void:
	var flat := (to - from) * Vector3(1, 0, 1)
	var side := flat.normalized().cross(Vector3.UP) * width / 2.0
	var count := ceili(from.distance_to(to) / 1.6)
	var points := PackedVector3Array()
	for i in count + 1:
		var t := float(i) / count
		points.append(from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	for i in count:
		var a := points[i]
		var b := points[i + 1]
		# 1 cm higher than its neighbours at most, so nobody trips.
		var frame := Basis.looking_at(b - a, Vector3.UP)
		_deck.box(Transform3D(frame, (a + b) / 2.0 - frame.y * 0.09), Vector3(width, 0.16, a.distance_to(b) + 0.02))
	# Level at both ends and a step into the floor there, so nobody catches on the edge.
	var walk := points.duplicate()
	walk.insert(0, from - flat.normalized() * 1.3)
	walk.append(to + flat.normalized() * 1.3)
	_slope(walk, width, 0.02, 0.12)
	for hand: float in [-1.0, 1.0]:
		var rail := PackedVector3Array()
		for i in count + 1:
			var post := points[i] + side * hand * 0.96
			rail.append(post + Vector3.UP * 0.95)
			if i % 2 == 0:
				_beam(post + Vector3.DOWN * 0.2, post + Vector3.UP * 1.0, 0.11)
		_rope(rail, 0.045)
		if masts:
			var cable := PackedVector3Array()
			for i in count + 1:
				var t := float(i) / count
				var dip := pow(2.0 * t - 1.0, 2.0)
				cable.append(points[i] + side * hand * 1.1 + Vector3.UP * lerpf(1.3, 5.5, dip))
				if i % 2 == 0:
					_rope(PackedVector3Array([rail[i], cable[i]]), 0.025)
			_rope(cable, 0.075)
			for end: Vector3 in [from, to]:
				var foot := end + side * hand * 1.1 + Vector3.DOWN * 0.3
				_beam(foot, foot + Vector3.UP * 6.1, 0.36)
	if masts:
		for end: Vector3 in [from, to]:
			_beam(end - side * 1.25 + Vector3.UP * 5.2, end + side * 1.25 + Vector3.UP * 5.2, 0.3)


func _build_mine_works() -> void:
	# A track along the foot of the platforms.
	for x: float in [20.4, 21.5]:
		_iron.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.12, 5.5)), Vector3(0.1, 0.12, 31.0))
	for i in 31:
		_iron_wood(Vector3(20.95, 0.05, -9.5 + i), Vector3(1.8, 0.08, 0.26))
	for z: float in [14.5, 17.2]:
		_paint(IRON, IRON)
		_rock.box(Transform3D(Basis.IDENTITY, Vector3(20.95, 0.8, z)), Vector3(1.3, 0.9, 1.9))
	# The hoist wheel over the high platform, with its rope down through the floor.
	var hub := Vector3(29.5, high_platform + 5.4, 7.6)
	for x: float in [-1.0, 1.0]:
		for z: float in [-2.6, 2.6]:
			_beam(Vector3(hub.x + x, high_platform, hub.z + z * 0.75), hub + Vector3(x, 0, 0), 0.34)
	_bar(_iron, hub + Vector3.LEFT * 1.4, hub + Vector3.RIGHT * 1.4, 0.24)
	for i in 14:
		var a := hub + Vector3(0, sin(i * TAU / 14), cos(i * TAU / 14)) * 2.3
		var b := hub + Vector3(0, sin((i + 1) * TAU / 14), cos((i + 1) * TAU / 14)) * 2.3
		_bar(_iron, a, b, 0.28)
		if i % 2 == 0:
			_bar(_iron, hub, a, 0.12)
	_rope(PackedVector3Array([hub + Vector3(0, 0, -2.3), Vector3(hub.x, 0, hub.z - 2.3)]), 0.05)
	# Dark passages, framed with timber. The spiders come out of these.
	for degrees: float in [38, 90, 138, 229, 312]:
		_passage(degrees)


func _passage(degrees: float) -> void:
	var at := _polar(degrees, wall_at(degrees) - 1.6)
	var frame := Transform3D(Basis.looking_at(-at.normalized(), Vector3.UP), at)
	_paint(DARK, DARK)
	_rock.box(frame * Transform3D(Basis.IDENTITY, Vector3(0, 1.7, 1.4)), Vector3(3.4, 3.4, 2.4))
	_paint(STONE, STONE_TOP)
	for side: float in [-1.0, 1.0]:
		_rock.box(frame * Transform3D(Basis(Vector3.UP, side * 0.25), Vector3(side * 2.9, 1.9, 1.5)), Vector3(2.2, 4.6, 3.0))
		_beam(frame * Vector3(side * 1.8, -0.1, 0), frame * Vector3(side * 1.6, 3.5, 0), 0.5)
	_rock.box(frame * Transform3D(Basis(Vector3.BACK, 0.06), Vector3(0, 4.8, 1.6)), Vector3(7.2, 2.4, 3.0))
	_beam(frame * Vector3(-2.3, 3.6, 0), frame * Vector3(2.3, 3.6, 0), 0.55)


# --- Stairs ---------------------------------------------------------------------------

## Steps from `low` up to `high`, ending at `top`. `down` points the way they descend.
func _stairs(top: Vector3, down: Vector3, low: float, high: float, width: float, timber: bool) -> void:
	var rise := high - low
	var count := ceili(rise / 0.25)
	var tread := 0.43
	# The top step reaches well into the rock, whose edge is uneven.
	var landing := 0.0 if timber else 1.4
	var side := down.cross(Vector3.UP) * width / 2.0
	top.y = 0.0
	if not timber:
		_paint(CARVED, CARVED_TOP)
	for i in count:
		# A little under the floor above, so the two do not fight over the same spot.
		var y := low + rise * (i + 1.0) / count - 0.015
		var back := top + down * tread * (count - 1 - i)
		var front := back + down * tread
		if timber:
			_deck.box(Transform3D(Basis.looking_at(down, Vector3.UP), (back + front) / 2.0 + Vector3.UP * (y - 0.07)), Vector3(width, 0.14, tread + 0.05))
			continue
		if i == count - 1:
			back -= down * landing
		var foot := y - rise / count
		_rock.quad(back - side + Vector3.UP * y, back + side + Vector3.UP * y, front + side + Vector3.UP * y, front - side + Vector3.UP * y, Vector3.UP)
		_rock.quad(front - side + Vector3.UP * foot, front + side + Vector3.UP * foot, front + side + Vector3.UP * y, front - side + Vector3.UP * y, down)
		for hand: float in [-1.0, 1.0]:
			var a := back + side * hand
			var b := front + side * hand
			_rock.quad(a + Vector3.UP * (low - 0.1), b + Vector3.UP * (low - 0.1), b + Vector3.UP * y, a + Vector3.UP * y, side * hand)
	var bottom := top + down * tread * (count + 0.0)
	if timber:
		for hand: float in [-1.0, 1.0]:
			_beam(bottom + side * hand + Vector3.UP * low, top + side * hand + Vector3.UP * (high - 0.2), 0.24)
	_slope(PackedVector3Array([bottom + down * tread + Vector3.UP * low, top + down * tread + Vector3.UP * high,
			top - down * landing + Vector3.UP * high]), width, 0.01, 0.15)


## Something smooth to walk on along the points, `lift` above them.
func _slope(points: PackedVector3Array, width: float, lift: float, thickness: float) -> void:
	for i in points.size() - 1:
		var a := points[i] + Vector3.UP * lift
		var b := points[i + 1] + Vector3.UP * lift
		var side := (b - a).cross(Vector3.UP).normalized() * width / 2.0
		var sheet := ConvexPolygonShape3D.new()
		var corners := PackedVector3Array()
		for p: Vector3 in [a, b]:
			for hand: float in [-1.0, 1.0]:
				corners.append(p + side * hand)
				corners.append(p + side * hand + Vector3.DOWN * thickness)
		sheet.points = corners
		var holder := CollisionShape3D.new()
		holder.shape = sheet
		_slopes.add_child(holder)


# --- Helpers ---------------------------------------------------------------------------

func _polar(degrees: float, radius: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)), 0, sin(deg_to_rad(degrees))) * radius


func _paint(side: Color, top: Color) -> void:
	_rock.side_color = side
	_rock.top_color = top


func _builder(side: Color, top: Color) -> FacetBuilder:
	var builder := FacetBuilder.new(shape_seed)
	builder.side_color = side
	builder.top_color = top
	return builder


## A node by path under this one, made if it is missing. Nothing under it can be climbed.
func _holder(path: String) -> Node3D:
	var at: Node3D = self
	for part in path.split("/"):
		var next := at.get_node_or_null(part) as Node3D
		if next == null:
			next = Node3D.new()
			next.name = part
			next.add_to_group(&"no_climb")
			at.add_child(next, false, INTERNAL_MODE_BACK)
		at = next
	return at


func _bar(builder: FacetBuilder, from: Vector3, to: Vector3, thickness: float) -> void:
	var along := to - from
	var up := Vector3.BACK if absf(along.normalized().y) > 0.9 else Vector3.UP
	builder.box(Transform3D(Basis.looking_at(along, up), (from + to) / 2.0), Vector3(thickness, thickness, along.length()))


func _beam(from: Vector3, to: Vector3, thickness: float) -> void:
	_bar(_wood, from, to, thickness)


## Three-sided and without collision: seen from afar, nobody can tell.
func _rope(points: PackedVector3Array, radius: float) -> void:
	_iron.side_color = Color(0.50, 0.40, 0.27)
	_iron.top_color = Color(0.58, 0.47, 0.32)
	for i in points.size() - 1:
		var along := points[i + 1] - points[i]
		var side := along.cross(Vector3.UP if absf(along.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
		for k in 3:
			var a := side.rotated(along.normalized(), k * TAU / 3) * radius
			var b := side.rotated(along.normalized(), (k + 1) * TAU / 3) * radius
			_iron.quad(points[i] + a, points[i] + b, points[i + 1] + b, points[i + 1] + a, a + b)
	_iron.side_color = IRON
	_iron.top_color = IRON.lightened(0.15)


func _iron_wood(at: Vector3, size: Vector3) -> void:
	_iron.side_color = WOOD
	_iron.top_color = WOOD_TOP
	_iron.box(Transform3D(Basis.IDENTITY, at), size)
	_iron.side_color = IRON
	_iron.top_color = IRON.lightened(0.15)


func _queue() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


func _set_cavern(v: Vector3) -> void:
	cavern = v
	_queue()


func _set_arena_radius(v: float) -> void:
	arena_radius = v
	_queue()


func _set_skylight(v: float) -> void:
	skylight_radius = v
	_queue()


func _set_roughness(v: float) -> void:
	roughness = v
	_queue()


func _set_seed(v: int) -> void:
	shape_seed = v
	_queue()


func _set_low(v: float) -> void:
	low_terrace = v
	_queue()


func _set_high(v: float) -> void:
	high_terrace = v
	_queue()


func _set_gate(v: float) -> void:
	gate_height = v
	_queue()


func _set_low_platform(v: float) -> void:
	low_platform = v
	_queue()


func _set_high_platform(v: float) -> void:
	high_platform = v
	_queue()
