@tool
class_name MineHall
extends Node3D
## A cavern held up by timber. Change the numbers in the Inspector and it rebuilds.

const WOOD := Color(0.46, 0.31, 0.19)
const WOOD_TOP := Color(0.56, 0.40, 0.25)

## Width, height and length in metres.
@export var hall_size := Vector3(28.0, 8.5, 38.0): set = _set_hall_size
@export_range(0.0, 1.5) var roughness := 0.7: set = _set_roughness
@export var shape_seed := 5: set = _set_seed
@export_group("Timber")
## Distance between the two rows of columns, and between columns in a row.
@export var column_spacing := Vector2(12.0, 7.5): set = _set_spacing
@export_range(0.2, 1.0) var column_thickness := 0.5: set = _set_thickness
@export var beam_height := 4.9: set = _set_beam_height

var _queued := false


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	_queued = false
	_build_rock()
	_build_timber()


func _build_rock() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var columns := 36
	# Rings from the middle of the floor, out, up the walls and in along the ceiling:
	# x = share of full width, y = share of full height.
	var profile: Array[Vector2] = [Vector2(0.35, 0), Vector2(0.7, 0), Vector2(1, 0), Vector2(1.03, 0.28),
			Vector2(1.0, 0.58), Vector2(0.84, 0.84), Vector2(0.45, 1.0)]
	var rings: Array[PackedVector3Array] = []
	for k in profile.size():
		var ring := PackedVector3Array()
		for i in columns:
			var a := TAU * (i + 0.5 * (k % 2)) / columns
			var c := cos(a)
			var s := sin(a)
			# A rectangle with well-rounded corners.
			var r := pow(pow(absf(c) / (hall_size.x / 2), 5.0) + pow(absf(s) / (hall_size.z / 2), 5.0), -0.2)
			var p := Vector3(c * r * profile[k].x, hall_size.y * profile[k].y, s * r * profile[k].x)
			if k > 2:
				p += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * roughness
			elif k < 2:
				p.y += rng.randf_range(-0.05, 0.05)
			ring.append(p)
		rings.append(ring)

	var builder := FacetBuilder.new(shape_seed)
	builder.side_color = Color(0.33, 0.34, 0.42)
	builder.top_color = Color(0.40, 0.38, 0.40)
	var middle := Vector3(0, hall_size.y * 0.5, 0)
	var top := Vector3(0, hall_size.y * 1.03, 0)
	for i in columns:
		var j := (i + 1) % columns
		builder.tri(rings[0][i], rings[0][j], Vector3.ZERO, Vector3.UP)
		builder.tri(rings[-1][i], rings[-1][j], top, Vector3.DOWN)
		for k in rings.size() - 1:
			var a := rings[k][i]
			var b := rings[k][j]
			var c := rings[k + 1][j]
			var d := rings[k + 1][i]
			var inward := middle - (a + c) / 2.0
			if k % 2 == 0:
				builder.tri(a, b, d, inward)
				builder.tri(b, c, d, inward)
			else:
				builder.tri(a, b, c, inward)
				builder.tri(a, c, d, inward)
	builder.commit(self)


func _build_timber() -> void:
	var timber := get_node_or_null(^"Timber") as Node3D
	if timber == null:
		timber = Node3D.new()
		timber.name = "Timber"
		timber.add_to_group(&"no_climb")
		add_child(timber, false, Node.INTERNAL_MODE_BACK)
	var builder := FacetBuilder.new(shape_seed)
	builder.side_color = WOOD
	builder.top_color = WOOD_TOP
	var t := column_thickness
	var half := column_spacing.x / 2.0
	var count := maxi(1, int((hall_size.z - 6.0) / column_spacing.y))
	var first := -(count - 1) * column_spacing.y / 2.0
	for i in count:
		var z := first + i * column_spacing.y
		for x: float in [-half, half]:
			_beam(builder, Vector3(x, -0.2, z), Vector3(x, beam_height, z), t)
			_beam(builder, Vector3(x, 0.0, z), Vector3(x, 0.35, z), t * 1.5)
			# Props up to the roof, and braces towards the middle and along the row.
			_beam(builder, Vector3(x, beam_height, z), Vector3(x, hall_size.y, z), t * 0.7)
			var inward := -signf(x) * 1.5
			_beam(builder, Vector3(x, beam_height - 1.5, z), Vector3(x + inward, beam_height, z), t * 0.5)
			for along: float in [-1.4, 1.4]:
				_beam(builder, Vector3(x, beam_height - 1.4, z), Vector3(x, beam_height, z + along), t * 0.45)
		_beam(builder, Vector3(-hall_size.x / 2, beam_height + t * 0.4, z), Vector3(hall_size.x / 2, beam_height + t * 0.4, z), t * 0.9)
	for x: float in [-half, half]:
		_beam(builder, Vector3(x, beam_height + t * 1.2, first - 2.5), Vector3(x, beam_height + t * 1.2, -first + 2.5), t * 0.8)
	# Layer 3: solid for the dwarf and spiders, but the camera passes through.
	builder.commit(timber, 4)


func _beam(builder: FacetBuilder, from: Vector3, to: Vector3, thickness: float) -> void:
	var along := to - from
	var up := Vector3.BACK if absf(along.normalized().y) > 0.9 else Vector3.UP
	var at := Transform3D(Basis.looking_at(along, up), (from + to) / 2.0)
	builder.box(at, Vector3(thickness, thickness, along.length()))


func _queue() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


func _set_hall_size(v: Vector3) -> void:
	hall_size = v
	_queue()


func _set_roughness(v: float) -> void:
	roughness = v
	_queue()


func _set_seed(v: int) -> void:
	shape_seed = v
	_queue()


func _set_spacing(v: Vector2) -> void:
	column_spacing = v
	_queue()


func _set_thickness(v: float) -> void:
	column_thickness = v
	_queue()


func _set_beam_height(v: float) -> void:
	beam_height = v
	_queue()
