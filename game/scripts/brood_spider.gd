class_name BroodSpider
extends DuelSpider
## The large spiders that walk, each with one thing to be good at.
## Medium: roams. It scuttles about, stops, stares, drums its legs, circles him, and crawls
## on walls. Only when it has plucked up courage, and few others are at it, does it come for
## a slow, heavy bite. Turning his back on it helps it along. It also lays new small eggs.
## Soldier: blows from the front glance off its shield. It charges, and is stuck with its
## back to him afterwards. Crushes eggs on the way.
## The smallest is in spiderling.gd and the silk spider in silk_spider.gd.

const Kind := BroodBody.Kind

## So many of each may attack at the same time, and so many of them all together.
const ATTACKERS := {Kind.MEDIUM: 2, Kind.SOLDIER: 1}
const ALL_ATTACKERS := 3

@export_group("Brood")
## Seconds between the eggs a medium one lays, at the least and at the most.
@export var lay_every := Vector2(5.0, 9.0)
## Seconds it sits still for one. A blow stops it.
@export var lay_time := 1.3
## It doesn't lay any closer to him than this.
@export var lay_away := 3.5
@export_subgroup("Roaming")
## Seconds a medium one hesitates before it dares, at the least and at the most.
@export var courage_time := Vector2(2.5, 6.0)
## How many times faster that goes while he has his back to it, and how near it must be.
@export var behind_his_back := 3.0
@export var back_range := 8.0
## Beyond this it dithers in fits and starts. Nearer, it circles.
@export var far_from_him := 8.0
## Others this close hop away when one dies.
@export var scare_range := 4.5
@export_subgroup("Walls")
## Whether medium ones go up on walls by themselves.
@export var climbs := true
@export var wall_speed := 1.6
## It jumps when he is this near, measured along the ground, after pulling itself back.
@export var wall_range := 10.0
@export var poise_time := 0.85
## Seconds it stays up there, and after how many it comes down wherever he is.
@export var wall_time := Vector2(3.0, 7.0)
@export var wall_patience := 13.0
@export_subgroup("")
## Seconds a soldier's shield is out of the way after a charged swing.
@export var open_time := 3.0
## Seconds it stays blind if it doesn't get to charge.
@export var blind_time := 9.0

var kind := Kind.MEDIUM
## Where the small eggs are. Without it, none are laid or crushed.
var nest: EggNest

var _lay_wait := 0.0
## The empty place it is on its way to, or -1.
var _spot := -1
var _laying := 0.0
## While it is on a wall.
var _wall: WallWalk
var _up_for := 0.0
var _wall_wait := randf_range(3.0, 9.0)
var _hopping := 0.0
var _open := 0.0
## Seconds a soldier with a bolt in its eye can't see. Its next charge ends that, if it has
## an eye left.
var _blind := 0.0
## The shield is thrown back by a blow it stopped, and comes forward again.
var _jolt := 0.0


func mob_state_name() -> String:
	if _wall:
		return "Pounce Windup" if mode == Mode.LEAP_UP else "Wall Crawl"
	if mode == Mode.STALK and _spot >= 0:
		return "Laying Eggs" if _laying > 0.0 else "Seeking Egg Site"
	return super()


func _own_size() -> float:
	return {Kind.MEDIUM: 0.68, Kind.SOLDIER: 1.25}[kind]


func _ready() -> void:
	match kind:
		Kind.MEDIUM:
			weak_with = 6
			dies_with = 4
			chase_speed = 7.0
			circle_speed = 5.0
			bite_damage = 18.0
			bite_wind_up = 0.62
			bite_rest = 0.9
			snap_range = 2.2
			snap_speed = 13.0
			snap_time = 0.18
			charges = 0.0
		Kind.SOLDIER:
			weak_with = 4
			dies_with = 1
			bite_damage = 24.0
			bite_wind_up = 0.5
			snap_speed = 11.0
			snap_time = 0.17
			charge_range = 7.0
			charge_wind_up = 0.75
			charge_rest = 1.5
			charges = 0.9
			heft = 2.0
	careful = true
	heavy = true
	brood = true
	super()
	temper = [Temper.BOLD, Temper.SHY, Temper.SCATTERBRAINED].pick_random()
	extra_height = {Kind.MEDIUM: -0.1, Kind.SOLDIER: 0.2}[kind]
	_lay_wait = randf_range(lay_every.x, lay_every.y)
	if kind == Kind.MEDIUM:
		_stalk(0.0)


func _build() -> void:
	var looks := BroodBody.new(kind, visual)
	_body = looks.body
	_head = looks.head
	_legs = looks.legs


func _stare(size: float) -> void:
	BroodBody.stare(_head, size)


## Not up on a wall.
func can_be_finished() -> bool:
	return _wall == null and super()


func _may_attack() -> bool:
	var alike := 0
	var all := 0
	for other: Node in get_tree().get_nodes_in_group(&"enemies"):
		var one := other as BroodSpider
		if one and one != self and one.is_attacking():
			all += 1
			alike += 1 if one.kind == kind else 0
	return alike < ATTACKERS[kind] and all < ALL_ATTACKERS


func _go(next: Mode, time: float) -> void:
	if mode == Mode.CHARGE and _blind > 0.0:
		_blind = INF if _is_eyeless() else 0.0
	super(next, time)
	_spot = -1


## How long it hesitates, a medium one after its nature.
func _stalk(time: float) -> void:
	if kind == Kind.MEDIUM:
		time = randf_range(courage_time.x, courage_time.y) * {Temper.BOLD: 0.6, Temper.SHY: 1.4, Temper.SCATTERBRAINED: 1.0}[temper]
		_ring = randf_range(4.2, 6.5)
	super(time)


## At once, if it is roaming about.
func pluck_up() -> void:
	if kind == Kind.MEDIUM and mode == Mode.STALK:
		_left = 0.0


func is_roaming() -> bool:
	return kind == Kind.MEDIUM and mode == Mode.STALK and _wall == null


## Another one died right beside it: a hop away, and it has to pluck up courage again.
func startle(from: Vector3) -> void:
	if not is_roaming() or temper == Temper.BOLD or not is_on_floor():
		return
	var away := -_flat_to(from).normalized()
	velocity = (away * 5.0 if _can_go(away) else Vector3.ZERO) + Vector3.UP * randf_range(2.5, 4.0)
	_hopping = 0.5
	_left = maxf(_left, randf_range(1.0, 2.5))


## The roaming of the first spiders: dashes and stares from afar, then sideways round him.
func _stalk_round(way: Vector3, distance: float, pace: float) -> Vector3:
	if kind != Kind.MEDIUM:
		return super(way, distance, pace)
	if _hopping > 0.0:
		return Vector3(velocity.x, 0, velocity.z)
	var to := way * distance
	return (_dither(to, get_physics_process_delta_time()) if distance > far_from_him else _circle(to, distance)) * pace


func _has_his_back() -> bool:
	var to := _flat_to(prey.global_position)
	return to.length() < back_range and Vector3.FORWARD.rotated(Vector3.UP, prey.camera_yaw).dot(to) > 0.0


func _physics_process(delta: float) -> void:
	_tapping = 0.0
	_time -= delta
	_hopping -= delta
	_open -= delta
	_blind -= delta
	if _blind <= 0.0:
		_aim_off = 0.0
	else:
		# Well past him, also when he is near.
		_aim_off = signf(_aim_off) * clampf(asin(minf(1.9 / maxf(_flat_to(prey.global_position).length(), 0.1), 1.0)), 0.6, 1.5)
	if _wall:
		_on_the_wall(delta)
		return
	if is_roaming():
		if _has_his_back():
			_left -= delta * (behind_his_back - 1.0)
		_wall_wait -= delta
		if climbs and _wall_wait <= 0.0 and is_on_floor() and _spot < 0:
			_wall_wait = randf_range(2.0, 4.0)
			var hit := WallWalk.find(get_world_3d().direct_space_state, global_position + Vector3.UP * 0.4, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), 3.0)
			if hit:
				climb(hit.position, hit.normal)
				return
	if kind == Kind.MEDIUM and nest:
		_lay_wait -= delta
		if mode == Mode.STALK and _spot < 0 and _lay_wait <= 0.0 and is_on_floor():
			_lay_wait = 1.0
			_spot = nest.empty_spot(global_position, prey.global_position, lay_away)
			_laying = 0.0
		if mode == Mode.STALK and _spot >= 0:
			_lay(delta)
			return
	super(delta)
	if mode == Mode.CHARGE and nest:
		nest.crush(global_position, 0.55 * _size)


## Blinded it only knows how to charge.
func _attack(distance: float, above: float) -> void:
	super(distance, above)
	if _blind > 0.0:
		_charging = true


# --- On walls -------------------------------------------------------------------

func climb(at: Vector3, out: Vector3) -> void:
	_wall = WallWalk.new(self, at, out)
	_up_for = 0.0
	_left = randf_range(wall_time.x, wall_time.y)
	velocity = Vector3.ZERO
	visual.position = Vector3.ZERO
	_wall.face(visual, _size, 1.0)
	reset_physics_interpolation()


## Up and down and sideways in fits and starts, until it pulls itself back and jumps.
func _on_the_wall(delta: float) -> void:
	_age += delta
	_left -= delta
	_up_for += delta
	var to := prey.global_position - global_position
	if mode == Mode.LEAP_UP:
		_wall.head(to)
		_wall_legs(delta, 6.0)
		visual.position = _wall.normal * 0.4 * (1.0 - maxf(_left, 0.0) / poise_time)
		if _left <= 0.0:
			_come_down()
			_pounce()
		return
	if _time <= 0.0:
		_scuttling = not _scuttling
		_time = randf_range(0.5, 1.5) if _scuttling else randf_range(0.3, 1.2)
		var up := 1.0 if global_position.y < 2.2 else -1.0 if global_position.y > 5.0 else randf_range(-0.6, 0.6)
		_wall.head(to.normalized() * 0.8 + Vector3.UP * up + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.7)
	if _scuttling:
		_wall.step(wall_speed * (1.6 if temper == Temper.SCATTERBRAINED else 1.0) * delta)
	_tapping = 0.0 if _scuttling else 1.0
	_wall_legs(delta, wall_speed if _scuttling else 0.0)
	if _left > 0.0 or prey.health <= 0.0:
		return
	var near := Vector2(to.x, to.z).length() < wall_range
	if (near and _may_attack()) or _up_for > wall_patience:
		_go(Mode.LEAP_UP, poise_time)
		Effects.play(get_parent() as Node3D, global_position, DuelSounds.hiss(), 1.4, 0.0)


func _come_down() -> void:
	var out := _wall.normal
	_wall = null
	_wall_wait = randf_range(8.0, 16.0)
	global_position += out * 0.5 * _size
	visual.position = Vector3.ZERO
	_heading = (out * Vector3(1, 0, 1)).normalized()
	visual.basis = Basis(Vector3.UP, atan2(-_heading.x, -_heading.z)).scaled(Vector3.ONE * _size)


func _wall_legs(delta: float, speed: float) -> void:
	_gait += delta * (2.0 + speed * 4.0)
	for i in _legs.size():
		if _legs[i]:
			var side := -1.0 if i < 4 else 1.0
			var phase := _gait + (i % 2) * PI + (PI if i >= 4 else 0.0)
			_legs[i].rotation = Vector3(0.0, side * deg_to_rad(BroodBody.FAN[i % 4]) + sin(phase) * minf(speed, 3.0) * 0.12, side * maxf(cos(phase), 0.0) * minf(speed, 3.0) * 0.12)
	_drum()
	_wall.face(visual, _size, 1.0 - exp(-10.0 * delta))


## The front pair, one foot after the other, with its head to one side.
func _drum() -> void:
	if _tapping > 0.0:
		for i: int in [0, 4]:
			if _legs[i]:
				_legs[i].rotation.z += (-1.0 if i < 4 else 1.0) * maxf(sin(_age * 22.0 + (PI if i >= 4 else 0.0)), 0.0) * 0.45
	_head.rotation.z = lerpf(_head.rotation.z, _head_tilt * _tapping * 1.5, 0.2)


func _pose_body(delta: float, speed: float) -> void:
	super(delta, speed)
	if mode == Mode.WIND_UP and not _charging:
		_rear_up()
	if kind == Kind.MEDIUM:
		_drum()
	elif kind == Kind.SOLDIER:
		_jolt = move_toward(_jolt, 0.0, delta / 0.22)
		visual.position += visual.global_basis.z.normalized() * 0.22 * _jolt
		# The shield hangs to one side.
		_head.rotation = _head.rotation.lerp(Vector3(0.2, 0.9, 0.7) if _open > 0.0 else Vector3.ZERO, 1.0 - exp(-14.0 * delta))


## Before a bite: high up on its hind legs with the front ones over its head, trembling at the
## end. Nobody should take it for a small bite.
func _rear_up() -> void:
	var share := 1.0 - clampf(_left / bite_wind_up, 0.0, 1.0)
	var up := 1.0 - pow(1.0 - minf(share / 0.6, 1.0), 3.0)
	visual.rotation.x += 0.5 * up
	visual.position += (visual.global_basis.z.normalized() * 0.22 + Vector3.UP * 0.16) * up * _size
	if share > 0.7:
		visual.position.x += 0.035 * sin(_age * 75.0)
	for i in _legs.size():
		if _legs[i] and i % 4 < 2:
			_legs[i].rotation.z += (-1.0 if i < 4 else 1.0) * (0.75 if i % 4 == 0 else 0.45) * up


# --- Eggs -----------------------------------------------------------------------

## Off to an empty place, and an egg there.
func _lay(delta: float) -> void:
	_age += delta
	var to := _flat_to(nest.spots[_spot])
	var wanted := Vector3.ZERO
	if not nest.is_empty(_spot) or _flat_to(prey.global_position).length() < 2.0:
		_spot = -1
		return
	if to.length() > 0.35:
		_turn(to.normalized(), delta, 9.0)
		wanted = _apart(to.normalized()) * 4.6 * PACE[legs_left()]
		_lay_wait -= delta
		if _lay_wait < -9.0: # It can't get there.
			_spot = -1
			_lay_wait = lay_every.x
			return
	else:
		_laying += delta
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wanted, 26.0 * delta)
	velocity = Vector3(flat.x, velocity.y - PULL * delta, flat.z)
	move_and_slide()
	_pose_body(delta, flat.length())
	if _laying > 0.0:
		visual.position.y -= 0.18 * _size * sin(PI * minf(_laying / lay_time, 1.0))
		_body.scale = Vector3.ONE * (1.0 + 0.12 * sin(_laying * 16.0))
	if _laying >= lay_time:
		_body.scale = Vector3.ONE
		nest.lay(_spot)
		_spot = -1
		_lay_wait = randf_range(lay_every.x, lay_every.y)
		_stalk(0.4)


# --- Harm -----------------------------------------------------------------------

## Whether a blow from there meets the shield.
func is_guarded(from: Vector3) -> bool:
	return kind == Kind.SOLDIER and _open <= 0.0 and not is_behind(from) and mode not in [Mode.STAGGER, Mode.FLIPPED, Mode.TUMBLE]


func _is_eyeless() -> bool:
	return not _head.get_children().any(func(eye: Node3D) -> bool: return eye.has_meta(&"eye") and eye.visible)


## Up on the rocks it is nailed where it sits. A soldier is too heavy to be moved: from the
## front it gets the bolt in an eye, past the shield, and can't see.
func take_bolt(bolt: Rebar, way: Vector3) -> void:
	_body.scale = Vector3.ONE
	if kind != Kind.SOLDIER:
		super(bolt, way)
		return
	_hit_at = _age
	var stage := get_parent() as Node3D
	var level := (way * Vector3(1, 0, 1)).normalized()
	var from := global_position - level
	Effects.play(stage, global_position, DuelSounds.crush(), 0.7, 4.0)
	Effects.play(stage, global_position, DuelSounds.screech(), 0.8, 3.0)
	Effects.freeze(get_tree(), 0.05)
	if is_behind(from):
		_bolt_in(bolt, _body, way)
		take_hit(from, 1, 0.0)
		return
	_bolt_in(bolt, _head, way)
	Splatter.start(stage, _head.global_position, -level, Splatter.Kind.CHOP, 0.6)
	_blind = INF if _is_eyeless() else blind_time
	_aim_off = 0.8 * (1.0 if randf() < 0.5 else -1.0)
	_jolt = 1.0
	_go(Mode.STAGGER, 0.9)
	velocity = level * 2.5


func _surface_behind(way: Vector3) -> Dictionary:
	if _wall == null:
		return super(way)
	return {"at": global_position, "out": _wall.normal}


func _knocked_off(level: Vector3) -> Vector3:
	if _wall == null:
		return level
	var out := _wall.normal
	_come_down()
	return _level(level.slide(out) + out)


func _pin_to(at: Vector3, out: Vector3) -> void:
	_wall = null
	_wall_wait = randf_range(8.0, 16.0)
	super(at, out)


func _glance_off(from: Vector3) -> void:
	var stage := get_parent() as Node3D
	var way := -_flat_to(from).normalized()
	var at := _head.global_position - way * 0.35
	Effects.burst(stage, at, -way + Vector3.UP * 0.4, 14, 6.5, 0.035, Color(1.0, 0.85, 0.45), 0.35)
	Effects.burst(stage, at, -way + Vector3.UP * 0.6, 5, 3.0, 0.06, BroodBody.HORN, 0.6)
	Effects.play(stage, global_position, Effects.clang(), randf_range(0.75, 0.9), 3.0)
	_jolt = 1.0
	if mode in [Mode.ASLEEP, Mode.HOMEWARD]:
		alert()
	elif mode == Mode.STALK:
		_blows += 1
		if _blows > patience and _may_attack():
			_charging = false
			_wind_up()


## A charged swing. It knocks the shield aside, and whatever the soldier was doing stops.
func take_sweep(from: Vector3, damage: int) -> void:
	if not is_guarded(from):
		take_hit(from, damage, 0.0, 1.0)
		return
	_glance_off(from)
	_open = open_time
	_stagger(-_flat_to(from).normalized())


func _die(from: Vector3, away: Vector3, chopped: bool) -> void:
	if is_queued_for_deletion() or not is_in_group(&"enemies"):
		return
	var at := global_position
	super(from, away, chopped)
	startle_near(get_tree(), at)


## One dies there, and those beside it jump.
static func startle_near(tree: SceneTree, at: Vector3) -> void:
	for other: Node in tree.get_nodes_in_group(&"enemies"):
		var brood := other as BroodSpider
		if brood and brood.global_position.distance_to(at) < brood.scare_range:
			brood.startle(at)


func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, how := Splatter.Kind.CHOP) -> void:
	if _spot >= 0:
		_spot = -1
		_lay_wait = lay_every.x
		_body.scale = Vector3.ONE
	if _wall:
		_come_down() # Knocked off.
	if is_guarded(from):
		_glance_off(from)
		return
	super(from, damage, knockback, swing, how)
