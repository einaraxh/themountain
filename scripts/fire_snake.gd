extends Node3D
## The fire snake in the middle of the quarry. It spits fireballs that rise a little and come down on
## the ground at the dwarf's feet, or on the wall if he climbs, and a glowing ring shows the place. Rock and
## whatever hangs under the crane stop them. In water it hides in its hole. The cog knocks it out for
## a while, and the boulder shuts it in for good.

const Works := preload("res://scripts/quarry_works.gd")
const Body := preload("res://scripts/stone_snake.gd")

const HOLE := 2.0
const STEPS := 22
## Where its head comes down when it is knocked out.
const DOWN_AT := Vector3(4.6, 0.75, 3.6)

enum Mark { GROUND, WALL, AIR }

## Seconds that it lies there after the cog has hit it.
@export var knocked_out := 17.0
@export var pause := 2.2
## The same while he climbs: he can't step aside there.
@export var climb_pause := 0.5
@export var ball_speed := 22.0
## How far a ball rises over the higher end of its way, in metres. The arc is drawn, not physics, so
## it always comes down on its mark.
@export var arc := 3.5
## How fast a ball turns after him on a wall, in metres a second.
@export var follows := 9.0
## His health is 60, so the fourth ball in a row kills him. It comes back when nothing has hit him for a while.
@export var damage := 15.0
## How near him a ball has to burst.
@export var blast := 1.5
@export var tall := 6.6
## Up here on foot he is out of its reach.
@export var safe_height := 24.0

var quarry: Node3D
var shut := false
var out_left := 0.0
## 0 in its hole, 1 up.
var up := 0.0

var _wait := 1.5
var _climbed := false
var _time := 0.0
var _body := Body.new()
var _head := _body.head
## Just after it has spat: it strikes forward.
var _strike := 0.0
var _balls: Array[Dictionary] = []
var _path: Array[MeshInstance3D] = []
var _seen_paint := _glow(Color(1.0, 0.15, 0.05))
var _hidden_paint := _glow(Color(0.75, 0.78, 0.8))
var _fire := _glow(Color(1.0, 0.55, 0.12))
var _stars := Node3D.new()


static func _glow(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return paint


func _ready() -> void:
	# Its hole: blackened, with a rim of split rock.
	HookWorks.drum(self, Vector3(0, 0.05, 0), HOLE, 0.1, Color(0.05, 0.03, 0.03), 12)
	Works.built(self, Transform3D.IDENTITY, func(works: ConceptWorks) -> void:
		works.b.solid_faces = false
		for i in 13:
			var turn := Basis(Vector3.UP, TAU * i / 13.0)
			(works.b as TileBuilder).use(TilePaint.DARK_ROCK, Color.WHITE * (0.8 + 0.12 * (i % 3)))
			works.b.stone(turn * Vector3(0, 0.12, HOLE + 0.25), Vector3(0.62, 0.42 + 0.14 * (i * 5 % 3), 0.5), 12))
	add_child(_body)
	add_child(_stars)
	for i in 4:
		HookWorks.box(_stars, Basis(Vector3.UP, TAU * i / 4.0) * Vector3(0, 0, 1.1), Vector3.ONE * 0.22, Color.WHITE).material_override = _glow(Color(1.0, 0.9, 0.35))
	for i in STEPS:
		_path.append(HookWorks.box(self, Vector3.ZERO, Vector3.ONE, Color.WHITE))
	_pose(0.0)


func reset() -> void:
	shut = false
	out_left = 0.0
	_wait = 1.5
	for ball in _balls:
		_put_out(ball)
	_balls.clear()


## The cog has hit it.
func knock_out() -> void:
	if not shut:
		out_left = knocked_out
		_wait = pause


## The boulder has.
func shove_in() -> void:
	shut = true
	out_left = 0.0


func is_awake() -> bool:
	return up > 0.95 and not shut and out_left <= 0.0 and quarry.player.health > 0.0


func mouth() -> Vector3:
	return _head.global_position - _head.global_basis.z * 2.4


## Where it hits something that falls on it.
func top() -> Vector3:
	return _head.global_position + Vector3.UP * 0.8 if out_left <= 0.0 and up > 0.3 and not shut else global_position + Vector3.UP * 0.8


func _physics_process(delta: float) -> void:
	_time += delta
	var before := out_left
	out_left = maxf(out_left - delta, 0.0)
	if before > 0.0 and out_left == 0.0 and not shut:
		quarry.hud.say("The snake wakes up", 2.0)
	var hides: bool = shut or quarry.full > 0.04
	up = move_toward(up, 0.0 if hides else 1.0, delta / (0.25 if hides else 1.2))
	_pose(delta)
	_fly(delta)
	var player: Player = quarry.player
	var goal := _goal(player)
	var way := path(mouth(), goal.at, goal.kind)
	var sees: bool = _is_in_reach(player) and way.reaches
	_show_path(way, sees)
	if not is_awake():
		_wait = maxf(_wait, 0.8)
		return
	if not sees:
		_wait = maxf(_wait, 0.5)
		return
	var climbs := player.is_on_wall_side()
	if climbs and not _climbed:
		_wait = minf(_wait, 0.15)
	_climbed = climbs
	_wait = minf(_wait, climb_pause if climbs else pause) - delta
	if _wait <= 0.0:
		_wait = climb_pause if climbs else pause
		_spit(goal)


func _is_in_reach(player: Player) -> bool:
	return player.state != Player.State.FLY and player.global_position.y - Player.HALF_HEIGHT < safe_height


## The ground under his feet, or the wall that he climbs. He gets away by moving. Only under the
## crane, where there is nothing near him, is it himself.
func _goal(player: Player) -> Dictionary:
	var at := player.global_position
	if quarry.pit_crane.rider:
		return {"at": at, "out": (mouth() - at).normalized(), "kind": Mark.AIR}
	if player.is_on_wall_side():
		at += _speed.limit_length(9.0) * at.distance_to(mouth()) / ball_speed
		return _wall_by(player, at)
	var hit := _ray(at, at + Vector3.DOWN * 40.0)
	return {"at": hit.position, "out": hit.normal, "kind": Mark.GROUND} if hit else {"at": at, "out": Vector3.UP, "kind": Mark.AIR}


func _wall_by(player: Player, at: Vector3) -> Dictionary:
	var hit := _ray(at + player.wall_normal * 0.3, at - player.wall_normal * 2.5)
	return {"at": hit.position if hit else at, "out": hit.normal if hit else player.wall_normal, "kind": Mark.WALL}


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [quarry.player.get_rid()]))


var _last := Vector3.ZERO
var _speed := Vector3.ZERO


# --- The way of a ball -----------------------------------------------------------------------

## What the arc leans towards. On the ground it comes down steeply, on a wall it goes nearly straight.
func _bend(from: Vector3, to: Vector3, kind: Mark) -> Vector3:
	if kind == Mark.GROUND:
		var over := from.lerp(to, 0.62)
		over.y = maxf(from.y, to.y) + arc
		return over
	return from.lerp(to, 0.5) + Vector3.UP * arc * 0.7


static func _along(from: Vector3, bend: Vector3, to: Vector3, t: float) -> Vector3:
	return from.lerp(bend, t).lerp(bend.lerp(to, t), t)


## The places on the way, and whether it gets to `to`.
func path(from: Vector3, to: Vector3, kind := Mark.GROUND) -> Dictionary:
	var points := PackedVector3Array([from])
	var bend := _bend(from, to, kind)
	for i in range(1, STEPS + 1):
		var next := _along(from, bend, to, float(i) / STEPS)
		var hit := _ray(points[-1], next)
		if hit and hit.position.distance_to(to) > 0.6:
			points.append(hit.position)
			return {"points": points, "reaches": false}
		points.append(next)
	return {"points": points, "reaches": true}


func _show_path(way: Dictionary, sees: bool) -> void:
	var points: PackedVector3Array = way.points
	var shown: bool = quarry.line_shown and up > 0.9 and not shut
	for i in STEPS:
		_path[i].visible = shown and i < points.size() - 1
		if _path[i].visible:
			HookWorks.stretch(_path[i], to_local(points[i]), to_local(points[i + 1]), 0.09)
			_path[i].material_override = _seen_paint if sees and is_awake() else _hidden_paint


func _spit(goal: Dictionary) -> void:
	_strike = 1.0
	var from := mouth()
	var bend := _bend(from, goal.at, goal.kind)
	var node := Node3D.new()
	quarry.add_child(node)
	node.global_position = from
	for i in 4:
		var lump := HookWorks.box(node, Vector3.ZERO, Vector3.ONE * [0.8, 0.6, 0.42, 0.28][i], Color.WHITE)
		lump.material_override = _glow([Color(1.0, 0.85, 0.35), Color(1.0, 0.6, 0.15), Color(0.95, 0.35, 0.08), Color(0.6, 0.15, 0.05)][i])
	var ring: Node3D = null
	if goal.kind != Mark.AIR:
		ring = Node3D.new()
		quarry.add_child(ring)
		var out: Vector3 = goal.out
		var side := out.cross(Vector3.RIGHT if absf(out.x) < 0.8 else Vector3.BACK).normalized()
		ring.global_transform = Transform3D(Basis(side, out, side.cross(out)), goal.at + out * 0.12)
		var torus := TorusMesh.new()
		torus.inner_radius = blast - 0.22
		torus.outer_radius = blast
		torus.rings = 20
		torus.ring_segments = 4
		var edge := HookWorks._put(ring, torus, Vector3.ZERO, Color.WHITE)
		edge.material_override = _glow(Color(1.0, 0.35, 0.05))
		HookWorks.drum(ring, Vector3.ZERO, blast - 0.2, 0.03, Color.WHITE, 20).material_override = _glow(Color(1.0, 0.4, 0.1, 0.35))
	_balls.append({"node": node, "ring": ring, "from": from, "to": goal.at, "kind": goal.kind, "time": 0.0, "whole": maxf(from.distance_to(goal.at) / ball_speed, 0.3), "way": bend - from})
	Effects.play(quarry, from, Effects.swish(), 0.6, 8.0)
	Effects.burst(quarry, from, (bend - from).normalized(), 8, 5.0, 0.08, Color(1.0, 0.6, 0.2), 0.4)


func _put_out(ball: Dictionary) -> void:
	ball.node.queue_free()
	if ball.ring:
		ball.ring.queue_free()


func _fly(delta: float) -> void:
	var player: Player = quarry.player
	_speed = _speed.lerp((player.global_position - _last) / delta, 1.0 - exp(-8.0 * delta))
	_last = player.global_position
	for ball: Dictionary in _balls.duplicate():
		if ball.kind == Mark.WALL and player.is_on_wall_side() and _is_in_reach(player):
			ball.to = (ball.to as Vector3).move_toward(_wall_by(player, player.global_position).at, follows * delta)
			ball.ring.global_position = ball.to + player.wall_normal * 0.12
		var last := _where(ball, ball.time)
		ball.time += delta
		var next := _where(ball, ball.time)
		ball.way = next - last
		var node: Node3D = ball.node
		node.global_position = next
		for i in node.get_child_count():
			(node.get_child(i) as Node3D).global_position = _where(ball, maxf(ball.time - 0.035 * i, 0.0))
			(node.get_child(i) as Node3D).rotation = Vector3(ball.time * 9.0, ball.time * 7.0, 0)
		var end := Vector3.INF
		for one: HookLoad in quarry.loads:
			if Geometry3D.get_closest_point_to_segment(one.global_position, last, next).distance_to(one.global_position) < HookLoad.RADIUS:
				end = next
		var near := Geometry3D.get_closest_point_to_segment(player.global_position, last, next)
		if end == Vector3.INF:
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(last, next, 1, [player.get_rid()]))
			if hit:
				end = hit.position
		var direct := end == Vector3.INF and near.distance_to(player.global_position) < 0.85
		if direct:
			end = near
		if end == Vector3.INF and ball.time >= ball.whole:
			end = ball.to
		if end != Vector3.INF:
			_burst(ball, end, direct)
		elif next.y < quarry.level():
			_balls.erase(ball)
			_put_out(ball)


func _where(ball: Dictionary, time: float) -> Vector3:
	return _along(ball.from, _bend(ball.from, ball.to, ball.kind), ball.to, minf(time / ball.whole, 1.0))


func _burst(ball: Dictionary, at: Vector3, direct: bool) -> void:
	_balls.erase(ball)
	_put_out(ball)
	Effects.play(quarry, at, Effects.boom(), 1.5, 2.0)
	Effects.burst(quarry, at, Vector3.UP, 18, 6.0, 0.09, Color(1.0, 0.55, 0.15), 0.6)
	Effects.flash(quarry, at + Vector3.UP * 0.5, Color(1.0, 0.6, 0.25), 3.0)
	var player: Player = quarry.player
	var to := player.global_position - at
	if not direct:
		if to.length() > blast:
			return
		# Not round a corner.
		var from := at - (ball.way as Vector3).normalized() * 0.3
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, player.global_position, 1, [player.get_rid()])).is_empty():
			return
	var climbed := player.is_on_wall_side()
	player.take_bite(at, damage)
	if climbed and player.health > 0.0:
		var out := global_position - player.global_position
		out.y = 0.0
		player.knock_loose(out.normalized() * 3.0 + Vector3.UP)


# --- How it moves ----------------------------------------------------------------------------------

func _pose(delta: float) -> void:
	var player: Player = quarry.player if quarry else null
	var goal := Vector3(0, tall, 0)
	var way := _body.way
	if player:
		way = player.global_position - global_position
		way.y = 0.0
		way = way.normalized() if way.length() > 0.5 else _body.way
	var slow := 5.0
	var is_out := out_left > 0.0
	_strike = move_toward(_strike, 0.0, delta * 3.0)
	_body.down = move_toward(_body.down, 1.0 if is_out else 0.0, delta * (2.6 if is_out else 0.9))
	_body.out = up
	if is_out:
		goal = DOWN_AT
		slow = 7.0
	else:
		_body.way = way
		goal += Vector3(sin(_time * 1.1) * 0.6, sin(_time * 1.7) * 0.25, cos(_time * 0.9) * 0.6)
		# It draws back before it spits, strikes forward as it does, and ducks for what hangs over it.
		var draws := clampf(1.0 - _wait / 0.5, 0.0, 1.0) if is_awake_and_ready() else 0.0
		goal += way * (_strike * 2.2 - draws * 1.4) - Vector3.UP * _strike * 0.8
		slow = 5.0 + 8.0 * _strike
		if player and quarry.pit_crane.rider and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() < 5.5:
			goal.y = 3.4
	_body.follow(goal, delta, slow)
	_stars.visible = is_out
	_stars.position = _head.position + Vector3.UP * 1.7
	_stars.rotation.y = _time * 3.0
	var gape := 0.0
	if is_out:
		_head.basis = _head.basis.orthonormalized().slerp(Basis.looking_at(Vector3(DOWN_AT.x, -0.4, DOWN_AT.z).normalized()) * Basis(Vector3.BACK, 0.35), 1.0 - exp(-6.0 * delta))
		gape = 0.3
	elif player:
		var look := player.global_position - _head.global_position
		look = look.normalized() if look.length() > 0.5 else Vector3.FORWARD
		if absf(look.y) < 0.95:
			_head.basis = _head.basis.orthonormalized().slerp(Basis.looking_at(look), 1.0 - exp(-10.0 * delta))
		gape = 0.62 * maxf(clampf(1.0 - _wait / 0.5, 0.0, 1.0), _strike) if is_awake_and_ready() else 0.06
	_body.jaw.rotation.x = -maxf(gape, 0.05 + 0.03 * sin(_time * 3.0))
	_body.thread()


func is_awake_and_ready() -> bool:
	return quarry != null and is_awake()
