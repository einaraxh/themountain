@tool
class_name Cliff
extends Node3D
## The main mountain body: a jagged column that rises to a peak and narrows
## (or flares) below the play area. Change any value in the Inspector and the
## rock rebuilds.

@export var radius := 42.0: set = _set_radius
@export var shape_seed := 7: set = _set_seed
## Size of one rock facet in metres, across and up.
@export var facet_size := Vector2(4.6, 9.0): set = _set_facet
## How far facets stick out or sink in.
@export_range(0.0, 3.0) var roughness := 1.2: set = _set_roughness
## How far the wall leans back per metre climbed.
@export_range(0.0, 0.5) var lean := 0.1: set = _set_lean
## Below this height the base starts to taper.
@export var taper_start := -6.0: set = _set_taper_start
## Metres the base pulls inward per metre of depth. Negative flares outward.
@export_range(-0.5, 0.35) var base_taper := 0.22: set = _set_taper
@export_group("Chasm")
## Where the cliff is cut open, in degrees around the mountain.
@export var chasm_center := -2.5: set = _set_chasm_center
@export var chasm_width := 11.0: set = _set_chasm_width
@export var chasm_depth := 3.0: set = _set_chasm_depth
@export_group("")
@export var bottom := -120.0
@export var top := 130.0

var _queued := false


func _ready() -> void:
	rebuild()


## Radius of the smooth wall (before roughness) at height y.
func radius_at(y: float) -> float:
	var r := radius - y * lean
	if y < taper_start:
		r = radius - taper_start * lean - (taper_start - y) * base_taper
	var peak := clampf((y - 55.0) / (top - 55.0), 0.0, 1.0)
	return maxf(r * (1.0 - peak * peak), 0.5)


## World-style position on the mountain. `degrees` grows in the walking direction.
static func polar(degrees: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(cos(a) * r, y, -sin(a) * r)


func rebuild() -> void:
	_queued = false
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var columns := int(TAU * radius / facet_size.x)
	var rows := int((top - bottom) / facet_size.y)
	var grid: Array[PackedVector3Array] = []
	for row in rows + 1:
		var line := PackedVector3Array()
		for column in columns:
			var y := lerpf(bottom, top, float(row) / rows) + rng.randf_range(-0.25, 0.25) * facet_size.y
			var degrees := (column + 0.5 * (row % 2) + rng.randf_range(-0.2, 0.2)) * 360.0 / columns
			var cut := smoothstep(chasm_width, chasm_width * 0.4, absf(wrapf(degrees - chasm_center, -180.0, 180.0)))
			line.append(polar(degrees, radius_at(y) - cut * chasm_depth + rng.randf_range(-1.0, 1.0) * roughness, y))
		grid.append(line)
	var builder := FacetBuilder.new(shape_seed)
	for row in rows:
		for column in columns:
			var next := (column + 1) % columns
			var a := grid[row][column]
			var out := Vector3(a.x, 0.0, a.z)
			if row % 2 == 0:
				builder.tri(a, grid[row][next], grid[row + 1][column], out)
				builder.tri(grid[row][next], grid[row + 1][next], grid[row + 1][column], out)
			else:
				builder.tri(a, grid[row][next], grid[row + 1][next], out)
				builder.tri(a, grid[row + 1][next], grid[row + 1][column], out)
	builder.commit(self)


func _queue() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


func _set_radius(v: float) -> void:
	radius = v
	_queue()


func _set_seed(v: int) -> void:
	shape_seed = v
	_queue()


func _set_facet(v: Vector2) -> void:
	facet_size = v
	_queue()


func _set_roughness(v: float) -> void:
	roughness = v
	_queue()


func _set_lean(v: float) -> void:
	lean = v
	_queue()


func _set_taper_start(v: float) -> void:
	taper_start = v
	_queue()


func _set_taper(v: float) -> void:
	base_taper = v
	_queue()


func _set_chasm_center(v: float) -> void:
	chasm_center = v
	_queue()


func _set_chasm_width(v: float) -> void:
	chasm_width = v
	_queue()


func _set_chasm_depth(v: float) -> void:
	chasm_depth = v
	_queue()
