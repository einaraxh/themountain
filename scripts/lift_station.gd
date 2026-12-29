class_name LiftStation
extends Node3D
## The end of act 1. The old lift hangs at its lower dock. Up here its axle lacks a
## cogwheel, and its brake needs somebody to hold it.

signal repaired

var player: Player
var land: BasinLand
var axle := LoadSeat.new()
var brake := LoadSeat.new()
var lift := CargoLift.new()
var runs := false

var _shaft := Node3D.new()
var _arm := Node3D.new()
var _along := Vector3.ZERO


func build() -> void:
	var low := BasinPlan.LIFT_LOW
	var high := BasinPlan.LIFT_HIGH
	_along = ((low - high) * Vector3(1, 0, 1)).normalized()
	# The lift runs along its parent's Z axis.
	var line := Node3D.new()
	line.position = high
	line.rotation.y = atan2(_along.x, _along.z)
	add_child(line)
	lift.home_dock = line.transform.affine_inverse() * low
	lift.far_dock = Vector3.ZERO
	lift.home_anchor = _anchor(low + _along * 4.0 + Vector3.UP * 8.6)
	lift.far_anchor = _anchor(high - _along * 4.0 + Vector3.UP * 11.4)
	lift.capacity = 2
	lift.speed = 9.0
	lift.dip = 2.6
	line.add_child(lift)
	_make_machine(high, line.rotation.y)


func _anchor(at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.position = at
	add_child(marker)
	return marker


func _make_machine(high: Vector3, turn: float) -> void:
	var place := Node3D.new()
	place.position = high - _along * 5.6
	place.rotation.y = turn
	add_child(place)
	# The winding gear stands on the left half of the dock, the brake on the right.
	var frame := BasinBuilder.new(3).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	for z: float in [-0.9, 0.9]:
		frame.block(Vector3(-2.2, 0.75, z), Vector3(0.5, 1.5, 0.4))
	frame.finish(place, "Winding", 4)
	_shaft.position = Vector3(-2.2, 1.35, 0)
	place.add_child(_shaft)
	var drum := BasinBuilder.new(4).use(BasinPaint.PALE, BasinBuildings.IRON)
	drum.round_beam(Vector3(0, 0, -1.3), Vector3(0, 0, 1.9), 0.14, 0.14, 8)
	drum.use(BasinPaint.WOOD, Color(0.76, 0.58, 0.36))
	drum.round_beam(Vector3(0, 0, -0.6), Vector3(0, 0, 0.6), 0.5, 0.5, 10)
	drum.part(_shaft)
	axle.takes = LoadSeat.Takes.COG
	axle.place = "on the axle"
	axle.position = Vector3(-2.2, 0.0, 1.6)
	axle.holder = _shaft
	axle.cog_place = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 1.65))
	place.add_child(axle)
	# An outline in the air of what is missing.
	var rim := BasinBuilder.new(5).use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	rim.round_beam(Vector3(0, 0, 1.86), Vector3(0, 0, 1.96), 0.2, 0.2, 8)
	rim.part(_shaft)
	brake.takes = LoadSeat.Takes.BOY
	brake.place = "onto the brake"
	brake.position = Vector3(2.2, 0, 0.2)
	place.add_child(brake)
	var post := BasinBuilder.new(6).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	post.block(Vector3(0, 0.5, -0.9), Vector3(0.5, 1.1, 0.4))
	post.part(brake)
	_arm.position = Vector3(0, 0.95, -0.9)
	brake.add_child(_arm)
	var arm := BasinBuilder.new(7).use(BasinPaint.WOOD, BasinBuildings.PLANK)
	arm.block(Vector3(0, 0, 0.5), Vector3(0.2, 0.14, 2.4))
	arm.use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	arm.block(Vector3(0, 0.1, 1.25), Vector3(0.7, 0.1, 0.6))
	arm.part(_arm)
	var seat := Node3D.new()
	seat.position = Vector3(0, 0.15, 1.25)
	_arm.add_child(seat)
	brake.holder = seat
	brake.reach_from = Vector3(0, 0, 0.6)
	axle.changed.connect(_check)
	brake.changed.connect(_check)


func _check() -> void:
	axle.locked = axle.cog != null # The wheel sits. It is not coming off again.
	if runs or axle.cog == null or brake.boy == null:
		return
	runs = true
	_add_levers()
	get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
		Effects.play(get_parent(), axle.global_position, Effects.clang(), 0.4, 4.0)
		lift.send(1)
		repaired.emit())


func _add_levers() -> void:
	for end: Array in [[LiftLever.HOME, BasinPlan.LIFT_LOW + _along * 3.6], [LiftLever.FAR, BasinPlan.LIFT_HIGH - _along * 3.4]]:
		var lever := LiftLever.new()
		lever.lift = lift
		lever.side = end[0]
		lever.position = (end[1] as Vector3) + _along.cross(Vector3.UP) * 2.4
		lever.rotation.y = atan2(_along.x, _along.z)
		add_child(lever)


func _process(delta: float) -> void:
	_shaft.rotation.z = lift.travelled * 0.5
	_arm.rotation.x = lerpf(_arm.rotation.x, 0.22 if brake.boy else -0.35, 1.0 - exp(-5.0 * delta))
