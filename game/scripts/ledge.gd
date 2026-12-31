@tool
class_name Ledge
extends Path3D
## A walkable rock shelf. The path is its outer lip: drag the path points in the
## editor and the rock follows. The mountain is on the left of the path direction.

@export_range(0.5, 10.0) var width := 3.4: set = _set_width
## How far the rock face continues down below the lip.
@export_range(1.0, 100.0) var face_depth := 80.0: set = _set_depth
## Inward pull per metre of depth, further down the face.
@export_range(0.0, 0.35) var taper := 0.22: set = _set_taper
## Inward pull right from the lip. High values turn the shelf into a bulge that
## melts into the wall, which can be climbed from below.
@export_range(0.0, 0.6) var undercut := 0.04: set = _set_undercut
@export_range(0.0, 1.5) var roughness := 0.45: set = _set_roughness
@export var shape_seed := 1: set = _set_seed

## How far the shelf is buried in the mountain, to hide the seam.
const EMBED := 5.0
const FACET := 3.0

var _queued := false


func _ready() -> void:
	curve_changed.connect(_queue)
	rebuild()


func rebuild() -> void:
	_queued = false
	if curve == null or curve.point_count < 2:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var length := curve.get_baked_length()
	var sections := maxi(1, roundi(length / FACET))
	var rows := maxi(1, roundi(face_depth / 8.0))
	var outer: Array[PackedVector3Array] = []
	var inner: Array[PackedVector3Array] = []
	var inwards := PackedVector3Array()
	for s in sections + 1:
		var offset := length * s / sections
		var lip := curve.sample_baked(offset)
		var ahead := curve.sample_baked(minf(offset + 0.3, length))
		var behind := curve.sample_baked(maxf(offset - 0.3, 0.0))
		var tangent := ahead - behind
		tangent.y = 0.0
		var inward := Vector3.UP.cross(tangent.normalized())
		inwards.append(inward)
		var outer_column := PackedVector3Array()
		var inner_column := PackedVector3Array()
		for r in rows + 1:
			var depth := face_depth * r / rows
			var pull := depth * undercut + maxf(depth - 6.0, 0.0) * taper
			var jitter := rng.randf_range(-1.0, 1.0) * roughness
			outer_column.append(lip + inward * (pull + jitter) + Vector3.DOWN * depth)
			inner_column.append(lip + inward * (pull + width + EMBED) + Vector3.DOWN * depth)
		outer.append(outer_column)
		inner.append(inner_column)

	var builder := FacetBuilder.new(shape_seed)
	for s in sections:
		var out := -(inwards[s] + inwards[s + 1])
		builder.quad(outer[s][0], outer[s + 1][0], inner[s + 1][0], inner[s][0], Vector3.UP)
		builder.quad(outer[s][rows], outer[s + 1][rows], inner[s + 1][rows], inner[s][rows], Vector3.DOWN)
		for r in rows:
			if (s + r) % 2 == 0:
				builder.quad(outer[s][r], outer[s + 1][r], outer[s + 1][r + 1], outer[s][r + 1], out)
			else:
				builder.quad(outer[s + 1][r], outer[s + 1][r + 1], outer[s][r + 1], outer[s][r], out)
	for r in rows:
		var start_out := Vector3.UP.cross(inwards[0])
		builder.quad(outer[0][r], inner[0][r], inner[0][r + 1], outer[0][r + 1], start_out)
		var end_out := -Vector3.UP.cross(inwards[sections])
		builder.quad(outer[sections][r], inner[sections][r], inner[sections][r + 1], outer[sections][r + 1], end_out)
	builder.commit(self)


func _queue() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


func _set_width(v: float) -> void:
	width = v
	_queue()


func _set_depth(v: float) -> void:
	face_depth = v
	_queue()


func _set_taper(v: float) -> void:
	taper = v
	_queue()


func _set_undercut(v: float) -> void:
	undercut = v
	_queue()


func _set_roughness(v: float) -> void:
	roughness = v
	_queue()


func _set_seed(v: int) -> void:
	shape_seed = v
	_queue()
