class_name Splatter
extends Node3D
## What is left of an enemy. Pieces shoot out low in a cone away from the hit, slide
## over the floor and brake hard, in a spray of fine blood. A long smear is on the floor
## at once, and the legs and larger chunks paint streaks behind them as they slide.
## The pieces move by a few simple rules of their own instead of real physics, so they
## slide the way they should and many can fly at once.

## SHOT is a long, narrow spray, BLAST a wide one. CHOP is slower, with fewer and
## larger chunks.
enum Kind { SHOT, BLAST, CHOP }

const STYLES: Dictionary[Kind, Dictionary] = {
	Kind.SHOT: {"cone": 40.0, "slow": 5.0, "fast": 14.0, "drops": 90, "spray": 17.0, "spots": 14, "far": 5.5},
	Kind.BLAST: {"cone": 85.0, "slow": 5.0, "fast": 12.0, "drops": 80, "spray": 14.0, "spots": 14, "far": 4.5},
	Kind.CHOP: {"cone": 50.0, "slow": 4.0, "fast": 8.0, "drops": 36, "spray": 9.0, "spots": 7, "far": 2.4},
}
const BLOOD := Color(0.33, 0.55, 0.05)
const STAIN := Color(0.17, 0.31, 0.03)
const SHELL := Color(0.15, 0.12, 0.18)
const SOLID := 1 | 4 | 8
const GRAVITY := 20.0
## Metres per second lost each second while sliding.
const BRAKE := 17.0
const SHARDS := 14
const SMEARS := 5
## Legs glide further and faster than the rest: times the speed, and their own brake.
const GLIDE := 2.8
const GLIDE_BRAKE := 45.0
## With more loose pieces around than this, new kills leave fewer.
const CROWDED := 170
## Seconds it takes the remains to sink into the ground.
const SINK_TIME := 1.2

static var _shards: Array[Mesh] = []
static var _chunks: Array[Mesh] = []
static var _smears: Array[Mesh] = []
static var _paint: StandardMaterial3D
static var _loose := 0


class Piece:
	var node: Node3D
	var velocity: Vector3
	var turn: float
	var tumble: Vector3
	## How it comes to rest: 0 as it is, 1 with its length along the floor, 2 on its side.
	var lie := 0
	var thickness := 0.05
	var brake := BRAKE
	## Half the width of the streak it paints on the floor, 0 for none.
	var wet := 0.0
	var streak: MeshInstance3D
	var streak_from: Vector3
	## How far down it is gone from sight.
	var depth := 0.1
	var landed := false
	var still := false
	## Counts ticks. Sliding pieces look for walls and floor only now and then.
	var tick := randi_range(0, 5)


var _pieces: Array[Piece] = []
var _style: Dictionary
var _forward := Vector3.FORWARD
var _age := 0.0
var _rest_time := randf_range(3.2, 4.2)
## How many times faster than normal everything flies. It ends up in the same places.
var _haste := 1.0
var _spots: MeshInstance3D
var _marks: Array[MeshInstance3D] = []


## Starts one where the enemy stood. Add pieces with `throw` and `shatter`.
static func start(stage: Node3D, at: Vector3, away: Vector3, kind: Kind, amount := 1.0, haste := 1.0) -> Splatter:
	var splatter := Splatter.new()
	splatter._haste = haste
	splatter._style = STYLES[kind]
	splatter._forward = (away * Vector3(1, 0, 1)).normalized()
	if splatter._forward == Vector3.ZERO:
		splatter._forward = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	stage.add_child(splatter)
	splatter.global_position = at
	splatter._spray(roundi(splatter._style.drops * amount))
	splatter._stain(roundi(splatter._style.spots * amount), amount)
	splatter._smear(amount)
	return splatter


## Takes over an existing node, such as a leg, and sends it flying.
## `wet` is how wide a streak it paints, and `glides` sends it further.
func throw(node: Node3D, lie := 0, thickness := 0.04, wet := 0.0, glides := false) -> void:
	if node.get_parent():
		node.reparent(self)
	else:
		add_child(node)
	node.reset_physics_interpolation()
	var piece := Piece.new()
	piece.node = node
	piece.lie = lie
	piece.thickness = thickness
	piece.depth = thickness * 3.0 + 0.08
	var half := deg_to_rad(_style.cone) / 2.0
	# Those near the middle of the cone go furthest.
	var aside := randf_range(-1.0, 1.0)
	var speed: float = lerpf(_style.slow, _style.fast, randf() * (1.0 - 0.5 * absf(aside)))
	if glides:
		speed *= GLIDE
		piece.brake = GLIDE_BRAKE
	piece.wet = wet
	piece.velocity = _forward.rotated(Vector3.UP, aside * half) * speed + Vector3.UP * randf_range(0.0, 0.8 if glides else 2.6)
	piece.turn = randf_range(6.0, 22.0) * [-1.0, 1.0].pick_random()
	piece.tumble = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * speed * 0.7
	_pieces.append(piece)
	_loose += 1


## A body too big to burst. It slides back a little and drops flat, its legs give way to
## all sides and blood runs out under it. `body` has its feet at y = 0 and `legs` hold
## two bones each, laid out along x.
func collapse(body: Node3D, trunk: Array[Node3D], legs: Array[Node3D], size: float) -> void:
	body.reparent(self)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var piece := Piece.new()
	piece.node = body
	piece.still = true
	piece.depth = 0.95 * size
	_pieces.append(piece)
	_loose += 1

	var space := get_world_3d().direct_space_state
	var end := body.global_position
	for far: float in [0.9, 0.45, 0.0]:
		var to := body.global_position + _forward * far * size
		var chest := Vector3.UP * 0.4 * size
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(body.global_position + chest, to + chest + _forward * 0.5 * size, SOLID)):
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + chest, to + Vector3.DOWN * 0.6 * size, SOLID))
		if ground:
			end = ground.position
			break

	const DROP := 0.1
	var fall := create_tween().set_parallel()
	fall.tween_property(body, "global_position", end + Vector3.DOWN * DROP * size, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	fall.tween_property(body, "rotation", Vector3(0, body.rotation.y + randf_range(-0.35, 0.35), 0), 0.3)
	body.scale = Vector3(1.2, 0.75, 1.2) * size
	fall.tween_property(body, "scale", Vector3.ONE * size, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var roll: float = randf_range(0.2, 0.4) * [-1.0, 1.0].pick_random()
	for part in trunk:
		fall.tween_property(part, "rotation", part.rotation + Vector3(-0.25, 0.0, roll), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	for leg in legs:
		var side: float = leg.get_meta(&"side")
		var floor_y := DROP + 0.03 - leg.position.y
		# Some fold up, the others lie stretched out.
		var folded := randf() < 0.35
		var knee := Vector3(side * randf_range(0.3, 0.42), 0.12 if folded else floor_y * 0.6, 0)
		var foot := Vector3(side * (randf_range(0.35, 0.5) if folded else randf_range(0.76, 0.9)), floor_y, randf_range(-0.22, 0.22))
		var time := randf_range(0.16, 0.36)
		fall.tween_property(leg, "rotation:z", 0.0, time)
		_lay(fall, leg.get_child(0), Vector3.ZERO, knee, time)
		_lay(fall, leg.get_child(1), knee, foot, time)
	_pool(end, 0.62 * size)


static func _lay(tween: Tween, bone: Node3D, from: Vector3, to: Vector3, time: float) -> void:
	var goal := Transform3D(Basis.looking_at(to - from, Vector3.BACK), (from + to) / 2.0)
	var start := bone.transform
	tween.tween_method(func(share: float) -> void: bone.transform = start.interpolate_with(goal, share), 0.0, 1.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)


## A puddle that spreads slowly.
func _pool(at: Vector3, radius: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = []
	for i in 11:
		var a := TAU * i / 11.0
		rim.append(Vector3(cos(a), 0, sin(a)) * radius * randf_range(0.7, 1.2))
	for i in 11:
		for corner: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % 11]]:
			tool.set_color(STAIN)
			tool.add_vertex(corner)
	var pool := _mark()
	pool.mesh = tool.commit()
	pool.global_position = at + Vector3.UP * 0.035
	pool.scale = Vector3.ONE * 0.3
	pool.visible = true
	create_tween().tween_property(pool, "scale", Vector3.ONE, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## An open wound on a part that stays whole, turned to `out`.
func wound(on: Node3D, at: Vector3, out: Vector3, radius: float) -> void:
	var flesh := MeshInstance3D.new()
	flesh.mesh = _some_chunk()
	flesh.set_meta(&"no_look", true)
	flesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(flesh)
	# The flesh of a lump is on its underside.
	flesh.global_transform = Transform3D(Basis(Quaternion(Vector3.DOWN, out.normalized())).scaled(Vector3(1.0, 0.45, 1.0) * radius), at)


## Large lumps of the body, half shell and half flesh.
func lumps(at: Vector3, radius: float, count: int, bulk := 1.0) -> void:
	for i in count:
		var lump := MeshInstance3D.new()
		lump.mesh = _some_chunk()
		lump.set_meta(&"no_look", true)
		var size := radius * randf_range(0.42, 0.68) * bulk
		add_child(lump)
		lump.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * size),
				at + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.5), randf_range(-1, 1)) * radius * 0.5)
		throw(lump, 0, size * 0.6, size * 0.6)


## Breaks a round part of the body into jagged shards: dark shell outside, wet inside.
func shatter(at: Vector3, radius: float, count: int) -> void:
	if _loose > CROWDED:
		count = ceili(count / 3.0)
	for i in count:
		var shard := MeshInstance3D.new()
		shard.mesh = _some_shard()
		shard.set_meta(&"no_look", true)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var size := radius * randf_range(0.7, 1.15) * clampf(2.4 / sqrt(count), 0.65, 1.3)
		add_child(shard)
		shard.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * size),
				at + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * radius * 0.6)
		throw(shard, 0, size * 0.35)


func _exit_tree() -> void:
	_loose -= _pieces.size()
	_pieces.clear()


func _physics_process(delta: float) -> void:
	_age += delta
	var space := get_world_3d().direct_space_state
	var steps := ceili(_haste)
	for piece in _pieces:
		for step in steps:
			if piece.still:
				break
			_move(piece, space, delta * _haste / steps)
	if _age > _rest_time:
		var left := 1.0 - (_age - _rest_time) / SINK_TIME
		if left <= 0.0:
			queue_free()
			return
		for piece in _pieces:
			piece.node.global_position.y -= piece.depth * delta / SINK_TIME
		if _spots:
			_spots.transparency = 1.0 - left
		for mark in _marks:
			mark.transparency = 1.0 - left


func _move(piece: Piece, space: PhysicsDirectSpaceState3D, delta: float) -> void:
	var node := piece.node
	var from := node.global_position
	var flat := Vector3(piece.velocity.x, 0, piece.velocity.z)
	piece.tick += 1
	if piece.tick % 3 == 0:
		# Far enough ahead for the ticks until the next look.
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + flat * delta * 3.0 + flat.normalized() * 0.08, SOLID))
		if wall and wall.normal.y < 0.6:
			piece.streak = null
			flat = flat.bounce((wall.normal * Vector3(1, 0, 1)).normalized()) * 0.35
	if not piece.landed and piece.brake != BRAKE:
		flat = flat.move_toward(Vector3.ZERO, piece.brake * delta) # So fast that they would fly too far.
	var fall := piece.velocity.y - GRAVITY * delta
	var to := from + (flat + Vector3.UP * fall) * delta
	if piece.landed and piece.tick % 3 != 0 and piece.velocity.y == 0.0:
		to.y = from.y
		_slide(piece, flat, to, delta)
		return
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(to.x, from.y + 0.25, to.z), Vector3(to.x, minf(to.y, from.y) - piece.thickness - 0.06, to.z), SOLID))
	if floor_hit and fall <= 0.0:
		piece.landed = true
		to.y = floor_hit.position.y + piece.thickness
		fall = -fall * 0.2 if fall < -4.0 else 0.0
		_slide(piece, flat, to, delta)
		piece.velocity.y = fall
		return
	piece.streak = null
	node.global_rotate(Vector3.UP, piece.turn * delta)
	if not piece.landed and piece.tumble.length() > 0.01:
		node.global_rotate(piece.tumble.normalized(), piece.tumble.length() * delta)
	piece.velocity = flat + Vector3.UP * fall
	node.global_position = to


## Flat on the floor it spins like a coaster, slower as it slows down.
func _slide(piece: Piece, flat: Vector3, to: Vector3, delta: float) -> void:
	flat = flat.move_toward(Vector3.ZERO, piece.brake * delta)
	piece.node.global_rotate(Vector3.UP, piece.turn * clampf(flat.length() / 5.0, 0.0, 1.0) * delta)
	_lie_down(piece, delta)
	piece.velocity = flat
	piece.node.global_position = to
	_paint_behind(piece, to + Vector3.DOWN * (piece.thickness - 0.025))
	piece.still = flat.length() < 0.05 and _age * _haste > 0.6


func _lie_down(piece: Piece, delta: float) -> void:
	if piece.lie == 0:
		return
	var axis := piece.node.global_basis.z.normalized()
	var goal := (axis * Vector3(1, 0, 1)).normalized() if piece.lie == 1 else Vector3.UP * (1.0 if axis.y >= 0.0 else -1.0)
	var turn := axis.cross(goal)
	if turn.length() > 0.001:
		piece.node.global_rotate(turn.normalized(), axis.angle_to(goal) * minf(delta * 14.0, 1.0))


# --- Blood --------------------------------------------------------------------

func _spray(count: int) -> void:
	if count > 0:
		spray(self, global_position, _forward, count, _style.spray, _style.cone, _haste)


## Fine drops, stretched along the way they fly.
static func spray(stage: Node3D, at: Vector3, forward: Vector3, count: int, speed: float, cone: float, haste := 1.0) -> void:
	var drop := BoxMesh.new()
	drop.size = Vector3(0.022, 0.13, 0.022)
	var p := CPUParticles3D.new()
	p.mesh = drop
	p.material_override = paint()
	p.color = BLOOD
	p.amount = count
	p.lifetime = 0.5
	p.speed_scale = sqrt(haste) # Still long enough to be seen.
	p.one_shot = true
	p.explosiveness = 1.0
	p.particle_flag_align_y = true
	p.direction = forward + Vector3.UP * 0.22
	p.spread = cone / 2.0
	p.flatness = 0.55
	p.gravity = Vector3.DOWN * 13.0
	p.initial_velocity_min = speed * 0.2
	p.initial_velocity_max = speed
	p.damping_min = 6.0
	p.damping_max = 14.0
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.emitting = true


## Spots on the floor, long ones that point away from the hit. One mesh for all of them.
func _stain(count: int, amount: float) -> void:
	var space := get_world_3d().direct_space_state
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var found := 0
	for i in count:
		var aside := randf_range(-1.0, 1.0) * deg_to_rad(_style.cone) / 2.0
		var way := _forward.rotated(Vector3.UP, aside)
		var out := randf()
		var from: Vector3 = global_position + way * out * _style.far + Vector3.UP * 0.3
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, from, SOLID)).is_empty():
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, SOLID))
		if hit.is_empty() or hit.normal.y < 0.6:
			continue
		found += 1
		var along: Vector3 = (way - hit.normal * way.dot(hit.normal)).normalized()
		var across: Vector3 = along.cross(hit.normal)
		var size := randf_range(0.06, 0.2) * sqrt(amount) * (1.3 - out * 0.7)
		var middle: Vector3 = hit.position + hit.normal * 0.02 - global_position
		var rim: Array[Vector3] = []
		for k in 7:
			var a := TAU * k / 7.0
			rim.append(middle + (along * cos(a) * (1.2 + out * 2.2) + across * sin(a)) * size * randf_range(0.6, 1.15))
		for k in 7:
			for corner: Vector3 in [middle, rim[k], rim[(k + 1) % 7]]:
				tool.set_color(STAIN)
				tool.add_vertex(corner)
	if found == 0:
		return
	_spots = MeshInstance3D.new()
	_spots.mesh = tool.commit()
	_spots.material_override = paint()
	_spots.set_meta(&"no_look", true)
	_spots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spots.visible = false
	add_child(_spots)
	# The drops need a moment to come down.
	var tween := create_tween()
	tween.tween_interval(0.14 / _haste)
	tween.tween_callback(_spots.show)


## Long smears that are there from the first moment: a big one along the hit and two
## thinner ones beside it.
func _smear(amount: float) -> void:
	var space := get_world_3d().direct_space_state
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 2.0, SOLID))
	if down.is_empty() or down.normal.y < 0.6:
		return
	for i in 3:
		var way := _forward.rotated(Vector3.UP, 0.0 if i == 0 else deg_to_rad(_style.cone) * randf_range(0.15, 0.4) * (1.0 if i == 1 else -1.0))
		var long: float = _style.far * randf_range(0.6, 0.75) * sqrt(amount) * (1.0 if i == 0 else randf_range(0.45, 0.75))
		var from: Vector3 = down.position - way * 0.25
		# Shorter if there is a wall in the way or the floor ends.
		for attempt in 3:
			var to: Vector3 = down.position + way * long
			var end := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.5, to + Vector3.DOWN * 0.5, SOLID))
			if end and end.normal.y > 0.6 and space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to + Vector3.UP * 0.3, SOLID)).is_empty():
				_stretch(_mark(), from + Vector3.UP * 0.03, end.position + Vector3.UP * 0.03, (0.42 if i == 0 else 0.2) * sqrt(amount))
				break
			long *= 0.5


## The streak behind a sliding piece reaches from where it touched down to where it is.
func _paint_behind(piece: Piece, to: Vector3) -> void:
	if piece.wet <= 0.0:
		return
	if piece.streak == null:
		if _loose > CROWDED:
			piece.wet = 0.0
			return
		piece.streak = _mark()
		piece.streak_from = to
	_stretch(piece.streak, piece.streak_from, to, piece.wet)


func _mark() -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	mark.mesh = _some_smear()
	mark.material_override = paint()
	mark.set_meta(&"no_look", true)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mark.visible = false
	add_child(mark)
	_marks.append(mark)
	return mark


static func _stretch(mark: MeshInstance3D, from: Vector3, to: Vector3, half_width: float) -> void:
	var along := to - from
	if along.length() < 0.05:
		return
	var across := Vector3.UP.cross(along).normalized() * half_width
	mark.global_transform = Transform3D(Basis(across, along.cross(across).normalized(), along), from)
	mark.visible = true


# --- Shards -------------------------------------------------------------------

## Flat colours from the mesh itself, shared by everything here.
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _paint


static func _some_shard() -> Mesh:
	if _shards.is_empty():
		for i in SHARDS:
			_shards.append(_make_shard())
	return _shards.pick_random()


static func _some_chunk() -> Mesh:
	if _chunks.is_empty():
		for i in SHARDS:
			_chunks.append(_make_chunk())
	return _chunks.pick_random()


static func _some_smear() -> Mesh:
	if _smears.is_empty():
		for i in SMEARS:
			_smears.append(_make_smear())
	return _smears.pick_random()


## A flat smear along z from 0 to 1, up to 1 to either side: ragged strands that start
## and end at different places, with bare floor between them and drips at the far end.
static func _make_smear() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STRANDS := 7
	var longest := randi_range(2, 4)
	for strand in STRANDS:
		var out := (strand - (STRANDS - 1) / 2.0) / (STRANDS / 2.0)
		var from := absf(out) * 0.16 + randf_range(0.0, 0.1)
		var to := 0.86 if strand == longest else randf_range(0.35, 0.8) * (1.0 - 0.3 * absf(out))
		var wide := randf_range(0.09, 0.2)
		var points: Array[Vector3] = []
		var halves: Array[float] = []
		for step in 7:
			var part := step / 6.0
			# They spread a little on the way out.
			points.append(Vector3(out * lerpf(0.7, 1.0, part) + randf_range(-0.04, 0.04), 0, lerpf(from, to, part)))
			halves.append(0.0 if step == 0 or step == 6 else wide * (1.15 - part * 0.8) * randf_range(0.6, 1.3))
		for step in 6:
			var a := points[step]
			var b := points[step + 1]
			var x := Vector3.RIGHT * halves[step]
			var y := Vector3.RIGHT * halves[step + 1]
			for corner: Vector3 in [a - x, b - y, b + y, a - x, b + y, a + x]:
				tool.set_color(STAIN)
				tool.add_vertex(corner)
		# A drip or two that flew ahead of the strand.
		for drip in randi_range(1, 2):
			var at := points[6] + Vector3(randf_range(-0.06, 0.06), 0, 0.04 + drip * 0.045)
			var size := randf_range(0.04, 0.09)
			for corner: Vector3 in [Vector3(-1, 0, 0), Vector3(0, 0, 0.35), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -0.2)]:
				tool.set_color(STAIN)
				tool.add_vertex(at + corner * size)
	return tool.commit()


## An uneven lump with a radius of about 1: shell on top, torn flesh below.
static func _make_chunk() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rims: Array = [[], [], []]
	for row in 3:
		for i in 6:
			var a := TAU * (i + 0.5 * row) / 6.0
			var wide: float = [0.65, 1.0, 0.6][row] * randf_range(0.75, 1.15)
			rims[row].append(Vector3(cos(a) * wide, [0.5, 0.0, -0.45][row] + randf_range(-0.12, 0.12), sin(a) * wide))
	for i in 6:
		var k := (i + 1) % 6
		_face(tool, [Vector3(0, 0.75, 0), rims[0][i], rims[0][k]], SHELL * randf_range(0.9, 1.8))
		_face(tool, [rims[0][i], rims[1][i], rims[0][k]], SHELL * randf_range(0.8, 1.6))
		_face(tool, [rims[0][k], rims[1][i], rims[1][k]], SHELL * randf_range(0.8, 1.6))
		_face(tool, [rims[1][i], rims[2][i], rims[1][k]], BLOOD * randf_range(0.6, 1.0))
		_face(tool, [rims[1][k], rims[2][i], rims[2][k]], BLOOD * randf_range(0.6, 1.0))
		_face(tool, [Vector3(0, -0.5, 0), rims[2][k], rims[2][i]], BLOOD * randf_range(0.8, 1.2))
	var mesh := tool.commit()
	mesh.surface_set_material(0, paint())
	return mesh


## A jagged splinter of a hollow ball with a radius of 1, centred on itself.
static func _make_shard() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := randi_range(3, 5)
	var rim: Array[Vector3] = []
	for i in corners:
		var a := TAU * (i + randf_range(-0.3, 0.3)) / corners
		var wide := randf_range(0.45, 1.0)
		rim.append(Vector3(cos(a) * wide, sqrt(maxf(1.0 - wide * wide, 0.0)) - 0.75, sin(a) * wide))
	var top := Vector3(0, 0.3, 0)
	var tip := Vector3(randf_range(-0.25, 0.25), -0.3, randf_range(-0.25, 0.25))
	for i in corners:
		var next := rim[(i + 1) % corners]
		_face(tool, [top, rim[i], next], SHELL * randf_range(0.8, 2.0))
		_face(tool, [tip, next, rim[i]], BLOOD * randf_range(0.6, 1.25))
	var mesh := tool.commit()
	mesh.surface_set_material(0, paint())
	return mesh


static func _face(tool: SurfaceTool, corners: Array, color: Color) -> void:
	color.a = 1.0
	for corner: Vector3 in corners:
		tool.set_color(color)
		tool.add_vertex(corner)
