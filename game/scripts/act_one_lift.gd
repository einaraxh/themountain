class_name ActOneLift
extends ActLift
## The first lift of act 1, in the look of the showroom: two leaning stations, a cable and a
## platform that he drives himself (SkiLift). It wants a cog at either end and somebody light
## on the brake at the top. The act ends when he has ridden it down.

const STATION := 5.0
## Where the winding gear stands, behind each station.
const GEAR := Vector3(-3.6, 0, 9.4)

var ski: SkiLift

var _pins: Array[Node3D] = []


func _init() -> void:
	ski = SkiLift.new()
	lift.free()
	lift = ski


## `low` is the ground where the platform rests, and `edge` the brink of the high ground.
func raise(for_player: Player, low: Vector3, edge: Vector3) -> void:
	player = for_player
	_low = low + Vector3.UP * 0.05
	_along = ((_low - edge) * Vector3(1, 0, 1)).normalized()
	_top = edge + _along * 4.4 + Vector3.UP * 0.05
	var line := Node3D.new()
	line.position = _top
	line.rotation.y = atan2(_along.x, _along.z)
	add_child(line)
	lift.home_dock = line.transform.affine_inverse() * _low
	lift.far_dock = Vector3.ZERO
	lift.home_anchor = _anchor(_low + _along * STATION + Vector3.UP * CABLE_UP)
	lift.far_anchor = _anchor(_top - _along * (STATION + 2.2) + Vector3.UP * CABLE_UP)
	lift.capacity = 2
	lift.dip = 2.4
	line.add_child(lift)
	_stand(_low - Vector3.UP * 0.05, 1.0, low_axle)
	_stand(_top - Vector3.UP * 0.05, -1.0, top_axle)
	_put_brake()
	low_axle.locked = true
	_old = _broken_half(null)
	_put_lever()
	low_axle.changed.connect(_check.bind(low_axle))
	top_axle.changed.connect(_check.bind(top_axle))
	brake.changed.connect(_check.bind(brake))
	lift.set_off.connect(_on_set_off)
	lift.docked.connect(_on_docked)


## `out` is 1 at the lower end, where the station stands away from the mountain, and -1 above.
func _stand(at: Vector3, out: float, axle: LoadSeat) -> void:
	var place := Node3D.new()
	place.position = at
	place.rotation.y = atan2(_along.x, _along.z)
	add_child(place)
	var away := STATION if out > 0.0 else -STATION - 2.2
	var station := TileKit.piece(func(w: ConceptWorks) -> void: w.ski_station(out > 0.0), null, 2 if out > 0.0 else 5)
	station.position.z = away
	station.add_to_group(&"no_climb")
	place.add_child(station)
	if out < 0.0:
		# Boards from the brink out to where the platform hangs.
		var landing := TileKit.piece(func(w: ConceptWorks) -> void:
			for i in 13:
				w.b.paint([ConceptWorks.GRAY_WOOD, ConceptWorks.TIMBER, ConceptWorks.GRAY_WOOD.darkened(0.12)][i % 3])
				w.b.box(Transform3D(Basis.IDENTITY, Vector3(0.05 * (i % 2), -0.05, -2.62 - i * 0.42)), Vector3(4.6, 0.12, 0.39))
			w.b.paint(ConceptWorks.TIMBER)
			for x: float in [-1.9, 1.9]:
				w.b.timber(Vector3(x, -0.24, -2.5), Vector3(x, -0.24, -7.6), 0.3)
				w.b.timber(Vector3(x, -0.3, -2.8), Vector3(x, -3.6, -5.6), 0.28), null, 8)
		landing.add_to_group(&"no_climb")
		place.add_child(landing)
	var wheel := Node3D.new()
	wheel.position = Vector3(0, ConceptWorks.BIG_AXLE.y, away)
	wheel.add_child(TileKit.piece(func(w: ConceptWorks) -> void: w.ski_wheel(), Node3D.new()))
	place.add_child(wheel)
	_wheels.append(wheel)
	var gear := TileKit.piece(func(w: ConceptWorks) -> void: w.ski_gear(), null, 3)
	gear.position = Vector3(GEAR.x, 0, GEAR.z * out - (0.0 if out > 0.0 else 1.6))
	gear.rotation.y = 0.0 if out > 0.0 else PI
	gear.add_to_group(&"no_climb")
	place.add_child(gear)
	var pin := Node3D.new()
	pin.position = ConceptWorks.PIN
	gear.add_child(pin)
	_pins.append(pin)
	axle.takes = LoadSeat.Takes.COG
	axle.place = "on the axle"
	axle.holder = pin
	axle.cog_place = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.62))
	axle.reach_from = Vector3(0, 0, 1.4)
	gear.add_child(axle)


func _broken_half(_near: Node3D) -> Node3D:
	var half := Node3D.new()
	half.position = Vector3(0, 0, 0.62)
	half.rotation.x = PI / 2.0
	_pins[0].add_child(half)
	half.add_child(TileKit.piece(func(w: ConceptWorks) -> void:
		for i in 5:
			var turn := Basis(Vector3.UP, PI * i / 5.0 + 0.2)
			w.b.paint(ConceptWorks.GRAY_WOOD if i % 2 else ConceptWorks.TIMBER)
			w.b.box(Transform3D(turn, turn * Vector3(Cog.RADIUS * 0.5, 0, 0)), Vector3(Cog.RADIUS, 0.18, 0.34))
			w.b.box(Transform3D(turn, turn * Vector3(Cog.RADIUS * 0.95, 0, 0)), Vector3(0.22, 0.2, 0.18)), Node3D.new()))
	return half


func _put_brake() -> void:
	brake.takes = LoadSeat.Takes.BOY
	brake.place = "onto the brake"
	brake.position = _top - _along * 11.0 + _side(-2.4)
	brake.rotation.y = atan2(_along.x, _along.z)
	add_child(brake)
	brake.add_child(TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.TIMBER)
		w.b.timber(Vector3(0, -0.2, -0.9), Vector3(0, 1.1, -0.9), 0.42)
		w.b.paint(ConceptWorks.RUST)
		w.b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.95, -0.9)), Vector3(0.52, 0.3, 0.5)), Node3D.new()))
	_arm.position = Vector3(0, 0.95, -0.9)
	brake.add_child(_arm)
	_arm.add_child(TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.GRAY_WOOD)
		w.b.timber(Vector3(0, 0, -0.7), Vector3(0, 0, 1.7), 0.17)
		w.b.paint(ConceptWorks.RED)
		w.b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 1.25)), Vector3(0.7, 0.1, 0.6)), Node3D.new()))
	var seat := Node3D.new()
	seat.position = Vector3(0, 0.15, 1.25)
	_arm.add_child(seat)
	brake.holder = seat
	brake.reach_from = Vector3(0, 0, 0.6)


## On the other side of the lower station from the gear.
func _put_lever() -> void:
	var foot := Node3D.new()
	foot.position = _low + _along * GEAR.z + _side(-3.2) - Vector3.UP * 0.05
	foot.rotation.y = atan2(_along.x, _along.z)
	add_child(foot)
	_lever(foot, _pull)
	Handle.make(foot, Vector3(0, 0.6, 0.6), _offer_start, _start)


static func _lever(foot: Node3D, arm: Node3D) -> void:
	foot.add_child(TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.STONE, ConceptWorks.STONE_TOP)
		w.b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Vector3(0.9, 0.5, 1.0))
		w.b.paint(ConceptWorks.TIMBER)
		w.b.timber(Vector3(0, 0.2, 0), Vector3(0, 0.75, 0), 0.4), Node3D.new()))
	arm.position = Vector3(0, 0.6, 0)
	foot.add_child(arm)
	arm.add_child(TileKit.piece(func(w: ConceptWorks) -> void:
		w.b.paint(ConceptWorks.IRON)
		w.b.timber(Vector3.ZERO, Vector3.UP * 1.4, 0.11)
		w.b.paint(ConceptWorks.RED)
		w.b.box(Transform3D(Basis.IDENTITY, Vector3.UP * 1.5), Vector3(0.28, 0.3, 0.28)), Node3D.new()))


## The first pull shows that the cog is broken. When it runs, the same lever calls it down.
func _offer_start(hands: Hands) -> String:
	return _offer_call(hands, 0) if runs else super(hands)


func _start(hands: Hands) -> void:
	if runs:
		_call_it(hands, 0)
	else:
		super(hands)


func _offer_call(_hands: Hands, end: int) -> String:
	if ski.is_docked(end) or ski.driver:
		return ""
	return "The lift is on its way" if ski._called == end else "E: call the lift"


func _call_it(_hands: Hands, end: int) -> void:
	if not ski.is_docked(end):
		ski.send(end)
		Effects.play(self, _low if end == 0 else _top, Effects.clang(), 0.8, -4.0)


func start_running(quietly := false) -> void:
	if runs:
		return
	runs = true
	ski.ready_to_go = true
	var foot := Node3D.new()
	foot.position = _top - _along * 3.6 + _side(-2.0) + Vector3.UP * 0.02
	foot.rotation.y = atan2(_along.x, _along.z)
	add_child(foot)
	_lever(foot, Node3D.new())
	Handle.make(foot, Vector3(0, 0.6, -0.5), _offer_call.bind(1), _call_it.bind(1))
	if quietly:
		ski.put_at(1)
		return
	Effects.play(self, top_axle.global_position, Effects.clang(), 0.4, 4.0)
	lift.send(1)
	runs_now.emit()


func _on_set_off(up: bool) -> void:
	if up or not he_is_aboard():
		return
	# Nobody leaves without the boy.
	brake.forget_boy()
	if player.son.state == Son.State.PERCHED:
		player.son.leave_perch()
	elif player.son.state == Son.State.WAITING and player.back_load == null:
		player.son.hop_on()


func _on_docked(far: bool) -> void:
	if not far and not _over and runs and he_is_aboard():
		_over = true
		set_off_with_him.emit()


func _process(delta: float) -> void:
	_arm.rotation.x = lerpf(_arm.rotation.x, 0.22 if brake.boy else -0.35, 1.0 - exp(-5.0 * delta))
	var turned := lift.travelled * 0.6
	if _shaking > 0.0:
		_shaking -= delta
		turned += sin(_shaking * 22.0) * 0.12 * minf(_shaking, 1.0)
	_pull.rotation.x = lerpf(_pull.rotation.x, 0.6 if _shaking > 0.5 or runs else -0.45, 1.0 - exp(-7.0 * delta))
	for wheel in _wheels:
		wheel.rotation.x = turned
	for pin in _pins:
		pin.rotation.z = turned * 1.6
