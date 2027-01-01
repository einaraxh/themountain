class_name Gun
extends Tool
## What every gun shares: a click fires at once, he turns to where the shot goes, and a
## run becomes a walk while the gun is up. Also ammo, loading, recoil and finding out what is in the way. What a shot hits is up to each gun.

const ROCK := 1
const TIMBER := 4

signal fired

@export_group("Shot")
@export var shot_range := 9.0
## Health it takes from each enemy it hits, and how hard it throws back one that survives.
@export var damage := 2
@export var damage_min := -1
@export var damage_max := -1
@export var knockback := 11.0
## Seconds between shots while there is still something loaded.
@export var shot_interval := 0.35
## Seconds he keeps it up after a shot, and how long it takes him to lower it.
@export var ready_time := 1.0
@export var raise_time := 0.35
## How hard the dwarf is pushed back, in metres per second.
@export var recoil := 4.0
## The same with no ground under his feet: how fast he is thrown back, and up.
@export var air_recoil := 7.5
@export var air_lift := 2.5
## How far the view jumps up, in degrees.
@export var view_kick := 2.0

@export_group("Ammo")
@export var ammo_name := "shells"
## Shots before it has to be reloaded.
@export var capacity := 1
@export var reload_time := 1.5
## Carried at the start, on top of what is loaded.
@export var start_ammo := 6
@export var max_ammo := 12

## The enemy a shot will hit, for guns that pick one.
var target: Node3D = null
## In the barrel.
var rounds := 0
## In the pack. Guns with the same Ammo Name share it. A gun without Max Ammo uses none.
var ammo: int:
	get:
		return player.pack.count(ammo_name) if max_ammo > 0 else 0
	set(value):
		if max_ammo > 0:
			player.pack.take(ammo_name, ammo)
			player.pack.store(ammo_name, value, max_ammo)

var _reload_left := 0.0
var _interval_left := 0.0
var _since_shot := 100.0
var _shot_hits: Array[Node3D] = []
var _ready_left := 0.0
## 1 up, 0 held low.
var _raised := 0.0
## A click just too early is kept. The shot goes off as soon as it can.
var _asked := false

@onready var muzzle: Marker3D = $Muzzle
@onready var _rest := transform


func _ready() -> void:
	rounds = capacity
	if max_ammo > 0 and not player.restoring_inventory:
		add_ammo(start_ammo)


func set_equipped(value: bool) -> void:
	super(value)
	# Loading starts over if the gun is put away halfway.
	_reload_left = 0.0
	_raised = 0.0
	_ready_left = 0.0
	_asked = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fire"):
		# The click that brings the mouse back into the game is not a shot.
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		pull_trigger()


func _physics_process(delta: float) -> void:
	_interval_left = maxf(_interval_left - delta, 0.0)
	_since_shot += delta
	if not equipped:
		return
	_ready_left -= delta
	_raised = move_toward(_raised, 1.0 if player.aiming else 0.0, delta / raise_time if raise_time > 0.0 else 1.0)
	if _asked and rounds > 0 and _interval_left <= 0.0:
		pull_trigger()
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_finish_reload()
	elif ammo > 0 and (rounds == 0 or (rounds < capacity and _since_shot > 1.5 and not _asked)):
		# By itself when empty, or in a quiet moment when half empty.
		_reload_left = reload_time
	_move(delta)


func is_reloading() -> bool:
	return _reload_left > 0.0


## With a gun he doesn't aim first. After a shot he keeps it up for a while.
func wants_aim() -> bool:
	return _ready_left > 0.0


func zooms() -> bool:
	return false


func _finish_reload() -> void:
	_reload_left = 0.0
	var taken := mini(capacity - rounds, ammo)
	rounds += taken
	player.pack.take(ammo_name, taken)
	Effects.play(player.get_parent(), global_position, Effects.click(), 0.7)


func _move(_delta: float) -> void:
	# Kick up when fired, then dip while the dwarf stuffs in another load.
	var kick := maxf(1.0 - _since_shot / 0.24, 0.0)
	var dip := sin(loaded() * PI) if _reload_left > 0.0 else 0.0
	var low := 1.0 - smoothstep(0.0, 1.0, _raised)
	transform = _rest * Transform3D(Basis(Vector3.RIGHT, kick * 0.7 - maxf(dip * 0.8, low * 0.5)), Vector3(0, 0, kick * 0.25))


## 1 when ready to fire, 0 when empty, and in between while loading.
func loaded() -> float:
	if rounds > 0 and _reload_left <= 0.0:
		return 1.0
	return 1.0 - _reload_left / reload_time if _reload_left > 0.0 else 0.0


## Puts found ammo in the pack. Returns how much there was room for.
func add_ammo(amount: int) -> int:
	return player.pack.store(ammo_name, amount, max_ammo)


func can_aim() -> bool:
	return player.state in [Player.State.GROUND, Player.State.AIR, Player.State.ZIP]


func can_shoot() -> bool:
	return can_aim() and not player.busy and not player.is_knocked() and not player.hands.are_full()


func pull_trigger() -> void:
	_asked = false
	if not can_shoot():
		return
	if rounds == 0:
		if ammo == 0 and _interval_left <= 0.0:
			_interval_left = shot_interval
			Effects.play(player.get_parent(), global_position, Effects.click())
			player.notice.emit("Out of %s" % ammo_name)
		return
	if _interval_left > 0.0:
		_asked = true
		return
	_take_aim()
	# A shell that is still in the barrel can be fired in the middle of loading.
	_reload_left = 0.0
	rounds -= 1
	_interval_left = shot_interval
	_since_shot = 0.0
	_ready_left = ready_time
	_shot_hits.clear()
	_shoot()
	ActOneMediumSpider.hear_combat(player, _shot_hits)
	_shot_hits.clear()
	player.view_kicked.emit(deg_to_rad(view_kick))
	fired.emit()


## `kind` is how the enemy comes apart if this kills it.
func _hit(enemy: Node3D, kind: Splatter.Kind) -> void:
	_shot_hits.append(enemy)
	var before: Variant = enemy.get(&"health")
	var lower := damage if damage_min < 0 else damage_min
	var upper := damage if damage_max < 0 else damage_max
	var rolled := randi_range(mini(lower, upper), maxi(lower, upper))
	if enemy.has_method(&"take_hit"):
		enemy.call(&"take_hit", player.global_position, rolled, knockback, 0.0, kind)
	else:
		enemy.call(&"take_blast", player.global_position, kind)
		rolled = -1
	player.report_attack(enemy, before, rolled)


## In an instant, so that the shot goes off with the click.
func _take_aim() -> void:
	transform = _rest
	var way := aim_direction()
	player.visual.rotation.y = atan2(-way.x, -way.z)
	_raised = 1.0
	# He doesn't run and shoot. The shot breaks his run, and he walks while the gun is up.
	if player.state == Player.State.GROUND:
		var flat := (player.velocity * Vector3(1, 0, 1)).limit_length(player.walk_speed)
		player.velocity = Vector3(flat.x, player.velocity.y, flat.z)


## Pushes him away from where the shot went. In the air it stops whatever speed he had
## towards it, and throws him.
func _kick_back(forward: Vector3) -> void:
	if player.state != Player.State.AIR:
		player.push(-forward * recoil)
		return
	var ahead := player.velocity.dot(forward)
	# Going backwards already, from the shot before, adds only half.
	player.push(-forward * (ahead * (1.0 if ahead > 0.0 else 0.5) + air_recoil) + Vector3.UP * air_lift)


## Each gun fills this in.
func _shoot() -> void:
	pass


## Flat direction the camera looks in.
func _view_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)


func in_range(enemy: Node3D) -> bool:
	return enemy.global_position.distance_to(player.global_position) <= shot_range


func _enemies_in_range() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		if not enemy.is_queued_for_deletion() and in_range(enemy):
			found.append(enemy)
	return found


func _clear_path(enemy: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.2,
			enemy.global_position + Vector3.UP * 0.35, ROCK | TIMBER, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or enemy.is_ancestor_of(hit.collider)
