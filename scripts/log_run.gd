class_name LogRun
extends Node3D
## The river's part in act 1. A jam of logs holds it back at the edge of the bluff. When
## its key log is cut, water falls again, fills the stream and turns the wheel, and logs
## float down to the sawmill. Felled trees go the same way.

signal broke
signal arrived(count: int)

## Seconds from the first drop over the edge until the wheel turns.
const TO_THE_WHEEL := 7.0
const JAM := Vector3(-62.8, 19.3, -87.0)
const KEY := Vector3(-57.6, 20.1, -89.4)
const TREES: Array[Vector2] = [Vector2(-22.4, -142.0), Vector2(-37.4, -126.6), Vector2(-43.0, -118.4), Vector2(-49.2, -108.0), Vector2(-52.0, -99.4)]
## Where the logs come to rest, in front of the saw.
const BED := Vector3(-45.6, 0, -50)

var land: BasinLand
var free := false
## Logs that wait at the saw.
var stock := 0
var wheel := Node3D.new()

var _path := Curve3D.new()
var _floating: Array[Dictionary] = []
var _stack: Array[Node3D] = []
var _jam := Node3D.new()
var _held := 0
var _turning := 0.0
var _trees: Array[Node3D] = []
var _key: Node3D
var _creak: AudioStreamPlayer3D


func build() -> void:
	_make_path()
	_make_jam()
	_make_wheel()
	for spot in TREES:
		_plant(spot)
	land.fall.scale = Vector3(1, 0.001, 1)
	land.fall.hide()
	_paint(land.stream_water).set_shader_parameter(&"front", 0.0)
	land.pool_water.position.y = 0.98


func _paint(part: MeshInstance3D) -> ShaderMaterial:
	return part.material_override as ShaderMaterial


func _make_path() -> void:
	_path.bake_interval = 0.5
	for p in BasinPlan.smooth_flat(BasinPlan.RIVER, 5.0):
		if p.y < -88.0:
			_path.add_point(Vector3(p.x, BasinPlan.RIVER_LEVEL, p.y))
	for p: Vector3 in [Vector3(-63, 19.2, -84.5), Vector3(-63, 17.0, -80.5), Vector3(-62.6, 9.0, -78.5), Vector3(-62, 1.2, -76.5), Vector3(-59, 1.2, -68)]:
		_path.add_point(p)
	for p: Vector3 in [Vector3(-54.5, 1.15, -59), Vector3(-51.2, 1.1, -53), Vector3(-49.6, 1.4, -50.2), Vector3(BED.x, 3.4, BED.z)]:
		_path.add_point(p)


static func log_mesh(seed_value: int, long := 4.4) -> BasinBuilder:
	var made := BasinBuilder.new(seed_value).use(BasinPaint.WOOD, Color(0.45, 0.31, 0.21))
	made.round_beam(Vector3(0, 0, -long / 2.0), Vector3(0, 0, long / 2.0), 0.44, 0.38, 8, Color(0.84, 0.68, 0.44))
	made.round_beam(Vector3(0, 0.3, 0.6), Vector3(0.1, 0.75, 0.8), 0.1, 0.06, 5)
	return made


# --- The jam -----------------------------------------------------------------------------

func _make_jam() -> void:
	add_child(_jam)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in 15:
		var piece := log_mesh(i, rng.randf_range(5.0, 9.5)).part(_jam)
		piece.position = JAM + Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(-0.5, 2.0), rng.randf_range(-3.4, 1.4))
		piece.rotation = Vector3(rng.randf_range(-0.35, 0.35), PI / 2.0 + rng.randf_range(-0.7, 0.7), 0)
	var brush := BasinBuilder.new(5).use(BasinPaint.WOOD, Color(0.36, 0.28, 0.20))
	for i in 34:
		var at := JAM + Vector3(rng.randf_range(-4.2, 4.2), rng.randf_range(0.0, 2.2), rng.randf_range(-3.6, 1.6))
		brush.beam(at, at + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1.0), rng.randf_range(-1, 1)) * 1.6, 0.09)
	brush.part(_jam)
	# The one that holds the rest: pale from the strain, wedged against a rock on the bank.
	var key := Choppable.new()
	key.position = KEY
	key.full_health = 15
	add_child(key)
	key.extra_height = 0.3
	var log := BasinBuilder.new(3).use(BasinPaint.WOOD, Color(0.80, 0.55, 0.30))
	log.round_beam(Vector3(1.3, 0.35, -1.0), Vector3(-5.6, 0.75, 2.2), 0.5, 0.42, 8, Color(0.96, 0.80, 0.52))
	log.use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	log.round_beam(Vector3(-0.35, 0.44, -0.22), Vector3(-0.75, 0.47, -0.05), 0.56, 0.56, 8)
	key.shaky = log.part(key)
	_key = key
	var holder := Node3D.new()
	key.add_child(holder)
	BasinBuilder.solid(holder, [[Vector3(-0.3, 0.3, -0.2), Vector3(3.0, 1.3, 1.2)]])
	key.cut.connect(_break_up.bind(key))


func _break_up(_from: Vector3, key: Node3D) -> void:
	key.queue_free()
	release()


## Lets the river go.
func release() -> void:
	if free:
		return
	free = true
	var stage := get_parent() as Node3D
	Effects.play(stage, JAM, Effects.crack(), 0.5, 8.0)
	Effects.play(stage, JAM, Effects.rumble(), 0.9, 8.0)
	for i in _jam.get_child_count():
		var piece := _jam.get_child(i) as Node3D
		var wait := 0.25 + i * 0.09
		var fall := create_tween()
		fall.tween_interval(wait)
		fall.tween_property(piece, "position", piece.position + Vector3(0, -1.0, 6.0), 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fall.parallel().tween_property(piece, "rotation:x", piece.rotation.x + 1.2, 0.55)
		fall.tween_property(piece, "position", piece.position + Vector3(0, -19.5, 10.0), 1.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fall.parallel().tween_property(piece, "rotation:x", piece.rotation.x + 5.0, 1.3)
		fall.tween_callback(_splash.bind(Vector3(-62, 1.2, -76)))
		fall.tween_callback(piece.queue_free)
	# The water comes after them.
	land.fall.show()
	var pour := create_tween()
	pour.tween_interval(0.5)
	pour.tween_property(land.fall, "scale:y", 1.0, 1.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	pour.parallel().tween_property(land.pool_water, "position:y", land.pool_level + 0.02, 5.0).set_delay(1.0)
	pour.parallel().tween_method(func(far: float) -> void: _paint(land.stream_water).set_shader_parameter(&"front", far), 0.0, 130.0, 16.0).set_delay(1.4)
	pour.tween_callback(func() -> void: _paint(land.stream_water).set_shader_parameter(&"front", 100000.0))
	get_tree().create_timer(TO_THE_WHEEL, false).timeout.connect(func() -> void: create_tween().tween_property(self, "_turning", 1.0, 5.0))
	_add_mist()
	# What is usable of the jam, and trees that lay waiting behind it.
	for i in 3 + _held:
		_launch(_path.get_closest_offset(JAM), 2.0 + i * 1.6)
	_held = 0
	broke.emit()


## Logs at the saw, on their way there and behind the jam.
func logs() -> Array[int]:
	return [stock + (_floating.size() if free else 0), 0 if free else _held + _floating.size()]


## Which of the marked trees have been felled.
func felled() -> Array[int]:
	var gone: Array[int] = []
	for i in _trees.size():
		if not is_instance_valid(_trees[i]) or (_trees[i] as Choppable).health <= 0:
			gone.append(i)
	return gone


## As it was when he left, without the noise.
func restore(is_free: bool, counts: Array, gone: Array) -> void:
	for i: int in gone:
		var tree := _trees[i] as Choppable
		tree.health = 0
		tree.remove_from_group(&"choppable")
		for child in tree.get_children():
			child.queue_free()
		_stump().part(tree)
	_held = counts[1]
	if not is_free:
		return
	free = true
	_key.queue_free()
	_jam.queue_free()
	land.fall.show()
	land.fall.scale.y = 1.0
	land.pool_water.position.y = land.pool_level + 0.02
	_paint(land.stream_water).set_shader_parameter(&"front", 100000.0)
	_turning = 1.0
	_add_mist()
	for i: int in counts[0]:
		var piece := log_mesh(i + 3).part(self)
		piece.position = Vector3(BED.x, BasinPlan.YARD_LEVEL + 0.5, BED.z)
		_stack.append(piece)
	stock = counts[0]
	_arrange()


static func _stump() -> BasinBuilder:
	var stump := BasinBuilder.new(4).use(BasinPaint.WOOD, Color(0.42, 0.30, 0.20))
	stump.round_beam(Vector3.DOWN * 0.3, Vector3.UP * 0.6, 0.36, 0.3, 7, Color(0.95, 0.78, 0.48))
	return stump


func _splash(at: Vector3) -> void:
	Effects.burst(get_parent(), at, Vector3.UP, 22, 6.0, 0.14, Color(0.93, 0.97, 1.0), 1.0)
	Effects.play(get_parent(), at, Effects.boom(), 1.7, -6.0)


func _add_mist() -> void:
	var mist := CPUParticles3D.new()
	mist.mesh = BoxMesh.new()
	(mist.mesh as BoxMesh).size = Vector3.ONE * 0.16
	var foam := StandardMaterial3D.new()
	foam.albedo_color = Color(0.95, 0.98, 1.0)
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.material_override = foam
	mist.amount = 90
	mist.lifetime = 1.5
	mist.position = Vector3(-62.5, 1.3, -79)
	mist.direction = Vector3.UP
	mist.spread = 60.0
	mist.initial_velocity_min = 2.0
	mist.initial_velocity_max = 5.5
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(3.2, 0.2, 1.2)
	mist.set_meta(&"no_look", true)
	add_child(mist)


func _launch(from: float, wait: float) -> void:
	var piece := log_mesh(randi() % 50).part(self)
	piece.hide()
	_floating.append({"node": piece, "at": from, "speed": 2.0, "wait": wait})


func _physics_process(delta: float) -> void:
	wheel.rotation.x += delta * 0.9 * _turning
	if _turning > 0.0 and _creak == null:
		_creak = BasinSounds.hum(wheel.get_parent(), wheel.position, "wheel", -3.0, 6.0, 45.0)
	var length := _path.get_baked_length()
	var over_the_edge := _path.get_closest_offset(Vector3(-63, 17.0, -80.5))
	for log in _floating.duplicate():
		log.wait -= delta
		if log.wait > 0.0:
			continue
		var node := log.node as Node3D
		node.show()
		var before := _path.sample_baked(log.at)
		var steep := _path.sample_baked(minf(log.at + 0.5, length)).y - before.y
		log.speed = move_toward(log.speed, 13.0 if steep < -0.2 else 3.2, (15.0 if steep < -0.2 else 5.0) * delta)
		log.at += log.speed * delta
		if not free and log.at > over_the_edge - 11.0:
			_held += 1
			_floating.erase(log)
			node.position = JAM + Vector3(randf_range(-2.0, 2.0), 0.3, -4.0 - _held * 0.7)
			node.rotation.y = PI / 2.0 + randf_range(-0.4, 0.4)
			node.reparent(_jam)
			continue
		if log.at >= length:
			_floating.erase(log)
			_come_to_rest(node)
			continue
		var at := _path.sample_baked(log.at)
		var way := (_path.sample_baked(minf(log.at + 1.2, length)) - at).normalized()
		node.position = at + Vector3.UP * sin(log.at * 1.3) * 0.06
		if way.length() > 0.5:
			node.basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK) * Basis(Vector3.UP, 0.25 * sin(log.at * 0.12))
		if before.y > 1.6 and at.y <= 1.6 and at.z < -70.0:
			_splash(at)


## The last bit up the slope is best not asked about.
func _come_to_rest(node: Node3D) -> void:
	_stack.append(node)
	stock += 1
	_arrange()
	arrived.emit(stock)
	Effects.play(get_parent(), node.global_position, Effects.bonk(), 0.5, 2.0)


func _arrange() -> void:
	for i in _stack.size():
		var layer := 0 if i < 4 else 1 if i < 7 else 2
		var in_layer: int = i - [0, 4, 7][layer]
		var goal := Vector3(BED.x - 1.0 + in_layer * 0.95 + layer * 0.47, BasinPlan.YARD_LEVEL + 0.5 + layer * 0.8, BED.z)
		create_tween().tween_property(_stack[i], "position", goal, 0.5)
		_stack[i].rotation = Vector3(0, randf_range(-0.05, 0.05), 0)


## One log for the saw. The caller moves it from here on.
func take_log() -> Node3D:
	stock -= 1
	var node: Node3D = _stack.pop_back()
	return node


# --- The wheel ----------------------------------------------------------------------------

func _make_wheel() -> void:
	const RADIUS := 3.3
	wheel.position = Vector3(-49.6, 3.9, -44.6)
	add_child(wheel)
	var wood := BasinBuilder.new(8).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	const SPOKES := 12
	for i in SPOKES:
		var turn := Basis(Vector3.RIGHT, TAU * i / SPOKES)
		for x: float in [-0.75, 0.75]:
			wood.box(Transform3D(turn, turn * Vector3(x, RADIUS / 2.0, 0)), Vector3(0.18, RADIUS, 0.22))
			wood.box(Transform3D(turn, turn * Vector3(x, RADIUS * 0.94, 0)), Vector3(0.16, 0.26, TAU * RADIUS / SPOKES * 0.98))
		wood.use(BasinPaint.WOOD, BasinBuildings.PLANK)
		wood.box(Transform3D(turn, turn * Vector3(0, RADIUS, 0)), Vector3(1.8, 0.8, 0.12))
		wood.use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	wood.round_beam(Vector3(-1.5, 0, 0), Vector3(7.0, 0, 0), 0.24, 0.24, 8)
	wood.round_beam(Vector3(5.6, 0, 0), Vector3(6.2, 0, 0), 0.8, 0.8, 10)
	wood.part(wheel)
	var frame := BasinBuilder.new(9).use(BasinPaint.PALE, BasinBuildings.STONE)
	frame.block(Vector3(-51.3, 1.9, -44.6), Vector3(0.9, 4.6, 1.6))
	frame.block(Vector3(-47.8, 2.4, -44.6), Vector3(0.9, 3.6, 1.6))
	frame.finish(self, "WheelFrame", 4)


# --- Trees that can be felled ---------------------------------------------------------------

func _plant(spot: Vector2) -> void:
	var tree := Choppable.new()
	tree.position = land.on(spot.x, spot.y, -0.1)
	tree.full_health = 15
	add_child(tree)
	_trees.append(tree)
	tree.extra_height = 0.8
	var trunk := MeshInstance3D.new()
	trunk.mesh = BasinPlants.pine(roundi(spot.x), 13.0, 2.5, Color(0.34, 0.47, 0.20), 0.3)
	trunk.material_override = BasinPaint.land()
	trunk.set_meta(&"no_look", true)
	tree.add_child(trunk)
	tree.shaky = trunk
	# A pale notch all round: somebody meant to take these.
	var notch := BasinBuilder.new(2).use(BasinPaint.WOOD, Color(0.98, 0.78, 0.46))
	notch.round_beam(Vector3(0, 0.62, 0), Vector3(0, 0.86, 0), 0.33, 0.33, 7)
	notch.part(trunk)
	var holder := Node3D.new()
	tree.add_child(holder)
	BasinBuilder.solid(holder, [[Vector3(0, 2.0, 0), Vector3(0.6, 4.2, 0.6)]])
	tree.cut.connect(_fell.bind(tree, trunk, holder))


## Towards the river, whoever stands there.
func _fell(_from: Vector3, tree: Node3D, trunk: Node3D, solid: Node3D) -> void:
	solid.queue_free()
	_stump().part(tree)
	var offset := _path.get_closest_offset(tree.position)
	var river := _path.sample_baked(offset)
	var way := ((river - tree.position) * Vector3(1, 0, 1)).normalized()
	var axle := Vector3.UP.cross(way)
	var stage := get_parent() as Node3D
	BasinSounds.play(stage, tree.position + Vector3.UP * 3.0, "tree", 3.0)
	var drop := create_tween()
	drop.tween_method(func(angle: float) -> void: trunk.basis = Basis(axle, angle), 0.0, 1.62, 1.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	drop.tween_callback(func() -> void:
		for i in 5:
			_splash(tree.position + way * (4.0 + i * 2.0) + Vector3.DOWN * 0.5)
		Effects.play(stage, river, Effects.boom(), 0.8, 2.0)
		trunk.queue_free()
		_launch(offset, 0.0))
