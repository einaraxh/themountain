class_name BasinBuildings
extends Node3D
## What the clan left behind in act 1: the gate and its hall, the sawmill, the jetty with
## the wreck, the lanterns that lead up the terraces and the docks of the lift.

const STONE := Color(0.50, 0.50, 0.55)
const STONE_DARK := Color(0.36, 0.37, 0.44)
const TIMBER := Color(0.47, 0.34, 0.24)
const PLANK := Color(0.62, 0.48, 0.33)
const OLD := Color(0.50, 0.46, 0.42)
const IRON := Color(0.27, 0.27, 0.32)
const RUST := Color(0.55, 0.32, 0.20)
const BRASS := Color(0.85, 0.63, 0.22)
const GLOW := Color(1.0, 0.68, 0.30)

## Where a warm light shows the way.
const LANTERNS: Array[Vector2] = [Vector2(31, -63), Vector2(38, -70), Vector2(41, -51), Vector2(48, -32.5), Vector2(66, -45), Vector2(72, -49), Vector2(86, -40), Vector2(98, -45), Vector2(103, -56),
		Vector2(110, -45), Vector2(117.5, -26), Vector2(122.6, -26), Vector2(117.5, -10), Vector2(116, 3), Vector2(123, -8.5), Vector2(143, -3), Vector2(140, 4), Vector2(140, 14), Vector2(-26, -92), Vector2(-16, -92), Vector2(-16, -4)]

var land: BasinLand
var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 3
	_build_gate()
	_build_hall()
	_build_mill()
	_build_jetty()
	_build_wreck()
	_build_ruins()
	_build_docks()
	_build_niche()
	for at in LANTERNS:
		_lantern(land.on(at.x, at.y))


func _start(what := BasinPaint.PALE, color := STONE) -> BasinBuilder:
	return BasinBuilder.new(_rng.randi() % 1000).use(what, color)


## A stone shaft in steps: wide at the foot and at the top.
func _pillar(into: BasinBuilder, foot: Vector3, wide: float, tall: float) -> void:
	into.block(foot + Vector3.UP * wide * 0.3, Vector3(wide * 1.5, wide * 0.6, wide * 1.5))
	into.block(foot + Vector3.UP * wide * 0.75, Vector3(wide * 1.24, wide * 0.3, wide * 1.24))
	into.block(foot + Vector3.UP * tall / 2.0, Vector3(wide, tall, wide))
	into.block(foot + Vector3.UP * (tall - wide * 0.7), Vector3(wide * 1.24, wide * 0.3, wide * 1.24))
	into.block(foot + Vector3.UP * (tall - wide * 0.28), Vector3(wide * 1.5, wide * 0.56, wide * 1.5))


# --- The gate ---------------------------------------------------------------------------

func _build_gate() -> void:
	var hall := BasinPlan.HALL
	var x := hall.get_center().x
	var floor_y := BasinPlan.HALL_FLOOR
	var top := floor_y + BasinPlan.HALL_HIGH
	var front := hall.end.y
	# Rock over the hall, with grass on it.
	var lid := _start(BasinPaint.ROCK, BasinLand.DARK_WARM).use(BasinPaint.ROCK, BasinLand.DARK_WARM, BasinPlan.grass(0.12), BasinPaint.GRASS)
	lid.block(Vector3(x, (top + 20.03) / 2.0, hall.get_center().y - 0.3), Vector3(hall.size.x + 1.6, 20.03 - top, hall.size.y + 1.2))
	lid.finish(self, "Lid")
	var gate := _start()
	for side: float in [-1.0, 1.0]:
		_pillar(gate, Vector3(x + side * 8.2, floor_y - 1.0, front + 1.6), 3.0, 15.4)
		_pillar(gate, Vector3(x + side * 5.6, floor_y - 1.0, front + 0.4), 1.5, 13.0)
		gate.use(BasinPaint.PALE, STONE_DARK)
		gate.block(Vector3(x + side * 8.2, floor_y + 6.5, front + 3.15), Vector3(1.0, 7.0, 0.3))
		gate.use(BasinPaint.PALE, STONE)
	gate.block(Vector3(x, top - 0.6, front + 1.2), Vector3(17.0, 3.0, 3.4))
	gate.block(Vector3(x, top + 1.5, front + 1.6), Vector3(21.4, 1.4, 4.6))
	gate.block(Vector3(x, top + 2.8, front + 1.5), Vector3(14.0, 1.3, 3.8))
	gate.block(Vector3(x, top + 4.0, front + 1.4), Vector3(7.4, 1.3, 3.0))
	gate.use(BasinPaint.PALE, STONE_DARK)
	for i in 7: # Zigzags along the lintel.
		gate.box(Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(x + (i - 3) * 2.1, top - 0.5, front + 2.9)), Vector3(1.05, 1.05, 0.3))
	# Broad steps up to it.
	gate.use(BasinPaint.PALE, STONE.darkened(0.08))
	for i in 3:
		gate.block(Vector3(x, floor_y - 0.42 + i * 0.16, front + 5.4 - i * 0.9), Vector3(15.0 - i * 0.6, 0.5, 5.0))
	gate.finish(self, "Gate")
	# The clan's mark, in brass: a lamp under a peak.
	var mark := _start(BasinPaint.PALE, BRASS)
	mark.use(BasinPaint.PALE, BRASS, BRASS.lightened(0.2))
	mark.beam(Vector3(x - 1.5, top + 3.2, front + 3.5), Vector3(x, top + 5.0, front + 3.5), 0.26)
	mark.beam(Vector3(x + 1.5, top + 3.2, front + 3.5), Vector3(x, top + 5.0, front + 3.5), 0.26)
	mark.finish(self, "Mark", 0)
	glow(self, Vector3(x, top + 3.5, front + 3.45), Vector3(0.6, 0.75, 0.3))
	# One door stands open, the other fell long ago.
	_door(Transform3D(Basis(Vector3.UP, -1.25), Vector3(x - 5.0, floor_y, front - 0.4)))
	_door(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI / 2.0 - 0.05), Vector3(x + 0.6, floor_y + 0.38, front - 10.6)))
	_statue(Vector2(x - 14.5, front + 6.5), 0.25, 0.0)
	_statue(Vector2(x + 14.5, front + 6.0), -0.3, 0.16)


## A leaf of the gate, hinged on its left edge.
func _door(at: Transform3D) -> void:
	var door := Node3D.new()
	door.transform = at
	add_child(door)
	var wood := _start(BasinPaint.WOOD, TIMBER.darkened(0.1))
	for i in 5:
		wood.block(Vector3(0.5 + i * 0.98, 5.1, 0), Vector3(0.94, 10.2 - 0.25 * absf(i - 2.0), 0.42))
	wood.use(BasinPaint.PALE, IRON)
	for y: float in [1.2, 5.0, 8.8]:
		wood.block(Vector3(2.45, y, 0), Vector3(5.0, 0.5, 0.56))
	for i in 5:
		for y: float in [1.2, 5.0, 8.8]:
			wood.block(Vector3(0.5 + i * 0.98, y, 0), Vector3(0.2, 0.2, 0.7), PI / 4.0)
	wood.finish(door, "Leaf")


## The dwarf himself in stone, eight times life size or so.
func _statue(p: Vector2, turn: float, tilt: float) -> void:
	var figure := (preload("res://scenes/dwarf.tscn") as PackedScene).instantiate() as DwarfFigure
	figure.steel = STONE.darkened(0.1)
	figure.hair = STONE.lightened(0.05)
	figure.brow = STONE_DARK
	figure.skin = Color(0.40, 0.53, 0.60) # The nose gets some red in it, which makes that grey.
	figure.tunic = STONE.darkened(0.05)
	figure.leather = STONE_DARK
	figure.brass = STONE.lightened(0.12)
	figure.wool = STONE_DARK
	figure.helmet = true
	var foot := land.on(p.x, p.y)
	figure.transform = Transform3D(Basis(Vector3.UP, PI + turn) * Basis(Vector3.BACK, tilt), foot + Vector3.UP * (4.8 if tilt == 0.0 else 3.7)).scaled_local(Vector3.ONE * 6.2)
	add_child(figure)
	var base := _start()
	if tilt == 0.0:
		base.block(foot + Vector3.UP * 0.3, Vector3(6.2, 1.8, 6.0), turn)
	base.block(foot + Vector3.UP * 0.0, Vector3(7.4, 1.0, 7.2), turn + tilt)
	base.finish(self, "Plinth")
	var holder := Node3D.new()
	add_child(holder)
	BasinBuilder.solid(holder, [[foot + Vector3.UP * 5.0, Vector3(4.2, 9.0, 3.6)]], 1)


func _build_hall() -> void:
	var hall := BasinPlan.HALL
	var y := BasinPlan.HALL_FLOOR
	var x := hall.get_center().x
	var inside := _start()
	inside.open_at = func(at: Vector3) -> float: return lerpf(0.34, 0.85, smoothstep(hall.position.y + 6.0, hall.end.y + 1.0, at.z))
	for z: float in [-104.0, -112.0, -119.5]:
		for side: float in [-1.0, 1.0]:
			_pillar(inside, Vector3(x + side * 5.6, y, z), 1.5, BasinPlan.HALL_HIGH)
	for z: float in [-104.0, -112.0, -119.5]:
		inside.block(Vector3(x, y + 11.3, z), Vector3(17.6, 1.3, 1.3))
	# At the far end a raised floor with the anvil on it.
	inside.block(Vector3(x, y + 0.2, -121.2), Vector3(11.0, 0.4, 5.4))
	inside.block(Vector3(x, y + 0.4, -121.8), Vector3(9.0, 0.4, 4.2))
	inside.use(BasinPaint.PALE, STONE_DARK)
	inside.block(Vector3(x, y + 5.5, -123.7), Vector3(7.0, 9.0, 0.7))
	inside.use(BasinPaint.PALE, IRON.lightened(0.12))
	inside.box(Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(x, y + 6.0, -123.3)), Vector3(3.2, 3.2, 0.5))
	inside.finish(self, "Hall")
	for z: float in [-107.0, -117.0]:
		for side: float in [-1.0, 1.0]:
			_brazier(Vector3(x + side * 7.6, y, z))
	for z: float in [-103.0, -118.0]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.66, 0.36)
		light.light_energy = 2.2
		light.omni_range = 17.0
		light.position = Vector3(x, y + 5.0, z)
		add_child(light)


func _brazier(at: Vector3) -> void:
	var iron := _start(BasinPaint.PALE, IRON)
	iron.round_beam(at, at + Vector3.UP * 1.0, 0.14, 0.14, 6)
	iron.round_beam(at + Vector3.UP * 0.95, at + Vector3.UP * 1.4, 0.3, 0.55, 8)
	iron.finish(self, "Brazier", 0)
	glow(self, at + Vector3.UP * 1.45, Vector3(0.6, 0.35, 0.6))


## A bright block that needs no light: fire, glass and coals.
static func glow(parent: Node3D, at: Vector3, size: Vector3, color := GLOW) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = size
	part.position = at
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	paint.disable_fog = true
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta(&"no_look", true)
	parent.add_child(part)
	return part


## A stone post with a lit window in its head.
func _lantern(foot: Vector3) -> void:
	var post := _start()
	var turn := _rng.randf_range(-0.2, 0.2)
	post.block(foot + Vector3.UP * 0.1, Vector3(0.9, 0.5, 0.9), turn)
	post.block(foot + Vector3.UP * 1.0, Vector3(0.5, 1.7, 0.5), turn)
	post.block(foot + Vector3.UP * 1.9, Vector3(0.78, 0.16, 0.78), turn)
	post.block(foot + Vector3.UP * 2.62, Vector3(0.9, 0.2, 0.9), turn)
	post.block(foot + Vector3.UP * 2.8, Vector3(0.5, 0.2, 0.5), turn)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		post.block(foot + Vector3.UP * 2.25 + Vector3(corner.x * 0.27, 0, corner.y * 0.27).rotated(Vector3.UP, turn), Vector3(0.12, 0.6, 0.12), turn)
	post.finish(self, "Lantern", 4)
	glow(self, foot + Vector3.UP * 2.24, Vector3(0.42, 0.52, 0.42)).rotation.y = turn


# --- The sawmill --------------------------------------------------------------------------

func _build_mill() -> void:
	var y := BasinPlan.YARD_LEVEL
	var middle := BasinPlan.YARD
	var frame := _start(BasinPaint.WOOD, TIMBER)
	var end := Color(0.70, 0.56, 0.38)
	const EAVES := 7.0
	const RIDGE := 13.5
	var xs: Array[float] = [-13.0, -4.4, 4.4, 13.0]
	for dx in xs:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(middle.x + dx, y - 0.6, middle.y + side * 8.0)
			frame.use(BasinPaint.PALE, STONE)
			frame.block(foot + Vector3.UP * 0.75, Vector3(2.3, 1.3, 2.3))
			frame.use(BasinPaint.WOOD, TIMBER)
			frame.round_beam(foot + Vector3.UP * 1.3, foot + Vector3.UP * (EAVES + 0.6), 0.82, 0.66, 8)
			frame.beam(foot + Vector3(0, EAVES - 1.8, 0), foot + Vector3(0, EAVES + 1.0, -side * 2.8), 0.42)
		var left := Vector3(middle.x + dx, y + EAVES, middle.y - 9.6)
		var right := Vector3(middle.x + dx, y + EAVES, middle.y + 9.6)
		var peak := Vector3(middle.x + dx, y + RIDGE - 0.5, middle.y)
		frame.beam(left, right, 0.62, 0.8)
		frame.beam(left, peak, 0.5, 0.6)
		frame.beam(right, peak, 0.5, 0.6)
		frame.beam(Vector3(middle.x + dx, y + EAVES, middle.y), peak, 0.5)
	for side: float in [-1.0, 1.0]:
		frame.round_beam(Vector3(middle.x - 15.5, y + EAVES + 0.4, middle.y + side * 8.0), Vector3(middle.x + 15.5, y + EAVES + 0.4, middle.y + side * 8.0), 0.45, 0.45, 7, end)
	frame.round_beam(Vector3(middle.x - 16.2, y + RIDGE - 0.4, middle.y), Vector3(middle.x + 16.2, y + RIDGE - 0.4, middle.y), 0.5, 0.5, 7, end)
	# Crossed beams at both ends, like horns.
	for dx: float in [-15.6, 15.6]:
		for side: float in [-1.0, 1.0]:
			frame.beam(Vector3(middle.x + dx, y + EAVES - 0.6, middle.y + side * 10.6), Vector3(middle.x + dx, y + RIDGE + 1.9, middle.y - side * 2.0), 0.36, 0.7)
	frame.finish(self, "MillFrame", 4)
	# The roof: rows of thick shingles, some of them gone.
	var roof := _start(BasinPaint.WOOD, Color(0.42, 0.33, 0.30))
	for side: float in [-1.0, 1.0]:
		for row in 7:
			for k in 15:
				var hole := BasinPlan.noise(k * 13.0 + side * 60.0, row * 17.0) > 0.2 and row > 0
				if hole:
					continue
				var share := (row + 0.5) / 7.0
				var at := Vector3(middle.x - 14.6 + k * 2.08, y + lerpf(EAVES + 0.55, RIDGE + 0.35, share), middle.y + side * lerpf(10.1, 0.5, share))
				var tone := Color(0.42, 0.33, 0.30).lerp(Color(0.50, 0.36, 0.26), _rng.randf())
				if _rng.randf() < 0.22:
					tone = Color(0.36, 0.46, 0.22) # Moss.
				roof.use(BasinPaint.WOOD, tone.darkened(0.2), tone)
				roof.box(Transform3D(Basis(Vector3.RIGHT, side * 0.56 + _rng.randf_range(-0.03, 0.05)) * Basis(Vector3.UP, _rng.randf_range(-0.03, 0.03)), at), Vector3(2.02, 0.24, 1.95))
	roof.open = 0.9
	roof.finish(self, "MillRoof", 0)
	# The bench the logs run along.
	var bench := _start(BasinPaint.WOOD, OLD)
	for z: float in [-0.95, 0.95]:
		bench.block(Vector3(middle.x - 3.5, y + 0.95, middle.y + z), Vector3(15.0, 0.42, 0.42))
	for i in 6:
		bench.block(Vector3(middle.x - 10.0 + i * 2.6, y + 0.38, middle.y), Vector3(0.45, 0.8, 2.5))
	bench.finish(self, "SawBench", 4)
	var bed := _start(BasinPaint.WOOD, OLD)
	for z: float in [-2.6, 2.6]: # The slope the logs come up from the stream.
		bed.beam(Vector3(middle.x - 18.5, 1.4, middle.y + z), Vector3(middle.x - 11.6, y + 1.0, middle.y + z), 0.4)
	bed.finish(self, "LogSlope", 4)
	# A high ramp of timber where cut logs waited for the cart.
	var ramp := _start(BasinPaint.WOOD, OLD)
	for z: float in [-3.6, -1.2, 1.2, 3.6]:
		ramp.beam(Vector3(middle.x + 28.0, y + 4.1, middle.y + z), Vector3(middle.x + 17.0, y + 0.1, middle.y + z), 0.5, 0.6)
	for i in 9:
		var share := i / 8.0
		ramp.block(Vector3(middle.x, y, middle.y) + Vector3(lerpf(28.0, 17.6, share), lerpf(4.4, 0.55, share), 0), Vector3(1.2, 0.18, 8.0))
	for z: float in [-3.4, 3.4]:
		ramp.block(Vector3(middle.x + 27.6, y + 1.8, middle.y + z), Vector3(0.7, 4.8, 0.7))
		ramp.block(Vector3(middle.x + 23.0, y + 0.9, middle.y + z), Vector3(0.6, 3.0, 0.6))
	ramp.finish(self, "LogRamp", 4)
	# Old boards and sawdust lying about.
	var litter := _start(BasinPaint.WOOD, PLANK)
	for i in 26:
		var p := middle + Vector2(_rng.randf_range(-13, 13), _rng.randf_range(-8, 8))
		if absf(p.y - middle.y) < 2.2:
			continue
		litter.use(BasinPaint.WOOD, PLANK.darkened(_rng.randf_range(0.0, 0.3)))
		litter.block(land.on(p.x, p.y, 0.07), Vector3(_rng.randf_range(1.0, 2.6), 0.1, 0.34), _rng.randf() * PI)
	litter.use(BasinPaint.EARTH, Color(0.80, 0.66, 0.42))
	litter.lump(land.on(middle.x + 1.5, middle.y + 3.6, 0.1), Vector3(1.7, 0.75, 1.4))
	litter.lump(land.on(middle.x - 1.0, middle.y + 3.2, 0.05), Vector3(1.2, 0.5, 1.0))
	litter.finish(self, "Litter", 0)
	for dx: float in [-8.0, 8.0]:
		for side: float in [-1.0, 1.0]:
			glow(self, Vector3(middle.x + dx, y + EAVES - 1.0, middle.y + side * 8.0), Vector3(0.36, 0.5, 0.36))
			var chain := _start(BasinPaint.PALE, IRON)
			chain.block(Vector3(middle.x + dx, y + EAVES - 0.2, middle.y + side * 8.0), Vector3(0.08, 1.2, 0.08))
			chain.finish(self, "Chain", 0)


# --- By the lake --------------------------------------------------------------------------

func _build_jetty() -> void:
	var at := BasinPlan.JETTY
	var wood := _start(BasinPaint.WOOD, OLD)
	for i in 26:
		if i in [15, 19, 20, 23]:
			continue
		wood.use(BasinPaint.WOOD, OLD.lerp(PLANK, _rng.randf() * 0.7))
		wood.block(Vector3(at.x + _rng.randf_range(-0.1, 0.1), at.y, at.z - 5.0 + i * 0.86), Vector3(3.6, 0.16, 0.78), _rng.randf_range(-0.03, 0.03))
	wood.use(BasinPaint.WOOD, TIMBER)
	for i in 5:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(at.x + side * 1.6, -2.6, at.z - 4.0 + i * 5.0)
			wood.round_beam(foot, foot + Vector3.UP * (3.6 + (1.0 if i % 2 == 0 else 0.2)), 0.24, 0.2, 7, PLANK)
	for side: float in [-1.0, 1.0]:
		wood.block(Vector3(at.x + side * 1.3, at.y - 0.22, at.z + 5.5), Vector3(0.3, 0.3, 21.0))
	wood.finish(self, "Jetty", 4)


## A clan boat, on its side in the shallows with its ribs bare.
func _build_wreck() -> void:
	var boat := Node3D.new()
	boat.name = "Wreck"
	boat.transform = Transform3D(Basis(Vector3.UP, 0.45) * Basis(Vector3.BACK, 0.36), Vector3(8.0, 0.15, 6.5))
	add_child(boat)
	var hull := _start(BasinPaint.WOOD, TIMBER)
	const LONG := 15.0
	var width := func(t: float) -> float: return 3.0 * pow(sin(clampf(t, 0.02, 0.98) * PI), 0.55)
	var rim := func(t: float) -> float: return 2.0 + 2.6 * pow(absf(t - 0.5) * 2.0, 2.4)
	for i in 11: # Ribs.
		var t := i / 10.0
		var z := (t - 0.5) * LONG
		for side: float in [-1.0, 1.0]:
			if side > 0.0 and i in [4, 6]:
				continue
			var w: float = width.call(t)
			var h: float = rim.call(t)
			hull.beam(Vector3(0, -0.5, z), Vector3(side * w * 0.72, 0.2, z), 0.26)
			hull.beam(Vector3(side * w * 0.72, 0.2, z), Vector3(side * w, h, z), 0.24)
	hull.beam(Vector3(0, -0.6, -LONG * 0.5), Vector3(0, -0.6, LONG * 0.5), 0.42)
	hull.beam(Vector3(0, -0.6, LONG * 0.5), Vector3(0, 5.6, LONG * 0.58), 0.5)
	hull.beam(Vector3(0, -0.6, -LONG * 0.5), Vector3(0, 5.0, -LONG * 0.56), 0.5)
	for row in 5: # Planks, with a big hole on one side.
		for side: float in [-1.0, 1.0]:
			for i in 10:
				if side > 0.0 and (i in [4, 5, 6] and row > 0 or _rng.randf() < 0.3) or side < 0.0 and row > 2 and _rng.randf() < 0.4:
					continue
				var a := _hull_point(width, rim, i / 10.0, row / 4.0, side, LONG)
				var b := _hull_point(width, rim, (i + 1) / 10.0, row / 4.0, side, LONG)
				hull.use(BasinPaint.WOOD, OLD.lerp(TIMBER, _rng.randf()))
				hull.beam(a, b, 0.14, 0.62)
	hull.use(BasinPaint.WOOD, TIMBER)
	hull.round_beam(Vector3(0, 0, 0.6), Vector3(-1.4, 7.5, 1.0), 0.26, 0.2, 7, PLANK) # A broken mast.
	hull.use(BasinPaint.PALE, Color(0.70, 0.28, 0.20))
	hull.quad(Vector3(-1.2, 7.0, 0.9), Vector3(-0.7, 4.6, 0.8), Vector3(-0.3, 4.4, 3.3), Vector3(-1.0, 6.2, 2.9), Vector3.RIGHT)
	hull.finish(boat, "Hull", 4)


func _hull_point(width: Callable, rim: Callable, t: float, up: float, side: float, long: float) -> Vector3:
	var w: float = width.call(t)
	var h: float = rim.call(t)
	return Vector3(side * w * lerpf(0.76, 1.04, up), lerpf(0.0, h, up), (t - 0.5) * long)


# --- On the terraces -----------------------------------------------------------------------

func _build_ruins() -> void:
	var stone := _start()
	# An arch where the ramp begins, and one on the second terrace.
	_arch(stone, land.on(35.5, -64.5), 0.9, 5.4, 6.2)
	_arch(stone, land.on(90, -47), PI / 2.0, 5.0, 6.8)
	_arch(stone, land.on(141.5, -7), PI / 2.0, 5.2, 6.4)
	# Broken columns, and what fell off them.
	for spot: Vector3 in [Vector3(94, -56, 4.4), Vector3(100, -51, 2.2), Vector3(112, -60, 5.2), Vector3(118, -64, 2.6), Vector3(128, -40, 3.4), Vector3(136, -47, 5.8), Vector3(112, 8, 3.0), Vector3(131, 2, 1.8), Vector3(56, -52, 2.4), Vector3(152, 14, 5.0), Vector3(158, -8, 3.2)]:
		var foot := land.on(spot.x, spot.y, -0.2)
		stone.block(foot + Vector3.UP * 0.25, Vector3(1.7, 0.7, 1.7))
		stone.round_beam(foot + Vector3.UP * 0.5, foot + Vector3.UP * spot.z, 0.6, 0.54, 8)
		if spot.z > 4.0:
			stone.block(foot + Vector3.UP * (spot.z + 0.2), Vector3(1.6, 0.5, 1.6))
		else:
			var way := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
			var lying := land.on(foot.x + way.x * 1.8, foot.z + way.z * 1.8, 0.4)
			stone.round_beam(lying, lying + way * 1.9, 0.55, 0.55, 8)
	stone.finish(self, "Ruins")


func _arch(into: BasinBuilder, middle: Vector3, turn: float, wide: float, tall: float) -> void:
	var across := Vector3.RIGHT.rotated(Vector3.UP, turn)
	for side: float in [-1.0, 1.0]:
		var foot := middle + across * side * wide / 2.0
		foot.y = land.on(foot.x, foot.z).y - 0.6
		into.block(foot + Vector3.UP * 0.6, Vector3(1.7, 1.2, 1.7), turn)
		into.block(foot + Vector3.UP * (tall + 0.6) / 2.0, Vector3(1.15, tall + 0.6, 1.15), turn)
	into.block(middle + Vector3.UP * (tall + 0.4), Vector3(wide + 2.6, 0.95, 1.5), turn)
	into.block(middle + Vector3.UP * (tall + 1.2), Vector3(wide + 0.6, 0.7, 1.2), turn)
	glow(self, middle + Vector3.UP * (tall - 0.35), Vector3(0.4, 0.5, 0.4))


## Both ends of the lift. The upper one stands out against the sky from all over the basin.
func _build_docks() -> void:
	var low := BasinPlan.LIFT_LOW
	var high := BasinPlan.LIFT_HIGH
	var along := ((low - high) * Vector3(1, 0, 1)).normalized()
	var turn := atan2(along.x, along.z)
	for dock: Array in [[low, 1.0, 9.0], [high, -1.0, 12.0]]:
		var way: Vector3 = along * dock[1]
		var side := way.cross(Vector3.UP)
		var at: Vector3 = dock[0]
		var tall: float = dock[2]
		var frame := _start(BasinPaint.WOOD, TIMBER)
		for k in 8:
			frame.use(BasinPaint.WOOD, PLANK.darkened(_rng.randf_range(0.0, 0.25)))
			frame.block(at + way * (2.75 + k * 0.62) + Vector3.DOWN * 0.1, Vector3(6.0, 0.2, 0.58), turn)
		frame.use(BasinPaint.WOOD, TIMBER)
		for s: float in [-1.0, 1.0]:
			var near := at + way * 3.3 + side * s * 3.5
			var far := at + way * 8.4 + side * s * 3.0
			var head := at + way * 4.0 + side * s * 1.0 + Vector3.UP * tall
			var foot := Vector3(near.x, land.on(near.x, near.z).y - 1.0, near.z)
			if dock[1] < 0.0:
				foot.y = at.y - 5.0
			frame.beam(foot, head, 0.7)
			frame.beam(Vector3(far.x, land.on(far.x, far.z).y - 1.0, far.z), head, 0.6)
			frame.beam(foot.lerp(head, 0.55), Vector3(far.x, at.y, far.z).lerp(head, 0.55), 0.34)
			frame.beam(at + way * 2.8 + side * s * 2.6 + Vector3.DOWN * 0.35, at + way * 7.4 + side * s * 2.6 + Vector3.DOWN * 0.35, 0.36)
		frame.beam(at + way * 4.0 + side * 2.0 + Vector3.UP * tall, at + way * 4.0 - side * 2.0 + Vector3.UP * tall, 0.7)
		frame.beam(at + way * 3.6 + side * 2.6 + Vector3.UP * tall * 0.55, at + way * 3.6 - side * 2.6 + Vector3.UP * tall * 0.55, 0.4)
		frame.finish(self, "Dock", 4)
		glow(self, at + way * 4.0 + Vector3.UP * (tall + 0.75), Vector3(0.7, 0.8, 0.7))


## High up in the western wall, over the rock that will not hold: a door into the mountain
## with light behind it.
func _build_niche() -> void:
	var frame := _start()
	var at := UnstableWall.NICHE
	var out := UnstableWall.OUT
	var side := Vector3.UP.cross(out)
	var turn := atan2(out.x, out.z)
	frame.block(at + out * 0.2 + Vector3.DOWN * 0.35, Vector3(7.6, 0.7, 4.4), turn)
	for s: float in [-1.0, 1.0]:
		frame.block(at + side * s * 2.5 + Vector3.UP * 2.0, Vector3(1.2, 4.2, 1.8), turn)
	frame.block(at + Vector3.UP * 4.4, Vector3(7.0, 1.0, 2.2), turn)
	frame.block(at + Vector3.UP * 5.1, Vector3(4.0, 0.6, 1.8), turn)
	frame.finish(self, "Niche")
	var back := glow(self, at - out * 0.75 + Vector3.UP * 2.0, Vector3(4.0, 4.0, 0.2), Color(1.0, 0.74, 0.36))
	back.rotation.y = turn
	var chest := _start(BasinPaint.WOOD, Color(0.50, 0.20, 0.16))
	chest.block(at + out * 0.35 + Vector3.UP * 0.5, Vector3(1.7, 0.9, 1.0), turn)
	chest.use(BasinPaint.PALE, BRASS, BRASS.lightened(0.2))
	chest.block(at + out * 0.35 + Vector3.UP * 0.98, Vector3(1.8, 0.16, 1.1), turn)
	for s: float in [-0.6, 0.6]:
		chest.block(at + out * 0.35 + side * s + Vector3.UP * 0.52, Vector3(0.16, 0.98, 1.1), turn)
	chest.finish(self, "Chest", 4)
