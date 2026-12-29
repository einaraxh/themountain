class_name SpiderWeb
extends Choppable
## A web across the way. It faces along Z, and one or two strikes bring it down.

var size := Vector2(5.0, 4.0)


func _init(at := Vector3.ZERO, turn := 0.0, how_big := Vector2(5.0, 4.0)) -> void:
	position = at
	rotation.y = turn
	size = how_big
	full_health = 10
	soft = true
	chips = Color(0.93, 0.94, 0.97)


func _ready() -> void:
	super()
	extra_height = 0.6
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(position.x * 7.0 + position.z)
	var threads := BasinBuilder.new(2).use(BasinPaint.SNOW, Color(0.90, 0.92, 0.96))
	var middle := Vector3(rng.randf_range(-0.4, 0.4), size.y * 0.5, 0)
	var ends: Array[Vector3] = []
	const RAYS := 11
	for i in RAYS:
		var way := Vector2.from_angle(TAU * i / RAYS + rng.randf_range(-0.15, 0.15))
		var reach := minf(size.x / 2.0 / maxf(absf(way.x), 0.01), size.y / 2.0 / maxf(absf(way.y), 0.01))
		ends.append(middle + Vector3(way.x * reach, way.y * reach, rng.randf_range(-0.15, 0.15)))
		threads.beam(middle, ends[i], 0.05)
	for ring in 6:
		var share := (ring + 1.0) / 6.6
		for i in RAYS:
			if rng.randf() < 0.1:
				continue
			var a := middle.lerp(ends[i], share)
			var b := middle.lerp(ends[(i + 1) % RAYS], share)
			var sag := (a + b) / 2.0 + (middle - (a + b) / 2.0) * 0.12
			threads.beam(a, sag, 0.035)
			threads.beam(sag, b, 0.035)
	shaky = threads.part(self)
	var holder := Node3D.new()
	add_child(holder)
	BasinBuilder.solid(holder, [[Vector3(0, size.y / 2.0, 0), Vector3(size.x, size.y, 0.3)]])


func _come_apart(from: Vector3) -> void:
	var stage := get_tree().current_scene as Node3D
	for i in 5:
		Effects.burst(stage, global_position + global_basis * Vector3(randf_range(-0.4, 0.4) * size.x, randf_range(0.1, 0.9) * size.y, 0), global_position - from, 10, 2.0, 0.05, chips, 1.4)
	queue_free()
