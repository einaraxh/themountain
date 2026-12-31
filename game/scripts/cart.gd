class_name Cart
extends AnimatableBody3D
## The mine cart. Runs along a Track: pushed by the dwarf, or by itself downhill. A
## loaded one is slower to push and harder to stop. Without a bridge it goes over the edge.

@export var track: Track
@export var capacity := 6
## Where on the track it starts, and comes back to, in metres.
@export var home := 47.0
@export_group("Rolling")
@export var gravity := 10.0
## Slows it down on its own, in metres per second each second.
@export var friction := 0.2
@export var top_speed := 11.0
@export_group("Pushing")
@export var push_speed := 3.6
## Share of the pushing speed lost with a full load.
@export_range(0.0, 0.9) var load_drag := 0.45
@export var push_strength := 7.0

signal went_over
signal came_back

const HALF := 0.95

var at := 0.0
var speed := 0.0
var falling := false
var cargo: Array[Cargo] = []
var pusher: Hands
## How hard and which way the pusher pushes, from -1 to 1 along the track.
var push := 0.0

var _fall_speed := Vector3.ZERO
var _fall_time := 0.0
var _rumble := 0.0
var _wheels: Array[Node3D] = []
var _lid := CollisionShape3D.new()


func _ready() -> void:
	sync_to_physics = false
	collision_layer = Cargo.SOLID
	collision_mask = 0
	add_to_group(&"usable")
	add_to_group(&"figures")
	set_meta(&"light_height", 1.5) # Above its own sides, which would shade it.
	add_to_group(&"no_climb")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.50, 0.33, 0.20)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Drawbridge.IRON
	for part: Array in [[Vector3(0, 0.42, 0), Vector3(1.1, 0.12, 1.8)], [Vector3(0.6, 0.72, 0), Vector3(0.1, 0.62, 1.8)],
			[Vector3(-0.6, 0.72, 0), Vector3(0.1, 0.62, 1.8)], [Vector3(0, 0.72, 0.9), Vector3(1.3, 0.62, 0.1)],
			[Vector3(0, 0.72, -0.9), Vector3(1.3, 0.62, 0.1)]]:
		_part(part[0], part[1], wood)
		_solid(part[0], part[1])
	for z: float in [-0.93, 0.93]:
		_part(Vector3(0, 0.98, z), Vector3(1.42, 0.1, 0.12), iron)
	for x: float in [-0.65, 0.65]:
		_part(Vector3(x, 0.98, 0), Vector3(0.12, 0.1, 1.95), iron)
	for z: float in [-0.55, 0.55]:
		for x: float in [-Track.GAUGE / 2.0, Track.GAUGE / 2.0]:
			var wheel := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.2
			disc.bottom_radius = 0.2
			disc.height = 0.12
			disc.radial_segments = 8
			disc.rings = 0
			wheel.mesh = disc
			wheel.material_override = iron
			var axle := Node3D.new()
			axle.position = Vector3(x, 0.4, z)
			wheel.rotation.z = PI / 2.0
			axle.add_child(wheel)
			add_child(axle)
			_wheels.append(axle)
	# With something in it, the cart is solid up to the rim.
	_lid.shape = BoxShape3D.new()
	(_lid.shape as BoxShape3D).size = Vector3(1.1, 0.6, 1.7)
	_lid.position.y = 0.7
	_lid.disabled = true
	add_child(_lid)
	go_home.call_deferred()


func _part(where: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = size
	part.position = where
	part.material_override = material
	add_child(part)


func _solid(where: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position = where
	add_child(shape)


func go_home() -> void:
	falling = false
	at = home
	speed = 0.0
	_place()
	reset_physics_interpolation()


func is_on(bridge: Drawbridge) -> bool:
	return not falling and (track.bridge_at(at - HALF) == bridge or track.bridge_at(at + HALF) == bridge)


## 0 when empty, 1 when full.
func fullness() -> float:
	return float(cargo.size()) / capacity


func _physics_process(delta: float) -> void:
	if falling:
		_fall(delta)
		return
	if pusher:
		var wanted := push * push_speed * (1.0 - load_drag * fullness())
		speed = move_toward(speed, wanted, push_strength * (1.0 - 0.6 * fullness()) * delta)
	else:
		speed -= track.along_at(at).y * gravity * delta
		speed = clampf(move_toward(speed, 0.0, friction * delta), -top_speed, top_speed)
	if absf(speed) < 0.01:
		return
	at = _stopped_by(at + speed * delta)
	_place()
	for wheel in _wheels:
		wheel.rotation.x += speed * delta / 0.2
	_rumble += absf(speed) * delta
	if _rumble > 0.9:
		_rumble = 0.0
		Effects.play(get_parent(), global_position, Effects.click(), 0.35 + absf(speed) * 0.03, minf(absf(speed) - 6.0, 2.0))
	_run_over()
	var bridge := track.bridge_at(at)
	if bridge and not bridge.is_level():
		_go_over()


## The buffers, and a drawbridge that stands up in front of it.
func _stopped_by(next: float) -> float:
	var behind := HALF
	var ahead := HALF
	if pusher:
		if pusher.end > 0.0:
			ahead = Hands.BEHIND + 0.4
		else:
			behind = Hands.BEHIND + 0.4
	var lowest := HALF + 0.15
	var highest := track.length() - HALF - 0.15
	for gap in track.gaps():
		var bridge: Drawbridge = gap.bridge
		if bridge.is_level() or not bridge.stands_up():
			continue
		if gap.hinge == gap.from and at <= gap.from:
			highest = minf(highest, gap.from - ahead - 0.1)
		elif gap.hinge == gap.to and at >= gap.to:
			lowest = maxf(lowest, gap.to + behind + 0.1)
	if (next < lowest and speed < 0.0) or (next > highest and speed > 0.0):
		if absf(speed) > 1.0:
			Effects.play(get_parent(), global_position, Effects.clang(), 0.6, -2.0)
		speed *= -0.1
		return clampf(next, minf(lowest, at), maxf(highest, at))
	return next


func _place() -> void:
	global_transform = Transform3D(Basis.looking_at(track.along_at(at)), track.point_at(at))


## Out of the way! Or not.
func _run_over() -> void:
	if pusher or absf(speed) < 2.5:
		return
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		var to := to_local(player.global_position)
		var way := -signf(speed) # Ahead is -Z.
		if absf(to.x) < 0.95 and to.z * way > 0.0 and absf(to.z) < 1.5 and to.y < 1.2:
			var aside := global_basis.x * (1.0 if to.x >= 0.0 else -1.0)
			player.push(aside * 6.0 + global_basis.z * way * 2.0)
			player.jolted.emit(0.5)
			Effects.play(get_parent(), player.global_position, Effects.bonk())


func _go_over() -> void:
	falling = true
	_fall_time = 0.0
	_fall_speed = track.along_at(at) * speed
	went_over.emit()


func _fall(delta: float) -> void:
	_fall_time += delta
	_fall_speed += Vector3.DOWN * 14.0 * delta
	global_position += _fall_speed * delta
	rotate_object_local(Vector3.RIGHT, -signf(_fall_speed.dot(-global_basis.z) + 0.01) * delta * 1.2)
	if _fall_time > 3.5:
		for thing in cargo:
			thing.queue_free()
		cargo.clear()
		_lid.disabled = true
		go_home()
		came_back.emit()


## Everything of one kind leaves the cart.
func unload(kind: Cargo.Kind) -> Array[Cargo]:
	var out: Array[Cargo] = cargo.filter(func(thing: Cargo) -> bool: return thing.kind == kind)
	cargo = cargo.filter(func(thing: Cargo) -> bool: return thing.kind != kind)
	for i in cargo.size():
		cargo[i].position = _slot(i)
	_lid.disabled = cargo.is_empty()
	return out


func _slot(index: int) -> Vector3:
	return Vector3(0.27 * (index % 2 * 2 - 1), 0.78 + 0.1 * (index % 3), 0.55 * (1 - index / 2))


# --- For Hands --------------------------------------------------------------------

## 1 or -1 when he stands at an end of the cart, 0 at its sides.
func _end_near(hands: Hands) -> float:
	var to := to_local(hands.player.global_position)
	return -signf(to.z) if absf(to.z) > 0.95 and absf(to.x) < 0.95 else 0.0


func offer(hands: Hands) -> String:
	if falling:
		return ""
	if hands.cargo:
		return "E: put it in the cart" if cargo.size() < capacity else "The cart is full"
	if _end_near(hands) != 0.0:
		return "E: take hold of the cart"
	return "E: take one out" if not cargo.is_empty() else "Take hold of the cart from either end"


func use(hands: Hands) -> void:
	if hands.cargo:
		if cargo.size() < capacity:
			var thing := hands.give()
			thing.settle_in(self, _slot(cargo.size()))
			cargo.append(thing)
			_lid.disabled = false
			Effects.play(get_parent(), global_position, Effects.bonk(), 0.8)
	elif _end_near(hands) != 0.0:
		hands.take_hold(self, _end_near(hands))
	elif not cargo.is_empty():
		hands.pick_up(cargo.pop_back())
		_lid.disabled = cargo.is_empty()


func spot() -> Vector3:
	return global_position + Vector3.UP * 0.6
