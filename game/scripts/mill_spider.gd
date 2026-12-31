class_name MillSpider
extends Spider
## A spider that lives on walls. It crawls about on them until the nest wakes, then comes
## along the wall towards the dwarf, rears up as a warning and jumps down at him. From
## there on it is a spider like the others. It always jumps, so the axe can always
## reach it in the end.

@export_group("On the wall")
@export var crawl_speed := 1.1
@export var hunt_speed := 5.0
## It jumps when he is this near, measured along the ground.
@export var pounce_range := 7.0
## The warning before it jumps.
@export var poise_time := 0.85
## With nowhere better to crawl to, it comes down after this long anyway.
@export var patience := 5.0
@export var pounce_damage := 12.0

enum Wall { CRAWL, POISE, LEAP, OFF, WITHER, THREAD }

const GRAVITY := 20.0
## Rock and timber.
const HOLDS := 5

## Seconds between one jump and the next, for all of them together. Set by the map.
static var pause_between := 1.0
static var _next_jump := 0.0

## The way out of the wall it starts on.
var normal := Vector3.BACK
var awake := false
## Hatched onto the floor instead of a wall.
var on_the_floor := false

var _wall := Wall.CRAWL
var _ahead := Vector3.UP
var _hunted := 0.0
var _struck := false
var _in_air := 0.0
## Where it was when it last got anywhere, and how long ago.
var _been := Vector3.ZERO
var _held_up := 0.0
## The thread it walks along, and how far it has come.
var _thread: MillThread
var _backwards := false
var _gone := 0.0
var _way_home := PackedVector3Array()
var _home_age := 1.0


func _ready() -> void:
	super()
	if on_the_floor:
		_wall = Wall.OFF
		return
	_ahead = Vector3.UP.rotated(normal, randf() * TAU).slide(normal).normalized()
	_face_wall(1.0)


func mob_state_name() -> String:
	match _wall:
		Wall.OFF: return super()
		Wall.CRAWL: return "Wall Crawl"
		Wall.POISE: return "Pounce Windup"
		Wall.LEAP: return "Pounce"
		Wall.THREAD: return "Crossing Thread"
		_: return Wall.find_key(_wall).capitalize()


func is_on_the_wall() -> bool:
	return _wall == Wall.CRAWL or _wall == Wall.POISE


## Its bite costs him this much instead of what its size says. Once it is in the tree.
func bite_for(damage: float) -> void:
	_kind = _kind.duplicate()
	_kind.bite = damage


## Not up on a wall or a thread, where he couldn't stand.
func can_be_finished() -> bool:
	return _wall == Wall.OFF and super()


## Now it comes for him.
func wake() -> void:
	awake = true
	if _wall == Wall.THREAD:
		return
	if not is_on_the_wall():
		super.alert()


func alert() -> void:
	wake()


func startle(from: Vector3) -> void:
	if _wall == Wall.OFF and state != State.HOMEWARD:
		super(from)


func take_hit(from: Vector3, damage: int, knockback: float, swing := 0.0, kind := Splatter.Kind.CHOP) -> void:
	if _wall != Wall.OFF:
		_come_off()
	super(from, damage, knockback, swing, kind)


func _physics_process(delta: float) -> void:
	if _wall == Wall.WITHER:
		_wither(delta)
		return
	if _wall == Wall.THREAD:
		_along_the_thread(delta)
		return
	if _wall == Wall.OFF:
		if state == State.HOMEWARD:
			_go_home(delta)
			return
		if state == State.IDLE and awake and prey.health > 0.0 and _flat_between(prey.global_position, home) < leash:
			super.alert() # However high or low he is.
		super(delta)
		_mind_the_way(delta)
		return
	_time -= delta
	_age += delta
	match _wall:
		Wall.CRAWL: _crawl(delta)
		Wall.POISE: _poise(delta)
		Wall.LEAP: _leap(delta)


func _crawl(delta: float) -> void:
	var to := prey.global_position - global_position if is_instance_valid(prey) else Vector3.INF
	var flat := Vector2(to.x, to.z).length()
	if awake and prey.health > 0.0 and (leash <= 0.0 or _flat_between(prey.global_position, home) < leash):
		_hunted += delta
		# Along the wall, and not further down than a good jump over his head.
		var goal := to + Vector3.UP * 3.0
		var way := goal.slide(normal)
		if way.length() > 0.5:
			_ahead = way.normalized().rotated(normal, sin(_age * 3.0 + _gait) * 0.35)
		var near := flat < pounce_range and to.y < 0.8 and to.y > -14.0
		if (near and _sees_prey()) or (_hunted > patience and _hunted < patience + delta * 1.5):
			if _next_jump <= Time.get_ticks_msec() / 1000.0:
				_next_jump = Time.get_ticks_msec() / 1000.0 + pause_between
				_wall = Wall.POISE
				_time = poise_time
				Effects.play(get_parent() as Node3D, global_position, Effects.swish(), 2.2, -2.0)
				return
			elif _hunted > patience:
				_hunted = patience - 0.2
		_move_along(hunt_speed * _kind.speed * delta if way.length() > 0.5 else 0.0)
		_animate_wall(delta, hunt_speed if way.length() > 0.5 else 0.0)
		return
	if _time <= 0.0:
		_scuttling = not _scuttling
		_time = randf_range(0.6, 1.8)
		_ahead = _ahead.rotated(normal, randf_range(-1.2, 1.2))
	if _scuttling:
		_move_along(crawl_speed * delta)
	_animate_wall(delta, crawl_speed if _scuttling else 0.0)


func _sees_prey() -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + normal * 0.5, prey.global_position, HOLDS)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## One step, round inner corners and over uneven rock. At an edge it turns back.
func _move_along(step: float) -> void:
	if step <= 0.0:
		return
	var space := get_world_3d().direct_space_state
	var from := global_position + normal * 0.45
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + _ahead * (step + 0.5), HOLDS))
	if hit.is_empty():
		var over := from + _ahead * step
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over - normal * 1.4, HOLDS))
	if hit.is_empty() or absf(hit.normal.y) > 0.6:
		if not awake:
			_ahead = -_ahead
		elif hit.is_empty() and _ahead.y > 0.3:
			_over_the_top()
		return
	global_position = hit.position + hit.normal * 0.05
	normal = hit.normal
	_ahead = _ahead.slide(normal)
	_ahead = _ahead.normalized() if _ahead.length() > 0.05 else Vector3.UP.slide(normal).normalized()


## The wall ends above it: up onto what is there.
func _over_the_top() -> void:
	var above := global_position - normal * 0.5 + Vector3.UP * 1.3
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 1.8, HOLDS))
	if hit and hit.normal.y > 0.7:
		_come_off()
		global_position = hit.position + Vector3.UP * 0.05
		velocity = Vector3.ZERO
		_enter(State.CHASE, 0.0)


## Off the wall it goes where the floor goes. If that gets it nowhere it is still a
## spider: up the wall in front of it, or else a jump at him.
func _mind_the_way(delta: float) -> void:
	if state != State.CHASE and state != State.DITHER or global_position.distance_to(_been) > 0.6:
		_been = global_position
		_held_up = 0.0
		return
	_held_up += delta
	var to := prey.global_position - global_position
	if _held_up < (0.7 if state == State.CHASE else 1.6) or to.length() < bite_range + 0.3:
		return
	_held_up = 0.0
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.35
	if to.y > 1.0:
		for turn: float in [0.0, 0.6, -0.6, 1.3, -1.3]:
			var way := (to * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, turn)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 2.0, HOLDS))
			if hit and absf(hit.normal.y) < 0.6:
				normal = hit.normal
				global_position = hit.position + normal * 0.05
				_ahead = Vector3.UP.slide(normal).normalized()
				_hunted = 0.0
				_committed = false
				_wall = Wall.CRAWL
				return
	normal = Vector3.UP * 0.2
	_jump()


const THREAD_SPEED := 6.0


## To a dead nest, to rebuild it. It minds nothing else until it is hit.
func walk_thread(thread: MillThread, backwards: bool) -> void:
	_thread = thread
	_backwards = backwards
	_wall = Wall.THREAD


func has_arrived() -> bool:
	return _wall == Wall.THREAD and _gone >= 1.0


func is_mending() -> bool:
	return _wall == Wall.THREAD


func done_mending() -> void:
	if _wall == Wall.THREAD:
		_wall = Wall.OFF
		awake = false
		_enter(State.IDLE, 0.5)


func _along_the_thread(delta: float) -> void:
	_age += delta
	if _gone < 1.0:
		_gone = minf(_gone + THREAD_SPEED / _thread.length() * delta, 1.0)
		var here := _thread.at(1.0 - _gone if _backwards else _gone)
		var ahead := here - global_position
		if ahead.length() > 0.01:
			_heading = ahead.normalized()
		global_position = here
		if _gone >= 1.0:
			# Down beside the husk.
			var side := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 1.2
			global_position = _thread.points[0 if _backwards else -1] + Vector3.DOWN * 1.2 + side
			_heading = -side.normalized()
	velocity = Vector3.ZERO
	_tapping = 1.0 if _gone >= 1.0 else 0.0
	_animate(delta, THREAD_SPEED if _gone < 1.0 else 0.0)


func _go_home(delta: float) -> void:
	_home_age += delta
	var map := get_world_3d().navigation_map
	if _home_age > 0.6 and NavigationServer3D.map_get_iteration_id(map) > 0:
		_home_age = 0.0
		_way_home = NavigationServer3D.map_get_path(map, global_position, home, true)
	while _way_home.size() > 1 and _flat_to(_way_home[0]).length() < 0.4:
		_way_home.remove_at(0)
	_heading = _steer((_flat_to(_way_home[0]) if not _way_home.is_empty() else _flat_to(home)).normalized())
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(_heading * chase_speed * 0.8, 16.0 * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	if is_on_floor() and is_on_wall():
		velocity.y = 3.5
	move_and_slide()
	_animate(delta, flat.length())
	if global_position.distance_to(_been) > 0.6:
		_been = global_position
		_held_up = 0.0
	_held_up += delta
	if _flat_between(prey.global_position, home) < leash or _flat_between(global_position, home) < 3.5 or _held_up > 2.0:
		_held_up = 0.0
		_enter(State.IDLE, 0.0)


## Its nest is gone. Seen from outside: it stops, falls off the wall, curls up its legs and
## dries out. `delay` is until that starts.
func shrivel(delay: float) -> void:
	if is_queued_for_deletion() or not is_in_group(&"enemies"):
		return
	remove_from_group(&"enemies")
	died.emit()
	_end_flash()
	if is_on_the_wall():
		_come_off()
	_wall = Wall.WITHER
	collision_layer = 0
	velocity = Vector3.ZERO
	set_physics_process(false)
	var end := create_tween()
	end.tween_interval(delay)
	end.tween_callback(set_physics_process.bind(true))
	end.tween_callback(func() -> void:
		Effects.burst(get_parent() as Node3D, global_position + Vector3.UP * 0.4, Vector3.UP, 7, 1.6, 0.05, Color(0.62, 0.78, 0.30), 0.7)
		Effects.play(get_parent() as Node3D, global_position, Effects.crack(), 1.9, -10.0))
	for leg in _legs:
		if leg:
			end.parallel().tween_property(leg, "rotation:z", float(leg.get_meta(&"side")) * -1.5, 0.45).set_ease(Tween.EASE_IN)
	end.parallel().tween_property(visual, "rotation:x", PI, 0.4)
	end.parallel().tween_property(visual, "position:y", 0.62 * _size, 0.4)
	end.tween_interval(5.0)
	end.tween_property(visual, "position:y", -0.8 * _size, 1.5)
	end.tween_callback(queue_free)


func _wither(delta: float) -> void:
	velocity = Vector3(0, velocity.y - GRAVITY * delta, 0)
	move_and_slide()


## Pulls itself back, legs drumming, facing him.
func _poise(delta: float) -> void:
	_ahead = (prey.global_position - global_position).slide(normal).normalized()
	_animate_wall(delta, 6.0)
	visual.position = normal * 0.35 * (1.0 - _time / poise_time)
	if _time <= 0.0:
		_jump()


func _jump() -> void:
	_wall = Wall.LEAP
	_in_air = 0.0
	_struck = false
	var to := prey.global_position + prey.velocity * Vector3(1, 0, 1) * 0.35 + Vector3.DOWN * Player.HALF_HEIGHT - (global_position + normal * 0.5)
	# Out of patience and far away, it only gets part of the way.
	var level := Vector2(to.x, to.z).limit_length(pounce_range + 1.0)
	to = Vector3(level.x, to.y, level.y)
	var time := maxf(0.45, sqrt(maxf(-to.y, 0.0) * 2.0 / GRAVITY) + 0.12)
	global_position += normal * 0.5
	velocity = Vector3(to.x / time, to.y / time + GRAVITY * time / 2.0, to.z / time)
	_heading = _flat_to(prey.global_position).normalized()
	visual.position = Vector3.ZERO
	visual.basis = Basis(Vector3.UP, atan2(-_heading.x, -_heading.z)).scaled(Vector3.ONE * _size)


func _leap(delta: float) -> void:
	_in_air += delta
	velocity.y -= GRAVITY * delta
	move_and_slide()
	_animate(delta, 6.0)
	if not _struck and global_position.distance_to(prey.global_position + Vector3.DOWN * 0.3) < 0.75 + 0.3 * _size:
		_struck = true
		prey.take_bite(global_position, pounce_damage)
	if (is_on_floor() and _in_air > 0.1) or _in_air > 2.5:
		_come_off()
		_committed = true
		_enter(State.CHASE, 0.0)


func _come_off() -> void:
	if is_on_the_wall():
		global_position += normal * 0.45
		visual.position = Vector3.ZERO
		visual.basis = Basis(Vector3.UP, atan2(-normal.x, -normal.z)).scaled(Vector3.ONE * _size)
	_wall = Wall.OFF
	awake = true
	_dither_left = 0.0


func _animate_wall(delta: float, speed: float) -> void:
	_heading = Vector3.ZERO
	_gait += delta * (2.0 + speed * 5.0)
	for i in _legs.size():
		if _legs[i]:
			var side := -1.0 if i < 4 else 1.0
			var phase := _gait + (i % 2) * PI + (PI if i >= 4 else 0.0)
			_legs[i].rotation.y = -side * deg_to_rad(38.0 - (i % 4) * 26.0) + sin(phase) * minf(speed, 3.0) * 0.12
			_legs[i].rotation.z = side * maxf(cos(phase), 0.0) * minf(speed, 3.0) * 0.12
	_face_wall(1.0 - exp(-12.0 * delta))


func _face_wall(share: float) -> void:
	var goal := Basis.looking_at(_ahead, normal)
	visual.basis = visual.basis.orthonormalized().slerp(goal, share).scaled(Vector3.ONE * _size)
