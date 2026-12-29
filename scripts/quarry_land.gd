@tool
class_name QuarryLand
extends Node3D
## Three shelves along a mountainside with a chasm between each, and the wall above
## them. South (+Z) is home and north is the ore, which lies a little higher.

## For things that stand on the land and have something to tell.
@warning_ignore("unused_signal")
signal said(text: String)

## Where each shelf starts and ends along Z.
@export var home_shelf := Vector2(8.0, 37.0): set = _set_home
@export var middle_shelf := Vector2(-22.0, -1.0): set = _set_middle
@export var ore_shelf := Vector2(-71.0, -31.0): set = _set_ore
## How much higher the ore is, and where the slope up to it starts and ends.
@export var ore_height := 3.0: set = _set_ore_height
@export var slope := Vector2(-37.0, -57.0): set = _set_slope
@export_range(0.0, 2.0) var roughness := 1.0: set = _set_roughness
@export var shape_seed := 11: set = _set_seed

const ACROSS: Array[float] = [-15.0, -12.0, -9.0, -6.5, -4.0, -1.5, 1.5, 4.0, 6.5, 9.0, 11.5]
const DEPTHS: Array[float] = [0.0, -2.0, -6.0, -13.0, -23.0, -36.0]

var _queued := false
var _rng := RandomNumberGenerator.new()
var _rock: FacetBuilder


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_queued = false
	_rng.seed = shape_seed
	_rock = FacetBuilder.new(shape_seed)
	for shelf: Vector2 in [home_shelf, middle_shelf, ore_shelf]:
		_shelf(shelf)
	_wall(Vector3(-12.0, 0, 52), Vector3(-12.0, 0, -80), Vector3.RIGHT)
	_wall(Vector3(-16.0, 0, ore_shelf.x + 0.5), Vector3(20.0, 0, ore_shelf.x + 0.5), Vector3.BACK)
	_rock.commit(self)


func height_at(z: float) -> float:
	return ore_height * clampf(smoothstep(slope.x, slope.y, z), 0.0, 1.0)


func _shelf(ends: Vector2) -> void:
	var rows := ceili((ends.y - ends.x) / 2.5)
	var top: Array[PackedVector3Array] = []
	for j in rows + 1:
		var z := lerpf(ends.x, ends.y, float(j) / rows)
		var row := PackedVector3Array()
		for i in ACROSS.size():
			var x := ACROSS[i]
			var p := Vector3(x, height_at(z), z)
			# Flat and straight where the rails and the drawbridges are.
			if absf(x) > 4.5:
				p.y += _rng.randf_range(-0.07, 0.07)
				if j == 0 or j == rows:
					p.z += _rng.randf_range(-0.7, 0.7) * roughness
			if i == ACROSS.size() - 1:
				p.x += _rng.randf_range(-1.2, 1.2) * roughness
			row.append(p)
		top.append(row)
	for j in rows:
		for i in ACROSS.size() - 1:
			_rock.quad(top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i], Vector3.UP)
	# Down from the lip on the three open sides.
	var lip := PackedVector3Array(top[0])
	for j in range(1, rows):
		lip.append(top[j][-1])
	var south := top[rows].duplicate()
	south.reverse()
	lip.append_array(south)
	var middle := Vector3(-8.0, 0, (ends.x + ends.y) / 2.0)
	var rings: Array[PackedVector3Array] = [lip]
	for k in range(1, DEPTHS.size()):
		var ring := PackedVector3Array()
		for p in lip:
			var inward := (middle - p) * Vector3(1, 0, 1)
			var pull := 0.02 * k + _rng.randf_range(-0.02, 0.03) * roughness
			ring.append(p + inward * pull + Vector3(_rng.randf_range(-0.5, 0.5), DEPTHS[k] + _rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.5, 0.5)) * Vector3(roughness, 1, roughness))
		rings.append(ring)
	for k in rings.size() - 1:
		for i in lip.size() - 1:
			var out := (lip[i] + lip[i + 1]) / 2.0 - middle
			out.y = 0.0
			_rock.quad(rings[k][i], rings[k][i + 1], rings[k + 1][i + 1], rings[k + 1][i], out)


## A rock face that leans back as it rises, with a snowy brow.
func _wall(from: Vector3, to: Vector3, out: Vector3) -> void:
	var heights: Array[float] = [-36, -22, -11, -4, 1.5, 6, 11, 17, 25, 34, 36]
	var columns := ceili(from.distance_to(to) / 4.0)
	var rows: Array[PackedVector3Array] = []
	for k in heights.size():
		var row := PackedVector3Array()
		for i in columns + 1:
			var p := from.lerp(to, (i + 0.5 * (k % 2)) / columns)
			var back := maxf(heights[k] - 3.0, 0.0) * 0.3 + (12.0 if k == heights.size() - 1 else 0.0)
			var rough := roughness * (0.5 if heights[k] > -5.0 and heights[k] < 3.0 else 1.4)
			p += out * (_rng.randf_range(-1, 1) * rough - back - 0.6)
			p.y = heights[k] + _rng.randf_range(-1.2, 1.2) * roughness * (1.0 if k > 0 else 0.0)
			row.append(p)
		rows.append(row)
	for k in rows.size() - 1:
		for i in columns:
			_rock.quad(rows[k][i], rows[k][i + 1], rows[k + 1][i + 1], rows[k + 1][i], out + Vector3.UP * 0.5)


func _queue() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


func _set_home(v: Vector2) -> void:
	home_shelf = v
	_queue()


func _set_middle(v: Vector2) -> void:
	middle_shelf = v
	_queue()


func _set_ore(v: Vector2) -> void:
	ore_shelf = v
	_queue()


func _set_ore_height(v: float) -> void:
	ore_height = v
	_queue()


func _set_slope(v: Vector2) -> void:
	slope = v
	_queue()


func _set_roughness(v: float) -> void:
	roughness = v
	_queue()


func _set_seed(v: int) -> void:
	shape_seed = v
	_queue()
