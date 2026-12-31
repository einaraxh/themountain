class_name GiantTree
extends Node3D
## A giant tree that is felled with the axe, as one part that any map can add. It stands on
## level ground at its own Y = 0, and needs to know the land: setup(player, rig, hud, surface).
## The cutting itself, with the mouse, is in scripts/tree_cutting.gd, and the wood that is cut
## in scripts/tree_wood.gd.
##
## Here is the tree, how it falls, and what becomes of it. It falls over its hinge until some
## part of the trunk meets the ground, and tips on over that if most of it is still in the air.
## Then the trunk breaks into logs. Those that land in the stream drift along it by themselves,
## and the others have to be cut loose one by one.

## The trunk is thick, so he reaches for the side of it that is nearest.
class Bark extends Handle:
	var tree: GiantTree

	func spot() -> Vector3:
		if tree.player == null:
			return global_position
		var to := tree.player.global_position - global_position
		to.y = 0.0
		return global_position + to.limit_length(TreeWood.RADIUS)


signal felled
## So many of the logs lie where the stream gathers them.
signal log_came(count: int)

## The stream: the level of its bed and of its water, for every stretch.
@export var waters: Array[Vector2] = []
## The ways a log can drift, down the stream to where they gather. It joins at the nearest
## place that is about as high as it lies.
@export var courses: Array[PackedVector3Array] = []
## Where the logs gather, the first one first.
@export var berths: PackedVector3Array = []

const S := preload("res://scripts/saw_shapes.gd")

## How high it is, and how its trunk tapers: height above the ground and radius.
const TALL := 28.0
const TAPER: Array[Vector2] = [Vector2(TreeWood.HIGH, TreeWood.RADIUS + 0.04), Vector2(3.4, 0.74), Vector2(6.0, 0.5), Vector2(22.8, 0.29), Vector2(TALL, 0.06)]
## The thick end stays where it falls. Above it is what becomes logs, and then the top.
const BUTT := 6.0
const LOG := 2.4
const LOGS := 7
const CROWN := 10.5
const GREENS: Array[Color] = [Color(0.17, 0.29, 0.21), Color(0.20, 0.33, 0.23), Color(0.24, 0.38, 0.25)]
const WATER := Color(0.75, 0.86, 0.90)

## How heavy it is to get going, and how much of its speed is left when it tips over an edge.
const PULL := 0.545
const KEPT := 0.45
## Where along the trunk its weight lies, from the hinge.
const WEIGHT := 10.0

var player: Player
var rig: CameraRig
var hud: Hud
var wood := TreeWood.new()
var cutting: TreeCutting
## The way it falls, as a turn about Y: 0 is towards +Z.
var heading := 0.0
var fallen := false

var _surface := Callable()
## Everything above the cut. It turns about the hinge.
var _tree := Node3D.new()
var _stump := Node3D.new()
var _cut_low := MeshInstance3D.new()
var _cut_high := MeshInstance3D.new()
var _butt: Node3D
var _top: Node3D
var _logs: Array[Node3D] = []
var _crown: Array[Node3D] = []
var _solid := StaticBody3D.new()
var _gathered: Array[Node3D] = []
var _coming := 0
var _clock := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_stump)
	add_child(_tree)
	_build()
	_turn_to(heading)
	add_child(_solid)
	_solid.add_to_group(&"no_climb")
	_add_solid(_solid, TreeWood.RADIUS + 0.05, 8.0, Transform3D(Basis.IDENTITY, Vector3.UP * 4.0))
	cutting = TreeCutting.new()
	cutting.tree = self
	add_child(cutting)
	var bark := Bark.new()
	bark.tree = self
	bark.words = cutting.offer
	bark.action = cutting.begin
	bark.position = Vector3.UP * 0.8
	add_child(bark)


## `surface` gives the height of the ground at a place in the world: (x, z) -> y.
func setup(for_player: Player, with_rig: CameraRig, with_hud: Hud, surface: Callable) -> void:
	player = for_player
	rig = with_rig
	hud = with_hud
	_surface = surface


func forward() -> Vector3:
	return Vector3(sin(heading), 0, cos(heading))


## The ground or the bottom of the stream.
func ground(at: Vector3) -> float:
	return maxf(_surface.call(at.x, at.z), -20.0) # Beyond the edge of the map there is nothing.


## The level of the water there, or -INF on dry land.
func water(at: Vector3) -> float:
	var bed := ground(at)
	for one in waters:
		if absf(bed - one.x) < 0.1:
			return one.y
	return -INF


## How many logs would land in the stream if it fell this way.
func logs_in_stream(way: Vector3) -> int:
	var count := 0
	for i in LOGS:
		var out := BUTT + LOG * (i + 0.5) - TreeWood.MIDDLE + TreeWood.HINGE_AT
		if water(global_position + way * out) > -INF:
			count += 1
	return count


# --- Before it falls ------------------------------------------------------------------

func _turn_to(turn: float) -> void:
	heading = turn
	var turned := Basis(Vector3.UP, turn)
	_stump.basis = turned
	_tree.transform = Transform3D(turned, turned * Vector3(0, TreeWood.MIDDLE, TreeWood.HINGE_AT))


func aim(turn: float) -> void:
	_turn_to(turn)


## Shows the wood as it is now.
func show_wood() -> void:
	_cut_low.mesh = wood.mesh(0, TreeWood.parting())
	_cut_high.mesh = wood.mesh(TreeWood.parting(), TreeWood.ROWS)


## Leans a little the way it will go.
func lean(angle: float) -> void:
	_tree.basis = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, angle)


## Something falls out of the crown.
func shed_needles(count: int) -> void:
	var one := _crown[randi() % _crown.size()]
	Effects.burst(get_parent(), one.global_position, Vector3.DOWN, count, 3.0, 0.07, GREENS[1], 2.2)


# --- The fall ---------------------------------------------------------------------------

## Goes down, and is waited for until everything lies still.
func fall(from_angle: float) -> void:
	_solid.queue_free()
	fallen = true
	var pivot := _tree.global_position
	var axle := Vector3.UP.cross(forward())
	var angle := from_angle
	var speed := 0.03
	var touched := 1.0
	var heard := false
	var swing := 1.0
	while true:
		var delta := minf(get_process_delta_time(), 0.05)
		# Over the hinge it is slow at first. Tipping over an edge it is as good as level.
		speed += PULL * (sin(minf(angle, PI / 2.0)) if swing == 1.0 else 0.9) * delta
		var step := speed * delta
		angle += step
		var turn := Basis(axle, step)
		_tree.global_transform = Transform3D(turn * _tree.global_basis, pivot + turn * (_tree.global_position - pivot))
		if not heard and angle > 0.2:
			heard = true
			BasinSounds.play(get_parent(), global_position + Vector3.UP * 4.0, "tree", 5.0)
		var at := _contact(touched)
		if at > 0.0:
			_thud(at, speed)
			if at > WEIGHT or angle > PI:
				break
			# Most of it is still in the air: it tips over what it met.
			pivot = _tree.global_transform * _under(at)
			touched = at + 1.0
			speed *= KEPT
			swing = 2.0
		await get_tree().process_frame
	await _break_up()
	felled.emit()


## The lowest side of the trunk so far from the hinge, seen from the tree.
func _under(out: float) -> Vector3:
	return Vector3(0, out, _radius(out + TreeWood.MIDDLE) - TreeWood.HINGE_AT)


func _radius(high: float) -> float:
	for i in range(1, TAPER.size()):
		if high <= TAPER[i].y or high <= TAPER[i].x:
			return lerpf(TAPER[i - 1].y, TAPER[i].y, clampf((high - TAPER[i - 1].x) / (TAPER[i].x - TAPER[i - 1].x), 0.0, 1.0))
	return TAPER[-1].y


## How far from the hinge the trunk has met the ground, or -1.
func _contact(since: float) -> float:
	var out := since
	while out < TALL - TreeWood.MIDDLE:
		var spot := _tree.global_transform * _under(out)
		if spot.y < ground(spot):
			return out
		out += 0.5
	return -1.0


func _thud(out: float, speed: float) -> void:
	var at := _tree.global_transform * _under(out)
	var last := out > WEIGHT
	player.jolted.emit(1.0 if last else 0.6)
	Effects.play(get_parent(), at, Effects.boom(), 0.55 if last else 0.8, 5.0 if last else 0.0)
	Effects.play(get_parent(), at, Effects.crack(), 0.5, 2.0)
	if not last:
		Effects.dust(get_parent(), at, Vector3.UP, 4.0, S.HEART)
		return
	Effects.play(get_parent(), at, Effects.rumble(), 0.8, 2.0)
	# All along the trunk.
	for i in 9:
		var spot := _tree.global_transform * Vector3(0, 5.0 + i * 2.6, 0)
		var wet := water(spot)
		if wet > -INF:
			spot.y = wet
			_splash(spot, 34, 5.0 + 3.0 * speed)
		else:
			spot.y = ground(spot) + 0.1
			Effects.dust(get_parent(), spot, Vector3.UP, 5.0, Color(0.55, 0.50, 0.40))
	for one in _crown:
		if one != _crown[-1] and one != _crown[-2]:
			Effects.burst(get_parent(), one.global_position, Vector3.UP, 40, 8.0, 0.13, GREENS[randi() % 3], 1.6)
			one.queue_free()


## The logs come loose. The thick end falls back onto the ground, and the top stays.
func _break_up() -> void:
	await _wait(0.7)
	Effects.play(get_parent(), _logs[3].global_position, Effects.crack(), 0.7, 4.0)
	for one: Node3D in _logs + [_top]:
		one.reparent(get_parent())
		Effects.burst(get_parent(), one.global_position, Vector3.UP, 8, 3.0, 0.07, S.PALE, 0.8)
	_top.add_child(_lying_solid(0.25, TALL - BUTT - LOG * LOGS))
	_settle_butt()
	if water(_top.global_position) > -INF:
		# Out of the way of the logs.
		var aside := _top.create_tween()
		aside.tween_property(_top, "global_position", _top.global_position + Vector3.UP.cross(forward()) * 3.4 + Vector3.UP * 0.4, 1.4).set_trans(Tween.TRANS_SINE)
	var delay := 0.2
	for i in _logs.size():
		if water(_logs[i].global_position) > -INF:
			_drift(_logs[i], delay)
			delay += 0.45
		else:
			_lie(_logs[i])
	await _wait(1.6)


## It lies on whatever its two ends come to rest on.
func _settle_butt() -> void:
	var out := BUTT - TreeWood.MIDDLE
	var low_end := _tree.global_transform * _under(0.8)
	var high_end := _tree.global_transform * _under(out)
	low_end.y = ground(low_end)
	high_end.y = ground(high_end)
	# Over an edge it stays level, for the heavy end holds it.
	if low_end.y - high_end.y > 1.0:
		high_end.y = low_end.y
	var way := (high_end - low_end).normalized()
	var below := Vector3.UP.cross(forward()).cross(way).normalized()
	var goal := Basis(below.cross(-way).normalized() * -1.0, way, below)
	var place := low_end - goal * _under(0.8)
	var from := _tree.global_transform
	var move := create_tween()
	move.tween_method(func(s: float) -> void: _tree.global_transform = from.interpolate_with(Transform3D(goal, place), s), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await move.finished
	Effects.play(get_parent(), low_end, Effects.bonk(), 0.4, 4.0)
	_butt.add_child(_lying_solid(0.75, BUTT - TreeWood.HIGH))


# --- The logs ------------------------------------------------------------------------------

## On dry land. He has to cut it loose himself, and then it rolls to the stream.
func _lie(one: Node3D) -> void:
	var goal := one.global_position
	goal.y = ground(goal) + float(one.get_meta(&"radius"))
	var move := create_tween()
	move.tween_property(one, "global_position", goal, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await move.finished
	var body := _lying_solid(one.get_meta(&"radius"), LOG)
	one.add_child(body)
	Handle.make(one, Vector3.ZERO, func(_hands: Hands) -> String: return "" if cutting.busy else "E: cut this log loose",
		func(_hands: Hands) -> void: _cut_loose(one, body))


## Three blows, and it is off. The dwarf stands still meanwhile.
func _cut_loose(one: Node3D, body: Node3D) -> void:
	cutting.busy = true
	player.busy = true
	var end := one.global_transform * (Vector3.DOWN * LOG / 2.0)
	for i in 3:
		await _wait(0.42)
		Effects.play(get_parent(), end, Effects.crack(), 0.8 + 0.1 * i, 1.0)
		Effects.burst(get_parent(), end, Vector3.UP, 12, 3.5, 0.07, S.PALE, 0.8)
		player.jolted.emit(0.25)
	body.queue_free()
	for part in one.get_children():
		if part is Handle:
			part.queue_free()
	player.busy = false
	cutting.busy = false
	_drift(one, 0.0)


## Down to the water if it isn't there already, along the stream, and in among the others.
func _drift(one: Node3D, delay: float) -> void:
	_coming += 1
	var below := water(one.global_position)
	if below > -INF and one.global_position.y > below + 0.1:
		var from_air := one.global_position.y - below
		var drop := one.create_tween()
		drop.tween_property(one, "global_position:y", below, maxf(sqrt(from_air * 2.0 / 11.0), 0.05)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await drop.finished
		if from_air > 0.5:
			_splash(one.global_position, 26, 5.0)
	await _wait(delay)
	var berth := berths[_gathered.size() + _coming - 1] if _gathered.size() + _coming <= berths.size() else berths[-1]
	var way := _way_from(one.global_position)
	way.append(berth)
	for i in way.size():
		var from := one.global_position
		var to := way[i]
		var flat := to - from
		flat.y = 0.0
		var down := from.y - to.y
		var falls := down > 1.0
		var wet := i > 0 or water(from) > -INF
		var speed := 4.5 if wet else 3.2
		var seconds := maxf(flat.length() / speed, sqrt(maxf(down, 0.0) * 2.0 / 11.0))
		if seconds < 0.02:
			continue
		var turned := one.global_basis.get_rotation_quaternion()
		var goal := _along(flat if flat.length() > 0.5 and i < way.size() - 1 else Vector3.BACK, turned)
		# On land it rolls there, side first.
		var roll := flat.length() / float(one.get_meta(&"radius")) if not wet else 0.0
		var move := one.create_tween()
		move.tween_method(func(s: float) -> void:
			var at := from.lerp(to, s)
			at.y = from.y - down * (s * s if falls else s)
			if not wet:
				at.y = maxf(at.y, ground(at) + float(one.get_meta(&"radius")))
				one.global_basis = Basis(turned) * Basis(Vector3.UP, roll * s)
			else:
				one.global_basis = Basis(turned.slerp(goal, smoothstep(0.0, minf(1.5 / seconds, 1.0), s)))
			one.global_position = at, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE if i == way.size() - 1 else Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
		await move.finished
		if falls or i == 0 and not wet:
			_splash(to, 26, 5.0)
	_coming -= 1
	_gathered.append(one)
	one.set_meta(&"berth", berth)
	Effects.play(get_parent(), one.global_position, Effects.bonk(), 0.6, -2.0)
	log_came.emit(_gathered.size())


## With its length along a direction, whichever end is nearer to it.
func _along(way: Vector3, now: Quaternion) -> Quaternion:
	var goal := way.normalized()
	var length := now * Vector3.UP
	if length.dot(goal) < 0.0:
		goal = -goal
	return Quaternion(length, goal) * now if length.dot(goal) < 0.9999 else now


func _way_from(at: Vector3) -> PackedVector3Array:
	var best := PackedVector3Array()
	var least := INF
	for course in courses:
		for i in course.size() - 1:
			var near := Geometry3D.get_closest_point_to_segment(at, course[i], course[i + 1])
			var far := Vector2(near.x - at.x, near.z - at.z).length()
			# Not up a waterfall, nor over the edge beside it.
			if absf(course[i].y - course[i + 1].y) > 0.1 or absf(near.y - at.y) > 3.5:
				continue
			if far < least:
				least = far
				best = PackedVector3Array([near])
				best.append_array(course.slice(i + 1))
	return best


func _process(delta: float) -> void:
	_clock += delta
	for i in _gathered.size():
		_gathered[i].global_position.y = _gathered[i].get_meta(&"berth").y + 0.05 * sin(_clock * 1.6 + i * 1.9)


# --- Small things ---------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	var pause := create_tween()
	pause.tween_interval(maxf(seconds, 0.01))
	await pause.finished


func _splash(at: Vector3, count: int, speed: float) -> void:
	Effects.burst(get_parent(), at, Vector3.UP, count, speed, 0.09, WATER, 1.1)


## Something round that lies along its own Y, to bump into.
func _lying_solid(radius: float, long: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.add_to_group(&"no_climb")
	_add_solid(body, radius, long, Transform3D.IDENTITY)
	return body


func _add_solid(body: StaticBody3D, radius: float, long: float, at: Transform3D) -> void:
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = radius
	round_shape.height = long
	shape.shape = round_shape
	shape.transform = at
	body.add_child(shape)


# --- Building it --------------------------------------------------------------------------------

func _build() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for one: Array in [[_cut_low, _stump, Vector3.ZERO], [_cut_high, _tree, _from_hinge(0.0)]]:
		var part: MeshInstance3D = one[0]
		part.material_override = _wood_paint()
		part.set_meta(&"no_look", true)
		part.position = one[2]
		(one[1] as Node3D).add_child(part)
	show_wood()
	S.part(_stump, _tapered([Vector2(-0.3, 1.34), Vector2(TreeWood.LOW, TreeWood.RADIUS)], 0.0, dice), Vector3.ZERO, S.BARK)
	for i in 7:
		var out := Basis(Vector3.UP, TAU * i / 7.0 + dice.randf_range(-0.2, 0.2)) * Vector3.BACK
		S.rod(_stump, out * 0.95 + Vector3.UP * 0.35, out * dice.randf_range(1.9, 2.4) + Vector3.DOWN * 0.18, dice.randf_range(0.2, 0.3), S.BARK)
	_butt = _piece(TreeWood.HIGH, BUTT, dice)
	for i in LOGS:
		_logs.append(_piece(BUTT + LOG * i, BUTT + LOG * (i + 1), dice))
	_top = _piece(BUTT + LOG * LOGS, TALL, dice)
	# A few dead branches, and then the crown.
	for i in 7:
		var high := 5.0 + i * 0.85
		var out := Basis(Vector3.UP, i * 2.3) * Vector3.BACK
		var on: Node3D = _butt if high < BUTT else _logs[clampi(int((high - BUTT) / LOG), 0, LOGS - 1)]
		var foot := Vector3.UP * (high - on.position.y - TreeWood.MIDDLE)
		S.rod(on, foot + out * 0.3, foot + out * dice.randf_range(0.8, 1.4) + Vector3.UP * 0.15, 0.06, S.BARK)
	var tiers := 9
	for i in tiers:
		var share := float(i) / (tiers - 1)
		var wide := lerpf(4.6, 1.1, pow(share, 0.9)) * dice.randf_range(0.92, 1.08)
		var deep := lerpf(4.4, 2.6, share)
		var cone := MeshInstance3D.new()
		var middle := lerpf(CROWN + 1.6, TALL - 0.6, share)
		var outline: Array[Vector2] = [Vector2(-deep / 2.0, wide * 0.25), Vector2(-deep * 0.42, wide), Vector2(deep / 2.0, 0.05)]
		cone.mesh = _tapered(outline, 0.13, dice, 11)
		cone.material_override = S.paint(GREENS[i % 3])
		cone.set_meta(&"no_look", true)
		cone.position = _from_hinge(middle) + Vector3(dice.randf_range(-0.2, 0.2), 0, dice.randf_range(-0.2, 0.2))
		cone.rotation.y = dice.randf() * TAU
		_tree.add_child(cone)
		_crown.append(cone)
	for i in 2:
		_crown[tiers - 1 - i].reparent(_top)


func _from_hinge(high: float) -> Vector3:
	return Vector3(0, high - TreeWood.MIDDLE, -TreeWood.HINGE_AT)


## A piece of the trunk, with its middle at its own zero.
func _piece(from: float, to: float, dice: RandomNumberGenerator) -> Node3D:
	var piece := Node3D.new()
	piece.position = _from_hinge((from + to) / 2.0)
	piece.set_meta(&"radius", (_radius(from) + _radius(to)) / 2.0)
	_tree.add_child(piece)
	var middle := (from + to) / 2.0
	var outline: Array[Vector2] = [Vector2(from - middle, _radius(from))]
	for one in TAPER:
		if one.x > from + 0.01 and one.x < to - 0.01:
			outline.append(Vector2(one.x - middle, one.y))
	outline.append(Vector2(to - middle, _radius(to)))
	S.part(piece, _tapered(outline, 0.05, dice), Vector3.ZERO, S.BARK)
	for end: Vector2 in [outline[0], outline[-1]]:
		var out := signf(end.x) * 0.01
		S.round_bar(piece, Vector3.UP * (end.x + out), end.y * 0.9, 0.02, S.PALE, S.ALONG_Y, 14)
		S.round_bar(piece, Vector3.UP * (end.x + out * 1.6), end.y * 0.4, 0.02, S.HEART, S.ALONG_Y, 14)
	return piece


## Something round about Y: `outline` is height and radius, from below. `rough` makes it uneven.
static func _tapered(outline: Array[Vector2], rough: float, dice: RandomNumberGenerator, sides := 14) -> ArrayMesh:
	var uneven := PackedFloat32Array()
	for i in sides:
		uneven.append(1.0 + dice.randf_range(-rough, rough))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var corner := func(k: int, i: int) -> Vector3:
		var turn := TAU * i / sides
		var out := outline[k].y * uneven[i % sides]
		return Vector3(sin(turn) * out, outline[k].x, cos(turn) * out)
	for k in outline.size() - 1:
		for i in sides:
			for one: Vector3 in [corner.call(k, i), corner.call(k + 1, i + 1), corner.call(k, i + 1), corner.call(k, i), corner.call(k + 1, i), corner.call(k + 1, i + 1)]:
				tool.add_vertex(one)
	for i in sides:
		for one: Vector3 in [Vector3.UP * outline[0].x, corner.call(0, i), corner.call(0, i + 1)]:
			tool.add_vertex(one)
		for one: Vector3 in [Vector3.UP * outline[-1].x, corner.call(outline.size() - 1, i + 1), corner.call(outline.size() - 1, i)]:
			tool.add_vertex(one)
	tool.generate_normals()
	return tool.commit()


static func _wood_paint() -> StandardMaterial3D:
	var matte := StandardMaterial3D.new()
	matte.vertex_color_use_as_albedo = true
	matte.vertex_color_is_srgb = true
	matte.roughness = 1.0
	matte.metallic_specular = 0.0
	return matte
