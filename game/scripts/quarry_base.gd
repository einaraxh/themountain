extends "res://scripts/quarry_cut.gd"
## The new base on the bluff above the quarry. A waterfall drives a water wheel, and that the
## line lift. The wheel is wedged. Without the wedge it wobbles off its axle and rolls down into the
## quarry, where the puzzle of quarry_cut.gd begins. The same water runs on to the quarry's funnel,
## which is nailed shut: a beam across the stream holds the chains. There is room for more machines.

## The middle of the wheel on its axle, which goes east and west.
const AXLE := Vector3(22, 38.3, -48.4)
## The channel from the waterfall to the wheel.
const CHUTE := Vector3(22, 42.6, -55.0)
const CHUTE_END := Vector3(22, 41.0, -49.9)
const BRIDGE := Vector3(9.5, 36.05, -46.6)
const BRIDGE_TO := Vector3(11.7, 36.05, -42.2)
## Where it goes over the edge, and where it hits the water.
const EDGE := Vector3(19.3, 36, -20.9)
const SPLASH := Vector3(16.2, 0, -14.5)
const BEAM := Vector3(4.5, 36.9, -30.8)
const RIDE_FROM := Vector3(15.5, 36, -30.5)
const RIDE_TO := Vector3(0, 12, 31)
const UPRIGHT := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))

var wedged := true
var powered := false

var _wedge: MeshInstance3D
var _beam: Node3D
var _boards: Array[MeshInstance3D] = []
var _chains: Array[Node3D] = []
var _shaft: Array[MeshInstance3D] = []
var _bucket: Node3D
var _spin := 0.0


func _ready() -> void:
	super()
	_build_station()
	_build_locks()
	_build_ride()


func _process(delta: float) -> void:
	super(delta)
	if wedged:
		# The water tugs at it.
		cog.basis = Basis(Vector3.RIGHT, 0.035 * sin(Time.get_ticks_msec() * 0.011)) * UPRIGHT
	elif powered:
		_spin += delta * 1.8
		cog.basis = Basis(Vector3.RIGHT, _spin) * UPRIGHT
		for part in _shaft:
			part.rotate_object_local(Vector3.BACK, delta * 3.0)


# --- The wheel -------------------------------------------------------------------------------------

func _hang_wheel() -> void:
	cog.position = AXLE
	cog.basis = UPRIGHT
	cog.place = "axle"
	cog.stuck = true
	cog.be_solid(false)


func _build_station() -> void:
	# A channel takes some of the fall out over the wheel.
	Works.flume(self, CHUTE, CHUTE_END, 1.5)
	for side: float in [-1.0, 1.0]:
		Works.beam(self, CHUTE_END + Vector3(side * 0.9, -0.2, -0.9), Vector3(AXLE.x + side * 1.5, 34.9, AXLE.z - 1.4), 0.3, WOOD)
	Works.fall(self, CHUTE_END + Vector3(0, 0.3, 0.05), AXLE + Vector3(0, 1.3, -1.0), 1.3)
	Works.fall(self, AXLE + Vector3(0, -0.6, -1.8), Vector3(AXLE.x, 35.95, AXLE.z - 2.1), 1.3)
	for x: float in [-1.1, 1.1]:
		Works.block(self, Vector3(AXLE.x + x, 36.6, AXLE.z), Vector3(0.45, 3.6, 0.7), WOOD)
		Works.beam(self, Vector3(AXLE.x + x, 37.8, AXLE.z), Vector3(AXLE.x + x, 35.4, AXLE.z + 1.5), 0.3, WOOD)
	# Over the stream, on the way from the west.
	var way := (BRIDGE_TO - BRIDGE)
	Works.built(self, Transform3D(Basis.IDENTITY, BRIDGE), func(works: ConceptWorks) -> void: works.timber_bridge(way, 2.6), true)
	_shaft.append(Works.beam(self, AXLE + Vector3.LEFT * 1.4, AXLE + Vector3.RIGHT * 11.0, 0.24, IRON))
	_shaft.append(Works.beam(self, AXLE + Vector3.RIGHT * 11.0, line_lift + Vector3(0, 2.3, 0), 0.24, IRON))
	_wedge = Works.box(self, AXLE + Vector3(-1.1, -1.0, 1.35), Vector3(0.45, 1.5, 0.4), RED)
	_wedge.rotation.x = -0.6
	var use := HookUse.new()
	use.words = _offer_wheel
	use.action = _use_wheel
	use.position = Vector3(AXLE.x - 0.8, 36.8, AXLE.z + 2.0)
	add_child(use)


func _offer_wheel(hands: Hands) -> String:
	if wedged:
		return "" if hands.are_full() else "E: pull out the wedge"
	return "E: put the wheel back on its axle" if hands.cargo == cog else ""


func _use_wheel(hands: Hands) -> void:
	if wedged:
		_let_loose()
	elif hands.cargo == cog:
		hands.give()
		_mend_lift()


## It wobbles, hops off, rolls down to the quarry in no hurry, thinks about it at the edge, and falls.
func _let_loose() -> void:
	wedged = false
	Effects.play(self, _wedge.global_position, Effects.bonk(), 1.3, 4.0)
	var wedge := create_tween()
	wedge.tween_property(_wedge, "position", _wedge.position + Vector3(-1.6, -0.6, 1.5), 0.4)
	hud.say("It turns!", 1.8)
	const R := Load.WIDE
	var landed_at := Vector3(AXLE.x, 36.0 + R, AXLE.z + 2.6)
	var edge := Vector3(EDGE.x, 36.0 + R, EDGE.z)
	var bend := Vector3(AXLE.x + 1.5, 36.0 + R, -34.0)
	var way_long := landed_at.distance_to(bend) + bend.distance_to(edge)
	var act := cog.moving()
	act.tween_method(func(t: float) -> void:
		var shake := t * t * 0.34
		cog.position = AXLE + Vector3(sin(t * 21.0) * shake * 0.6, absf(sin(t * 16.0)) * shake * 0.6, 0)
		cog.basis = Basis(Vector3.BACK, sin(t * 21.0) * shake) * Basis(Vector3.UP, cos(t * 17.0) * shake) * Basis(Vector3.RIGHT, 9.0 * t * t) * UPRIGHT, 0.0, 1.0, 2.6)
	act.tween_callback(func() -> void:
		Effects.play(self, AXLE, Effects.clang(), 0.7, 8.0)
		hud.say("No, no, no...", 3.0))
	act.tween_method(func(t: float) -> void:
		cog.position = AXLE.lerp(landed_at, t) + Vector3.UP * 4.0 * 0.9 * t * (1.0 - t)
		cog.basis = Basis(Vector3.RIGHT, 9.0 + 2.0 * t) * UPRIGHT, 0.0, 1.0, 0.55)
	act.tween_callback(func() -> void: _thud(landed_at))
	act.tween_method(func(t: float) -> void:
		var at := landed_at.lerp(bend, t).lerp(bend.lerp(edge, t), t)
		cog.position = at + Vector3.UP * 0.45 * maxf(sin(t * 28.0), 0.0) * (1.0 - t)
		cog.basis = Basis(Vector3.UP, sin(t * 11.0) * 0.18 * (1.0 - t) - 0.25 * t) * Basis(Vector3.BACK, sin(t * 17.0) * 0.2) * Basis(Vector3.RIGHT, 11.0 + way_long * t / R) * UPRIGHT, 0.0, 1.0, 5.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var turned := 11.0 + way_long / R
	# Back and forth on the brink.
	act.tween_method(func(t: float) -> void:
		var rock := sin(t * TAU * 1.5) * 0.35
		cog.position = edge + Vector3(-0.4, 0, 0.9) * rock
		cog.basis = Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, turned + rock) * UPRIGHT, 0.0, 1.0, 1.7)
	act.tween_callback(func() -> void: Effects.play(self, edge, Effects.whee(), 0.6))
	var deep := maxf(level(), _floor_at(SPLASH)) + 0.3
	act.tween_method(func(t: float) -> void:
		cog.position = Vector3(lerpf(edge.x, SPLASH.x, t), lerpf(edge.y, deep, t * t), lerpf(edge.z, SPLASH.z, t))
		cog.basis = Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, turned + 5.0 * t) * UPRIGHT, 0.0, 1.0, 1.7)
	act.tween_callback(func() -> void:
		wheel_is_down = true
		cog.place = ""
		Effects.play(self, cog.position, Effects.rumble(), 0.9, 12.0)
		Effects.burst(self, cog.position, Vector3.UP, 40, 9.0, 0.16, Color(0.7, 0.88, 0.95), 1.4)
		hud.say("The wheel of the line lift lies in the quarry. It has to come up again", 5.0))
	# It drifts to where it will lie when the water has gone. Its height is up to the water.
	act.tween_property(cog, "quaternion", Quaternion.IDENTITY, 0.8)
	act.tween_property(cog, "position:x", cog.home.x, 4.0).set_trans(Tween.TRANS_SINE)
	act.parallel().tween_property(cog, "position:z", cog.home.z, 4.0).set_trans(Tween.TRANS_SINE)
	act.tween_callback(func() -> void:
		if full == 0.0:
			cog.position.y = cog.home.y
		cog.stuck = false
		cog.be_solid(true))


func _mend_lift() -> void:
	cog.reparent(self)
	cog.moving().kill()
	cog.be_solid(false)
	cog.stuck = true
	cog.place = "axle"
	cog.position = AXLE
	powered = true
	finished = true
	Effects.play(self, AXLE, Effects.clang(), 0.8, 8.0)
	hud.title("The line lift has power", "The quarry ends here", 5.0)
	var ride := _bucket.create_tween().set_loops()
	ride.tween_property(_bucket, "position", line_lift + Vector3(0, 18.4, -17.0), 7.0).set_trans(Tween.TRANS_SINE)
	ride.tween_property(_bucket, "position", _bucket.position, 7.0).set_trans(Tween.TRANS_SINE)


func _build_line_lift() -> void:
	var foot := line_lift
	Works.block(self, foot + Vector3(0, 0.4, 0), Vector3(6, 0.8, 4), ROCK)
	for x: float in [-2.6, 2.6]:
		Works.block(self, foot + Vector3(x, 3.5, 0), Vector3(0.7, 7, 0.7), WOOD)
		Works.beam(self, foot + Vector3(x, 5.0, 0), foot + Vector3(x * 0.35, 7.0, 0), 0.35, WOOD)
		for z: float in [-1.7, 1.7]:
			Works.beam(self, foot + Vector3(x, 0.8, z), foot + Vector3(x, 3.6, 0), 0.35, WOOD)
	Works.box(self, foot + Vector3(0, 7.2, 0), Vector3(7, 0.7, 1.0), WOOD)
	for x: float in [-2.6, 2.6]:
		Works.box(self, foot + Vector3(x, 7.2, 0), Vector3(0.3, 0.8, 1.1), IRON)
	var big := Node3D.new()
	big.transform = Transform3D(Basis(Vector3.BACK, PI / 2.0), foot + Vector3(0, 8.0, 0))
	add_child(big)
	Works.wheel(big, 1.1, 0.4, RED, 0)
	Works.beam(self, foot + Vector3(0, 9.0, 0), foot + Vector3(0, 35.2, -40), 0.14, IRON)
	_bucket = Node3D.new()
	_bucket.position = line_lift + Vector3(0, 4.0, 0)
	add_child(_bucket)
	Works.box(_bucket, Vector3(0, -2.0, 0), Vector3(3.4, 0.3, 3.0), Color(0.62, 0.5, 0.33))
	for z: float in [-1.4, 1.4]:
		Works.box(_bucket, Vector3(0, -1.6, z), Vector3(3.4, 0.6, 0.14), RED)
	for x: float in [-1.5, 1.5]:
		Works.beam(_bucket, Vector3(x, -2.0, 0), Vector3(0, 4.4, 0), 0.12, IRON)


# --- Boards, chains and the beam --------------------------------------------------------------------

func _build_locks() -> void:
	const PALE := Color(0.62, 0.5, 0.33)
	for wheel: Vector3 in [BLUE_WHEEL, RED_WHEEL, FUNNEL + Vector3(0, -0.2, 0.7)]:
		for i in 3:
			var board := Works.box(self, wheel + Vector3(0, [1.3, 0.0, -1.3][i], 0.9 + 0.12 * i), Vector3([5.6, 6.4, 5.2][i] * (0.75 if wheel.x == FUNNEL.x else 1.0), 0.5, 0.12), PALE.darkened(0.1 * i))
			board.rotation.z = [0.25, -0.2, 0.1][i]
			_boards.append(board)
	_beam = Node3D.new()
	_beam.position = BEAM
	add_child(_beam)
	Works.box(_beam, Vector3.ZERO, Vector3(6.4, 0.5, 0.5), WOOD)
	for side: float in [-1.0, 1.0]:
		Works.block(self, BEAM + Vector3(side * 2.5, -0.35, 0.5), Vector3(0.4, 1.3, 0.4), IRON)
		var wheel: Vector3 = BLUE_WHEEL if side < 0.0 else RED_WHEEL
		var brink := Vector3(wheel.x, 36.15, -28.4)
		_chain(brink, wheel + Vector3(0, 0, 1.3))
		_chain(BEAM + Vector3(side * 3.0, 0, 0), brink)
	Handle.make(self, BEAM + Vector3(3.2, -0.3, -0.7), func(_hands: Hands) -> String: return "E: knock the beam loose" if locked else "", func(_hands: Hands) -> void: unlock())


func _chain(from: Vector3, to: Vector3) -> void:
	var chain := Node3D.new()
	add_child(chain)
	var links := roundi(from.distance_to(to) / 0.55)
	for i in links:
		var link := Works.box(chain, from.lerp(to, (i + 0.5) / links), Vector3(0.34, 0.12, 0.6), IRON.lightened(0.1 * (i % 2)))
		link.basis = Basis.looking_at((to - from).normalized(), Vector3.RIGHT if absf((to - from).normalized().y) > 0.9 else Vector3.UP) * Basis(Vector3.BACK, PI / 2.0 * (i % 2))
	_chains.append(chain)


## The beam goes over the edge with the water, and takes chains and boards with it.
func unlock() -> void:
	if not locked:
		return
	locked = false
	Effects.play(self, BEAM, Effects.bonk(), 0.6, 8.0)
	var off := create_tween()
	off.tween_property(_beam, "position", Vector3(BEAM.x, 36.5, -27.4), 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	off.parallel().tween_property(_beam, "rotation:x", 1.2, 0.9)
	off.tween_callback(func() -> void: Effects.play(self, BEAM, Effects.rumble(), 1.3, 10.0))
	off.tween_property(_beam, "position:y", 8.0, 1.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	off.parallel().tween_property(_beam, "rotation:z", 1.4, 1.7)
	for i in _chains.size():
		off.parallel().tween_property(_chains[i], "position:y", -38.0, 1.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.1 * i)
	for i in _boards.size():
		var board := _boards[i]
		off.parallel().tween_property(board, "position", board.position + Vector3(0, -board.position.y + 8.0, 2.5), 1.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.2 + 0.08 * i)
		off.parallel().tween_property(board, "rotation", board.rotation + Vector3(4.0, 0, 2.0 if i % 2 else -2.0), 1.4).set_delay(0.2 + 0.08 * i)
	off.tween_callback(func() -> void:
		for one: Node3D in _chains + _boards + [_beam]:
			one.hide()
		hud.say("The funnel is free. A bolt on a paddle turns it", 4.0))


# --- The way down -------------------------------------------------------------------------------------

func _build_ride() -> void:
	var line := Zipline.new()
	add_child(line)
	line.start_at(RIDE_FROM)
	line.aim_at({"end": RIDE_TO, "end_wall": {}, "landing": RIDE_TO + Vector3(0, 0, -1.6), "boy": RIDE_TO + Vector3(1.4, 0, 0), "sag": 0.03})
	line.show_end(1.0)
	line._tighten()
