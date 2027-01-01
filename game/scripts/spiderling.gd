class_name Spiderling
extends DuelSpider
## The smallest spider: it runs right up to him and bites at once, without a warning. Nobody
## dodges that; there is only killing it first. Then it eases back and comes again. Now and then
## it jumps in his face from a distance instead, or runs up a wall and jumps from there.
## Anything kills it. Of those that reach his face, one sometimes holds on. That doesn't
## hurt, and it lets go when he swings or rolls.

@export_group("Spiderling")
@export var run_speed := 6.5
## It bites the moment he is this near.
@export var nip_range := 1.15
## Seconds it takes to ease back out of the bite.
@export var ease_time := 0.4
## Seconds it pulls itself back before a jump.
@export var coil := 0.34
## How often it jumps from afar instead, as a share of its attacks, and between which
## distances. It flies this fast.
@export var leaps := 0.3
@export var jump_range := Vector2(2.4, 4.4)
@export var jump_speed := 8.5
## How often it goes for a wall first, how far away that may be, and how fast it climbs.
@export var climbs := 0.3
@export var wall_reach := 6.0
@export var climb_speed := 3.6
## From up there it jumps when he is this near along the ground, or after so many seconds.
@export var wall_range := 6.5
@export var wall_patience := 5.0
## Seconds between coming down and running at him again.
@export var rest := 0.55
@export var bounce_speed := 4.5
## How often it holds on, as a share of its bites, and for how long at most.
@export var clings := 0.15
@export var cling_time := 6.0

## This many may be at him at once.
const AT_HIM := 3
## Above the middle of his head.
const PERCH := 0.27
const GRIP := 26.0
## Joints of a leg drawn in, and one that reaches out.
const COILED: Array[float] = [1.25, -0.75, -1.75]

## The one that sits on his head.
static var _rider: Spiderling = null

var _bit := false
## 1 in the moment it bites, and 0 when it has eased back.
var _snap := 0.0
## What it has set its mind on this time.
var _leaps := false
## Where the wall is that it runs for, if any, and which way is out of it.
var _wall_at := Vector3.INF
var _wall: WallWalk
var _wall_time := 0.0
var _top := 2.0


func mob_state_name() -> String:
	if is_riding():
		return "Clinging"
	if _wall:
		return "Pounce Windup" if mode == Mode.WIND_UP else "Wall Crawl"
	if mode == Mode.WIND_UP:
		return "Pounce Windup"
	return super()


func _own_size() -> float:
	return 0.62


func _ready() -> void:
	brood = true
	bite_damage = 4.0
	heft = 1.0
	super()
	extra_height = -0.7
	if fixed_health <= 0:
		hit_points = 1
		health = 1
	if clings > 0.0:
		if fixed_health <= 0:
			prey.axe.swung.connect(let_go)
		else:
			prey.tool_changed.connect(_watch_melee)
			_watch_melee()
		var roll := get_tree().get_first_node_in_group(DodgeRoll.GROUP) as DodgeRoll
		if roll:
			roll.rolled.connect(let_go)


func _watch_melee() -> void:
	if not is_instance_valid(prey) or prey.tool_index < 0 or prey.tool_index >= prey.tools.size():
		return
	var melee := prey.tools[prey.tool_index] as Axe
	if melee and not melee.swung.is_connected(let_go):
		melee.swung.connect(let_go)


func _build() -> void:
	var looks := BroodBody.new(BroodBody.Kind.SMALL, visual)
	_body = looks.body
	_head = looks.head
	_legs = looks.legs


func _stare(size: float) -> void:
	BroodBody.stare(_head, size)


## Out of an egg, thrown that way.
func burst_out(away: Vector3) -> void:
	_bounce(away, randf_range(6.0, 7.5), randf_range(3.2, 4.2))
	visual.scale = Vector3.ONE * 0.3 * _size
	create_tween().tween_property(visual, "scale", Vector3.ONE * _size, 0.12)


func is_newborn() -> bool:
	return _age < 0.35


## It is alive or dead, never weak.
func can_be_finished() -> bool:
	return false


func is_riding() -> bool:
	return _rider == self


func is_pressuring_melee(target: Player) -> bool:
	if super(target):
		return true
	return prey == target and health > 0 and not is_riding() and (_snap > 0.0 \
			or (mode == Mode.STALK and _flat_to(target.global_position).length_squared() < pow(nip_range + 0.4, 2.0)))


func _may_attack() -> bool:
	return get_tree().get_nodes_in_group(&"enemies").filter(func(other: Node) -> bool:
		return other is Spiderling and other != self and (other as Spiderling).mode in [Mode.WIND_UP, Mode.POUNCE]).size() < AT_HIM


func _physics_process(delta: float) -> void:
	_left -= delta
	_age += delta
	_snap = move_toward(_snap, 0.0, delta / ease_time)
	if is_riding():
		_ride()
		return
	if _wall:
		_on_the_wall(delta)
		return
	var to := _flat_to(prey.global_position)
	var way := to.normalized() if to.length() > 0.05 else _heading
	var wanted := Vector3.ZERO
	match mode:
		Mode.STALK:
			wanted = _run(to, way, delta)
		Mode.WIND_UP:
			_turn(way, delta, 14.0)
			if _left <= 0.0:
				_jump(_face_of_him())
		Mode.POUNCE:
			if not _bit and _reaches_him():
				_nip()
			elif is_on_floor() and _left < 0.0:
				_go(Mode.RECOVER, rest)
		Mode.TUMBLE:
			if is_on_floor() and _left < 0.0:
				_go(Mode.RECOVER, rest * randf_range(0.5, 1.2))
		_:
			_turn(way, delta, 10.0)
			if _left <= 0.0:
				_make_up_its_mind()
	if is_on_floor():
		var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wanted, GRIP * delta * (1.0 if mode != Mode.STALK else 2.0))
		velocity = Vector3(flat.x, velocity.y, flat.z)
	velocity.y -= PULL * delta
	if mode == Mode.STALK and is_on_wall() and is_on_floor() and not _wall_at.is_finite():
		velocity.y = 6.0
	move_and_slide()
	if global_position.y < LOWEST:
		finish(global_position, Vector3.FORWARD)
		return
	_pose_body(delta, Vector3(velocity.x, 0, velocity.z).length())


func _face_of_him() -> Vector3:
	return prey.global_position + Vector3.UP * 0.3


func _reaches_him() -> bool:
	return _face_of_him().distance_to(global_position + Vector3.UP * 0.15) < 0.62


func _make_up_its_mind() -> void:
	_go(Mode.STALK, 0.0)
	_leaps = randf() < leaps
	_wall_at = Vector3.INF
	if randf() < climbs:
		var space := get_world_3d().direct_space_state
		var nearest := wall_reach
		for i in 8:
			var hit := WallWalk.find(space, global_position + Vector3.UP * 0.3, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0), nearest)
			if hit:
				nearest = global_position.distance_to(hit.position)
				_wall_at = hit.position
				_wall_time = 0.0


## At him, or at the wall it has chosen.
func _run(to: Vector3, way: Vector3, delta: float) -> Vector3:
	if _wall_at.is_finite():
		_wall_time += delta
		var there := _flat_to(_wall_at)
		var hit := WallWalk.find(get_world_3d().direct_space_state, global_position + Vector3.UP * 0.2, there.normalized(), 0.45) if there.length() > 0.02 else {}
		if hit:
			_climb(hit.position, hit.normal)
			return Vector3.ZERO
		if there.length() < 0.1 or _wall_time > 2.5:
			_wall_at = Vector3.INF
			return Vector3.ZERO
		_turn(there.normalized(), delta, 14.0)
		return there.normalized() * run_speed
	var on := _way_to_prey(delta) if finds_paths and to.length() > jump_range.y else to
	way = on.normalized() if on.length() > 0.05 else way
	_turn(way, delta, 14.0)
	var far := to.length()
	var above := absf(prey.global_position.y - global_position.y)
	var near := (far > jump_range.x and far < jump_range.y) if _leaps else (far < nip_range and above < 1.4)
	if _leaps and far <= jump_range.x:
		_leaps = false # Too near for that already.
	# Up on something it can't walk to: then only a jump will do.
	if not _leaps and far < jump_range.y and above >= 1.4:
		_leaps = true
		near = true
	if near and is_on_floor() and prey.health > 0.0:
		if _leaps and _may_attack():
			_wind_up()
			return Vector3.ZERO
		if not _leaps and prey.can_be_hit(Player.Hit.LIGHT):
			_heading = to.normalized() if far > 0.05 else _heading
			_nip()
			return Vector3.ZERO
		# Others are at him. It waits its turn just outside.
		return way.rotated(Vector3.UP, PI / 2.0 * (1.0 if get_instance_id() % 4 < 2 else -1.0)) * run_speed * 0.6
	return _apart(way) * run_speed


func _wind_up() -> void:
	_go(Mode.WIND_UP, coil)
	velocity = Vector3(0, velocity.y, 0)


func _jump(goal: Vector3) -> void:
	goal += prey.velocity * Vector3(1, 0, 1) * 0.2
	var to := goal - global_position
	var time := clampf((to * Vector3(1, 0, 1)).length() / jump_speed, 0.22, 0.7)
	_bit = false
	_go(Mode.POUNCE, 0.12)
	velocity = to / time + Vector3.UP * PULL * time / 2.0
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.hiss(), 2.4, -9.0)


func _nip() -> void:
	_bit = true
	var hurt := prey.health
	prey.take_bite(global_position, bite_damage, Player.Hit.LIGHT)
	if _leaps and prey.health < hurt and not is_instance_valid(_rider) and randf() < clings:
		_rider = self
		_left = cling_time
		collision_layer = 0
		return
	var off := -_flat_to(prey.global_position)
	off = off.normalized() if off.length() > 0.05 else -_heading
	if _leaps:
		_bounce(off, bounce_speed, 3.4)
		return
	# It keeps its feet, and slides back from him.
	_snap = 1.0
	_go(Mode.RECOVER, rest)
	velocity = off * 4.5


# --- On walls -------------------------------------------------------------------

func _climb(at: Vector3, out: Vector3) -> void:
	_wall_at = Vector3.INF
	_wall = WallWalk.new(self, at, out)
	_wall.head(Vector3.UP)
	_wall_time = 0.0
	_top = global_position.y + randf_range(1.2, 2.4)
	_go(Mode.STALK, 0.0)
	velocity = Vector3.ZERO
	visual.position = Vector3.ZERO


## Up, then along towards him, and off at him.
func _on_the_wall(delta: float) -> void:
	_wall_time += delta
	var to := prey.global_position - global_position
	if mode == Mode.WIND_UP:
		_wall.head(to)
		_wall_legs(delta, 0.0)
		var pull := 1.0 - maxf(_left, 0.0) / coil
		visual.position = visual.global_basis.z.normalized() * 0.12 * pull
		for i in _legs.size():
			if _legs[i]:
				BroodBody.bend(_legs[i], COILED, pull)
		if _left <= 0.0:
			_off_the_wall()
			_leaps = true
			_jump(_face_of_him())
		return
	if global_position.y < _top - 0.1:
		_wall.head(Vector3.UP + to.normalized() * 0.4)
	else:
		_wall.head(to * Vector3(1, 0, 1))
	var stuck := not _wall.step(climb_speed * delta)
	_wall_legs(delta, climb_speed)
	var up := global_position.y >= _top - 0.1 or stuck
	if prey.health > 0.0 and up and Vector2(to.x, to.z).length() < wall_range and _may_attack():
		_wind_up()
	elif _wall_time > wall_patience:
		var out := _wall.normal
		_off_the_wall()
		_bounce(_level(out), 2.5, 2.0)


func _off_the_wall() -> void:
	var out := _wall.normal
	_wall = null
	global_position += out * 0.3
	_heading = _level(out)
	visual.position = Vector3.ZERO
	visual.basis = Basis(Vector3.UP, atan2(-_heading.x, -_heading.z)).scaled(Vector3.ONE * _size)


func _wall_legs(delta: float, speed: float) -> void:
	_scurry(delta, speed)
	_wall.face(visual, _size, 1.0 - exp(-16.0 * delta))


func _bounce(way: Vector3, speed: float, up: float) -> void:
	_heading = -way
	_go(Mode.TUMBLE, tumble_time * 0.7)
	_over_way = way
	velocity = way * speed + Vector3.UP * up


## On top of his head, legs round it, looking about.
func _ride() -> void:
	var head := prey.visual.get_node(^"Dwarf/Head") as Node3D
	var up := head.global_basis.y.normalized()
	global_position = head.global_position + up * PERCH
	velocity = Vector3.ZERO
	visual.rotation = Vector3(0.12 * sin(_age * 9.0), prey.visual.rotation.y + 0.5 * sin(_age * 2.3), 0.1 * sin(_age * 7.0))
	visual.position = Vector3.ZERO
	for i in _legs.size():
		if _legs[i]:
			_legs[i].rotation.z = (-1.0 if i < 4 else 1.0) * (-0.45 + 0.12 * sin(_age * 15.0 + i))
	if _left <= 0.0 or prey.health <= 0.0:
		let_go()


func let_go() -> void:
	if not is_riding():
		return
	_rider = null
	collision_layer = 2
	_bounce(Vector3.FORWARD.rotated(Vector3.UP, prey.visual.rotation.y + PI + randf_range(-0.8, 0.8)), 4.0, 5.0)


func _exit_tree() -> void:
	if is_riding():
		_rider = null


func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, how := Splatter.Kind.CHOP) -> void:
	if fixed_health > 0 and damage < health:
		super(from, damage, knockback, swing, how)
		return
	Effects.play(get_parent() as Node3D, global_position, DuelSounds.chop(), 1.5, -4.0)
	finish(from, -_flat_to(from).normalized())


## Rammed into the ground, wherever it was, with its legs up round the bolt.
func take_bolt(bolt: Rebar, way: Vector3) -> void:
	if is_queued_for_deletion() or not is_in_group(&"enemies"):
		return
	var stage := get_parent() as Node3D
	var over := global_position + Vector3.UP * 0.4
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 12.0, 5, [prey.get_rid(), get_rid()]))
	var level := _level(way)
	Effects.play(stage, global_position, DuelSounds.thud(), 0.8, 5.0)
	Effects.play(stage, global_position, DuelSounds.crush(), 1.4, 3.0)
	if hit.is_empty():
		bolt.queue_free()
		_die(global_position - level, level, false)
		return
	_end_flash()
	var into := (Vector3.DOWN + level * 0.35).normalized()
	bolt.stick(hit.position, into, _ram(stage, hit.position, hit.normal, -into))
	Effects.dust(stage, hit.position, Vector3.UP, 0.8, Color(0.62, 0.6, 0.5))
	Effects.freeze(get_tree(), 0.04)
	health = 0
	remove_from_group(&"enemies")
	died.emit()
	BroodSpider.startle_near(get_tree(), global_position)
	queue_free()


## Its own body, half sunk in, on an axis along the bolt.
func _ram(stage: Node3D, at: Vector3, out: Vector3, up: Vector3) -> Node3D:
	var rammed := Node3D.new()
	rammed.add_to_group(Rebar.GROUP)
	stage.add_child(rammed)
	rammed.global_position = at
	rammed.reset_physics_interpolation()
	visual.reparent(rammed)
	visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var lies := Basis(Quaternion(Vector3.UP, (up + out).normalized())) * Basis(Vector3.UP, visual.rotation.y)
	var hip := 0.29
	for i in _legs.size():
		var leg := _legs[i]
		if leg == null:
			continue
		hip = leg.position.y
		# Evenly all round it, each a little in its own way.
		var side := -1.0 if i < 4 else 1.0
		leg.rotation = Vector3(0.0, side * deg_to_rad(BroodBody.WIDE_FAN[i % 4]) + randf_range(-0.15, 0.15), side * randf_range(-0.2, 0.15))
		leg.position = Vector3(0, hip, 0) + Vector3.RIGHT.rotated(Vector3.UP, leg.rotation.y) * side * 0.12
		BroodBody.bend(leg, BroodBody.RAISED)
	_head.rotation = Vector3(0.7, randf_range(-0.4, 0.4), 0.3)
	_body.position = _body.position * Vector3(1, 0, 0.75) + Vector3.UP * hip
	_body.rotation.x = -0.35
	visual.transform = Transform3D(lies.scaled(Vector3.ONE * _size), out * (0.05 - hip) * _size)
	var puddle := Splatter.start(stage, at + out * 0.1, Vector3.ZERO, Splatter.Kind.CHOP, 0.45)
	puddle._pool(at, 0.34)
	return rammed


func _die(from: Vector3, away: Vector3, chopped: bool) -> void:
	if is_queued_for_deletion() or not is_in_group(&"enemies"):
		return
	var at := global_position
	super(from, away, chopped)
	BroodSpider.startle_near(get_tree(), at)


# --- Looks ----------------------------------------------------------------------

func _pose_body(delta: float, speed: float) -> void:
	super(delta, speed)
	if not is_on_floor() and mode in [Mode.STALK, Mode.RECOVER]:
		speed = 0.0
	match mode:
		Mode.STALK, Mode.RECOVER:
			_scurry(delta, speed)
			visual.position.y += absf(sin(_gait)) * 0.03 * minf(speed / run_speed, 1.0)
			visual.rotation.z += sin(_gait) * 0.05 * minf(speed / run_speed, 1.0)
			if _snap > 0.0:
				BroodBody.pose_nip(visual, _legs, _heading, smoothstep(0.0, 1.0, _snap))
				return
		Mode.WIND_UP:
			# Down and back over its hind legs, all of them drawn in.
			var pull := 1.0 - clampf(_left / coil, 0.0, 1.0)
			visual.rotation.x = 0.4 * pull
			visual.position += (visual.global_basis.z.normalized() * 0.16 + Vector3.DOWN * 0.03) * pull
			for i in _legs.size():
				if _legs[i]:
					var side := -1.0 if i < 4 else 1.0
					_legs[i].rotation = Vector3(0.0, side * (deg_to_rad(BroodBody.FAN[i % 4]) - 0.55 * pull), side * (0.5 if i % 4 < 2 else 0.0) * pull)
					BroodBody.bend(_legs[i], COILED, pull)
		Mode.POUNCE:
			# The front legs reach for him, and the hind ones trail.
			visual.rotation.x = 0.55 if _leaps else 0.1
			for i in _legs.size():
				if _legs[i]:
					var side := -1.0 if i < 4 else 1.0
					_legs[i].rotation = Vector3(0.0, side * (1.15 if i % 4 == 0 else 0.75 if i % 4 == 1 else -0.9), side * (0.35 if i % 4 < 2 else -0.15))
					BroodBody.bend(_legs[i], BroodBody.REACHING, 0.8)
	if mode not in [Mode.WIND_UP, Mode.POUNCE]:
		_stand()


## Legs that go as fast as the ground under them.
func _scurry(delta: float, speed: float) -> void:
	_gait += delta * speed * 5.5
	var share := minf(speed / 3.0, 1.0)
	for i in _legs.size():
		if _legs[i]:
			var side := -1.0 if i < 4 else 1.0
			var phase := _gait + (i % 2) * PI + (PI if i >= 4 else 0.0)
			_legs[i].rotation = Vector3(0.0, side * (deg_to_rad(BroodBody.FAN[i % 4]) + sin(phase) * 0.5 * share), side * maxf(cos(phase), 0.0) * 0.5 * share)


func _stand() -> void:
	for leg in _legs:
		if leg:
			BroodBody.bend(leg, COILED, 0.0)
