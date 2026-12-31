class_name Goblin
extends Spider
## Small, bent and fast. One alone is nothing much. They never come alone, never hesitate,
## and every blow shoves the dwarf back the way he came. It thinks like a spider without
## nerves, and guards the ground of its yard.

const SKIN: Array[Color] = [Color(0.42, 0.50, 0.24), Color(0.50, 0.48, 0.26), Color(0.36, 0.44, 0.30)]
const RAGS: Array[Color] = [Color(0.42, 0.26, 0.18), Color(0.34, 0.24, 0.24), Color(0.50, 0.34, 0.20)]
const SHOVE := 5.5

var yard: GoblinYard
## Out of its hole for this long. Until then it can only be looked at.
var _crawl := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _arms: Array[Node3D] = []
var _weight := 0.0


## `at` is where it stands when it has crawled out, with its back to the hole.
static func make(at: Transform3D, prey_is: Player, of: GoblinYard) -> Goblin:
	var body := SpiderNest.SPIDER.instantiate() as Node
	body.set_script(Goblin)
	var one := body as Goblin
	one.prey = prey_is
	one.yard = of
	one._to = at.origin
	one._from = at.origin - at.basis.z * 2.2 + Vector3.DOWN * 0.7
	one.position = one._from
	one._heading = at.basis.z
	one._crawl = 0.55
	return one


func _ready() -> void:
	toughness = 3
	hit_points = 15
	chase_speed = randf_range(5.0, 6.1)
	rear_up_time = 0.24
	recover_time = 0.35
	bite_range = 1.7
	notice_range = 200.0
	last_ones = 99
	most_attackers = 99
	finds_paths = true
	var out := _heading
	super()
	_heading = out
	temper = Temper.BOLD
	_dither_left = 0.0
	_circle_left = 0.0
	_size = randf_range(0.88, 1.12)
	visual.scale = Vector3.ONE * _size
	extra_height = 0.5


func mob_state_name() -> String:
	return "Emerging" if _crawl > 0.0 else super()


func _physics_process(delta: float) -> void:
	if _crawl > 0.0:
		_crawl -= delta
		var t := 1.0 - maxf(_crawl, 0.0) / 0.55
		global_position = _from.lerp(_to, t) + Vector3.UP * 0.9 * sin(t * PI)
		_animate(delta, 5.0)
		if _crawl <= 0.0:
			_age = 10.0
			_committed = true
			_enter(State.CHASE, 0.0)
		return
	if state == State.HOMEWARD or not yard.is_chasing():
		_go_home(delta)
		return
	var before := prey.health
	super(delta)
	if prey.health < before: # Back towards the way out.
		prey.push(yard.way_out(prey.global_position) * SHOVE + Vector3.UP * 1.5)


## Back to the nearest hole, and gone.
func _go_home(delta: float) -> void:
	state = State.HOMEWARD
	_way_age += delta
	var hole := yard.nearest_hole(global_position)
	var map := get_world_3d().navigation_map
	if _way_age > 0.5 and NavigationServer3D.map_get_iteration_id(map) > 0:
		_way_age = 0.0
		_way = NavigationServer3D.map_get_path(map, global_position, hole, true)
	while _way.size() > 1 and _flat_to(_way[0]).length() < 0.4:
		_way.remove_at(0)
	var way := _flat_to(_way[0] if not _way.is_empty() else hole)
	_heading = _steer(way.normalized()) if way.length() > 0.1 else _heading
	velocity = Vector3(_heading.x * 4.4, velocity.y - 20.0 * delta, _heading.z * 4.4)
	if is_on_floor() and is_on_wall():
		velocity.y = 3.5
	move_and_slide()
	_animate(delta, 4.4)
	if _flat_to(hole).length() < 1.4 or global_position.y < LOWEST:
		queue_free()


# --- Looks --------------------------------------------------------------------------

func _build() -> void:
	var skin: Color = SKIN.pick_random()
	var rag: Color = RAGS.pick_random()
	_body = _box(visual, Vector3(0, 0.62, 0.05), Vector3(0.46, 0.5, 0.36), rag, Vector3(-0.45, 0, 0))
	_box(_body, Vector3(0, -0.02, 0.02), Vector3(0.5, 0.1, 0.4), rag.darkened(0.4))
	_head = _box(visual, Vector3(0, 0.98, -0.2), Vector3(0.40, 0.33, 0.36), skin)
	_box(_head, Vector3(0, -0.04, -0.24), Vector3(0.11, 0.1, 0.18), skin.darkened(0.1))
	for side: float in [-1.0, 1.0]:
		_box(_head, Vector3(side * 0.33, 0.06, 0.04), Vector3(0.34, 0.13, 0.05), skin.lightened(0.06), Vector3(0, side * 0.4, side * 0.35))
		_blob(_head, Vector3(side * 0.10, 0.05, -0.18), 0.04, Color(1.0, 0.78, 0.2), true)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.14, 0.42, 0.08)
		visual.add_child(leg)
		_box(leg, Vector3(0, -0.2, 0), Vector3(0.13, 0.42, 0.14), skin.darkened(0.12))
		_box(leg, Vector3(0, -0.38, -0.07), Vector3(0.15, 0.08, 0.28), skin.darkened(0.2))
		_legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.28, 0.80, -0.08)
		visual.add_child(arm)
		_box(arm, Vector3(0, -0.26, 0), Vector3(0.11, 0.56, 0.12), skin)
		_arms.append(arm)
	_box(_arms[1], Vector3(0, -0.52, -0.3), Vector3(0.09, 0.09, 0.75), HighBasinLand.TIMBER)
	_box(_arms[1], Vector3(0, -0.52, -0.66), Vector3(0.2, 0.2, 0.26), Color(0.42, 0.36, 0.34))


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _part(parent, box, Transform3D(Basis.from_euler(turn), at), color)


func _animate(delta: float, speed: float) -> void:
	_gait += delta * (1.0 + speed * 2.6)
	var stride := minf(speed / 5.0, 1.0)
	for i in 2:
		if _legs[i]:
			_legs[i].rotation.x = sin(_gait + PI * i) * 0.85 * stride
		_arms[i].rotation.x = 0.5 - sin(_gait + PI * i) * 0.7 * stride
	# The club goes up as a warning and comes down with the blow.
	_weight = move_toward(_weight, 1.0 if state == State.REAR_UP else 0.0, delta * (7.0 if state == State.REAR_UP else 14.0))
	if _weight > 0.0:
		_arms[1].rotation.x = lerpf(_arms[1].rotation.x, 2.7, _weight)
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-_heading.x, -_heading.z), 1.0 - exp(-12.0 * delta))
	visual.rotation.x = lerpf(visual.rotation.x, 0.7 if state == State.KNOCKED else -0.12 * stride, 1.0 - exp(-14.0 * delta))
	visual.position.y = absf(sin(_gait)) * 0.07 * stride


func _lose_legs(stage: Node3D, at: Vector3, away: Vector3, kind: Splatter.Kind) -> void:
	Splatter.start(stage, at, away, kind, 0.4)


func _come_apart(stage: Node3D, at: Vector3, away: Vector3, kind: Splatter.Kind) -> void:
	var splatter := Splatter.start(stage, at, away, kind, 0.8, 2.0)
	splatter.lumps(at, 0.34, 3)
	splatter.throw(_head, 0, 0.16, 0.1)
	splatter.throw(_body, 0, 0.18, 0.1)
	for limb in _legs + _arms:
		if limb:
			splatter.throw(limb, 2, 0.06, 0.08, true)
