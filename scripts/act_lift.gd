class_name ActLift
extends Node3D
## The lift over the basin, from its plateau in the middle up to the high valley. Each end
## has a winding gear with an axle, and it runs only when both have a cogwheel and somebody
## light has let go of the brake at the top.

signal broken_cog_fell
signal first_fitted
signal runs_now
signal set_off_with_him

const RED := Color(0.82, 0.24, 0.16)
const CABLE_UP := 8.6
## Along the edge of the great wall, where the upper dock juts out.
const TOP_Z := -14.0
const LOW := Vector2(-4, -74)

var player: Player
var lift := CargoLift.new()
var low_axle := LoadSeat.new()
var top_axle := LoadSeat.new()
var brake := LoadSeat.new()
## The old cog has fallen out, and the axle can be seen.
var opened := false
var runs := false

var _along := Vector3.ZERO
var _low := Vector3.ZERO
var _top := Vector3.ZERO
var _arm := Node3D.new()
## The lever that starts it, or should.
var _pull := Node3D.new()
var _wheels: Array[Node3D] = []
var _shaking := 0.0
var _old: Node3D
var _over := false


func build(for_player: Player, land: HighBasinLand, wall: WallLand) -> void:
	player = for_player
	_low = land.on(LOW, 0.75)
	_top = wall.at_top(TOP_Z, 0.0)
	_along = ((_low - _top) * Vector3(1, 0, 1)).normalized()
	_top += _along * 3.6 + Vector3.UP * 0.05
	var line := Node3D.new()
	line.position = _top
	line.rotation.y = atan2(_along.x, _along.z)
	add_child(line)
	lift.home_dock = line.transform.affine_inverse() * _low
	lift.far_dock = Vector3.ZERO
	lift.home_anchor = _anchor(_low + _along * 4.4 + Vector3.UP * CABLE_UP)
	lift.far_anchor = _anchor(_top - _along * 5.0 + Vector3.UP * CABLE_UP)
	lift.capacity = 2
	lift.speed = 8.0
	lift.downhill = 1.15
	lift.dip = 2.6
	line.add_child(lift)
	_station(_low - Vector3.UP * 0.05, 1.0, low_axle)
	_station(_top, -1.0, top_axle)
	_put_brake()
	low_axle.locked = true
	_old = _broken_half(_wheels[0])
	_put_lever()
	low_axle.changed.connect(_check.bind(low_axle))
	top_axle.changed.connect(_check.bind(top_axle))
	brake.changed.connect(_check.bind(brake))
	lift.set_off.connect(_on_set_off)


func low_place() -> Vector3:
	return _low


func top_place() -> Vector3:
	return _top


## Towards the right when looking down the line from the top.
func _side(by: float) -> Vector3:
	return _along.cross(Vector3.UP) * by


func _anchor(at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.position = at
	add_child(marker)
	return marker


## `out` is 1 at the lower end, where the gear stands away from the mountain, and -1 above.
func _station(at: Vector3, out: float, axle: LoadSeat) -> void:
	var place := Node3D.new()
	place.position = at
	place.rotation.y = atan2(_along.x, _along.z)
	add_child(place)
	var made := FacetBuilder.new(3)
	var color := func(c: Color) -> void:
		made.side_color = c
		made.top_color = c.lightened(0.1)
	color.call(HighBasinLand.MASONRY)
	# The floor stops where the platform hangs, and has an arm on each side of it.
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.72, out * 6.5)), Vector3(9.4, 1.44, 8.0))
	if out > 0.0:
		made.box(Transform3D(Basis.IDENTITY, Vector3(0, -1.2, 0)), Vector3(9.4, 1.2, 6.0))
	for side: float in [-3.6, 3.6]:
		made.box(Transform3D(Basis.IDENTITY, Vector3(side, -0.72, out * 0.6)), Vector3(2.2, 1.44, 5.6))
	color.call(HighBasinLand.TIMBER)
	for side: float in [-3.6, 3.6]:
		made.box(Transform3D(Basis.IDENTITY, Vector3(side, 5.0, out * 4.7)), Vector3(0.9, 10.0, 0.9))
		made.box(Transform3D(Basis(Vector3.RIGHT, out * 0.5), Vector3(side, 3.6, out * 6.9)), Vector3(0.6, 8.6, 0.6))
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, 9.8, out * 4.7)), Vector3(9.4, 1.0, 1.4))
	made.box(Transform3D(Basis.IDENTITY, Vector3(-3.4, 0.7, out * 8.2)), Vector3(0.5, 1.5, 0.5)) # Under the axle.
	made.commit(place, 4)
	var wheel := Node3D.new()
	wheel.position = Vector3(0, CABLE_UP - 0.1, out * 4.7)
	place.add_child(wheel)
	_disc(wheel, 1.5, Drawbridge.IRON)
	_wheels.append(wheel)
	var shaft := Node3D.new()
	shaft.position = Vector3(-3.4, 1.35, out * 8.2)
	place.add_child(shaft)
	_disc(shaft, 0.55, HighBasinLand.TIMBER.lightened(0.15))
	var pin := FacetBuilder.new(5)
	pin.side_color = RED
	pin.top_color = RED
	pin.box(Transform3D(Basis.IDENTITY, Vector3(0.55, 0, 0)), Vector3(1.3, 0.2, 0.2))
	WallBasket._show(pin, shaft)
	_wheels.append(shaft)
	axle.takes = LoadSeat.Takes.COG
	axle.place = "on the axle"
	axle.position = Vector3(-2.4, 0.0, out * 8.2)
	axle.holder = shaft
	axle.cog_place = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.85, 0, 0))
	place.add_child(axle)


## A spoked wheel that turns about X.
func _disc(on: Node3D, radius: float, color: Color) -> void:
	var made := FacetBuilder.new(4)
	made.side_color = color
	made.top_color = color
	for i in 10:
		var turned := Basis(Vector3.RIGHT, TAU * i / 10.0)
		made.box(Transform3D(turned, turned.y * radius * 0.95), Vector3(0.3, radius * 0.14, radius * 0.66))
	for i in 3:
		made.box(Transform3D(Basis(Vector3.RIGHT, PI * i / 3.0), Vector3.ZERO), Vector3(0.18, radius * 1.9, 0.16))
	WallBasket._show(made, on)


## What is left of the old cog.
func _broken_half(_near: Node3D) -> Node3D:
	var half := Node3D.new()
	half.position = Vector3(0.85, 0, 0)
	half.rotation.z = PI / 2.0
	_wheels[1].add_child(half)
	var made := BasinBuilder.new(5).use(BasinPaint.WOOD, Color(0.46, 0.36, 0.26))
	for i in 5:
		var turn := Basis(Vector3.UP, PI * i / 5.0 + 0.2)
		made.box(Transform3D(turn, turn * Vector3(Cog.RADIUS * 0.5, 0, 0)), Vector3(Cog.RADIUS, 0.18, 0.34))
		made.box(Transform3D(turn, turn * Vector3(Cog.RADIUS * 0.95, 0, 0)), Vector3(0.22, 0.2, 0.18))
	made.part(half)
	return half


func _put_brake() -> void:
	brake.takes = LoadSeat.Takes.BOY
	brake.place = "onto the brake"
	brake.position = _top - _along * 8.8 + _side(-1.8)
	brake.rotation.y = atan2(_along.x, _along.z)
	add_child(brake)
	var post := BasinBuilder.new(6).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	post.block(Vector3(0, 0.5, -0.9), Vector3(0.5, 1.1, 0.4))
	post.part(brake)
	_arm.position = Vector3(0, 0.95, -0.9)
	brake.add_child(_arm)
	var arm := BasinBuilder.new(7).use(BasinPaint.WOOD, BasinBuildings.PLANK)
	arm.block(Vector3(0, 0, 0.5), Vector3(0.2, 0.14, 2.4))
	arm.use(BasinPaint.PALE, RED)
	arm.block(Vector3(0, 0.1, 1.25), Vector3(0.7, 0.1, 0.6))
	arm.part(_arm)
	var seat := Node3D.new()
	seat.position = Vector3(0, 0.15, 1.25)
	_arm.add_child(seat)
	brake.holder = seat
	brake.reach_from = Vector3(0, 0, 0.6)


## On the other side of the lower station from the axle.
func _put_lever() -> void:
	var foot := Node3D.new()
	foot.position = Vector3(2.8, 0.0, 8.4)
	low_axle.get_parent().add_child(foot)
	var post := BasinBuilder.new(8).use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	post.block(Vector3(0, 0.35, 0), Vector3(0.7, 0.8, 0.9))
	post.part(foot)
	_pull.position = Vector3(0, 0.6, 0)
	foot.add_child(_pull)
	var arm := BasinBuilder.new(9).use(BasinPaint.PALE, RED)
	arm.block(Vector3(0, 0.75, 0), Vector3(0.18, 1.5, 0.18))
	arm.block(Vector3(0, 1.5, 0), Vector3(0.34, 0.34, 0.34))
	arm.part(_pull)
	Handle.make(foot, Vector3(0, 0.6, 0.6), _offer_start, _start)


# --- The lower end ----------------------------------------------------------------------

func _offer_start(_hands: Hands) -> String:
	if runs or _shaking > 0.0:
		return ""
	if not opened:
		return "E: pull the lever of the lift"
	return "E: try the lift again" if low_axle.cog else ""


func _start(hands: Hands) -> void:
	if not opened:
		_shaking = 1.4
		Effects.play(self, _low, Effects.rumble(), 1.2)
		get_tree().create_timer(1.2, false).timeout.connect(open)
	elif low_axle.cog:
		_jerk()
		hands.player.notice.emit("It jerks, and drops back")


## The broken cog falls out and rolls aside.
func open(quietly := false) -> void:
	if opened:
		return
	opened = true
	low_axle.locked = false
	_old.reparent(self)
	var floor_at := _low - _along * -8.2 + _side(-0.4) + Vector3.UP * 0.08
	if quietly:
		_old.global_transform = Transform3D(Basis(Vector3.UP, 0.7), floor_at)
		return
	Effects.play(self, _low, Effects.crack(), 0.7, 3.0)
	var fall := create_tween()
	fall.tween_property(_old, "global_position", floor_at, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.parallel().tween_property(_old, "rotation", Vector3(0, 0.7, 0), 0.45)
	fall.tween_callback(func() -> void:
		Effects.play(self, floor_at, Effects.bonk(), 0.6, 3.0)
		Effects.burst(self, floor_at, Vector3.UP, 10, 2.5, 0.07, Color(0.5, 0.38, 0.26), 0.8)
		broken_cog_fell.emit())


## A cog sits, the cable pulls tight, and nothing comes of it.
func _jerk() -> void:
	_shaking = 1.6
	Effects.play(self, _low, Effects.clang(), 0.5, 2.0)
	Effects.play(self, _low + Vector3.UP * 5.0, Effects.twang(), 0.45, 2.0)


# --- Running ----------------------------------------------------------------------------

func _check(what: LoadSeat) -> void:
	for axle: LoadSeat in [low_axle, top_axle]:
		if axle.cog:
			axle.locked = true # It sits, and is not coming off again.
	if what == low_axle and low_axle.cog and not top_axle.cog:
		_jerk()
		first_fitted.emit()
	if not runs and low_axle.cog and top_axle.cog and brake.boy:
		get_tree().create_timer(0.8, false).timeout.connect(start_running)


func start_running(quietly := false) -> void:
	if runs:
		return
	runs = true
	for end: Array in [[LiftLever.HOME, _low + _along * 3.6 + _side(2.9)], [LiftLever.FAR, _top - _along * 3.6 + _side(2.9)]]:
		var lever := LiftLever.new()
		lever.lift = lift
		lever.side = end[0]
		lever.position = end[1]
		lever.rotation.y = atan2(_along.x, _along.z)
		add_child(lever)
	if quietly:
		lift.share = 1.0
		lift.goal = 1
		return
	Effects.play(self, top_axle.global_position, Effects.clang(), 0.4, 4.0)
	lift.send(1)
	runs_now.emit()


func he_is_aboard() -> bool:
	return lift._is_over_deck(lift.to_local(player.global_position), 2.4)


func _on_set_off(up: bool) -> void:
	if up or _over or not he_is_aboard():
		return
	_over = true
	# Nobody leaves without the boy.
	brake.forget_boy()
	if player.son.state == Son.State.PERCHED:
		player.son.leave_perch()
	elif player.son.state == Son.State.WAITING and player.back_load == null:
		player.son.hop_on()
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
