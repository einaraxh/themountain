class_name Execution
extends Node
## Finishing off a weakened enemy he has just hit: he is there almost at once and cuts it
## down with one stroke. After one he has to wait before the next, or with a `grudge` fill
## that again, and then anyone weak within reach will do, hit or not. Works on anything in
## the group `enemies` with `can_be_finished()`, `since_hit()` and `finish(from, away)`.

signal executed

const ACTION := &"execute"
const KEY := KEY_F
const SOLID := 1 | 4
## The enemies look for this to know that he can.
const GROUP := &"execution"

@export var reach := 4.0
## How much higher or lower it may stand.
@export var highest := 1.6
## Seconds after a hit in which he can do it to that enemy.
@export var chance := 2.5
## Full width of the arc in front of the camera, in degrees.
@export var arc := 110.0
## Seconds before he can do it again.
@export var pause := 12.0
@export var rush_time := 0.11
## Seconds everything stops as he cuts.
@export var stop_time := 0.13

var player: Player
var webbing: Webbing
## What it costs, on maps that have it. Otherwise there is only the wait.
var grudge: Grudge = null
## The one the arrow points at.
var target: Node3D = null
## Seconds left to wait.
var wait := 0.0

var _victim: Node3D = null
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _gone := 0.0
var _rush_length := 0.11


func _init(who: Player, web: Webbing) -> void:
	player = who
	webbing = web


func _ready() -> void:
	add_to_group(GROUP)
	DodgeRoll.listen_for(ACTION, KEY)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION):
		execute()


func _physics_process(delta: float) -> void:
	wait = maxf(wait - delta, 0.0)
	if _victim != null:
		_rush(delta)
		return
	target = _pick() if _can() else null


## How much of it he has: 1 when he may.
func share() -> float:
	return grudge.amount if grudge else 1.0 - wait / pause


func _can() -> bool:
	return player.can_process() and player.axe.equipped and not player.busy and not player.is_knocked() and not webbing.is_pinned() and player.health > 0.0 \
			and player.harness == null and player.back_load == null and not player.hands.are_full() \
			and player.state in [Player.State.GROUND, Player.State.AIR]


func _pick() -> Node3D:
	var way := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	var best: Node3D = null
	var best_rank := INF
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		if not enemy.has_method(&"can_be_finished") or not enemy.call(&"can_be_finished"):
			continue
		# One that hangs on a wall costs nothing.
		var free := _is_free(enemy)
		if not free and (share() < 1.0 or (grudge == null and enemy.call(&"since_hit") > chance)):
			continue
		var to := (enemy.global_position - player.global_position) * Vector3(1, 0, 1)
		var off := rad_to_deg(to.angle_to(way))
		if absf(enemy.global_position.y + Player.HALF_HEIGHT - player.global_position.y) > highest:
			continue
		if to.length() > reach or (off > arc / 2.0 and to.length() > 1.5):
			continue
		if not _sees(enemy.global_position + Vector3.UP * 0.6) and not _sees(enemy.global_position + Vector3.UP * (1.0 + HealthBars.extra_height(enemy))) \
				and not (free and _sees(enemy.call(&"stand_at"))):
			continue
		var rank := to.length() + off / 12.0
		if rank < best_rank:
			best_rank = rank
			best = enemy
	return best


func _is_free(enemy: Node3D) -> bool:
	return enemy.has_method(&"is_pinned") and enemy.call(&"is_pinned")


func _sees(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.3, point, SOLID, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func execute() -> void:
	if _victim != null or not _can():
		return
	target = _pick()
	if target == null:
		return
	_victim = target
	_from = player.global_position
	_to = _victim.call(&"stand_at") if _is_free(_victim) else _victim.global_position + Vector3.UP * (Player.HALF_HEIGHT + 0.05)
	_gone = 0.0
	if _is_free(_victim):
		pass
	elif grudge:
		grudge.spend()
	else:
		wait = pause
	_rush_length = rush_time * clampf(_from.distance_to(_to) / 4.0, 1.0, 2.0)
	var way := (_to - _from) * Vector3(1, 0, 1)
	player.visual.rotation = Vector3(0.0, atan2(-way.x, -way.z), 0.0)
	player.busy = true # Nothing else moves him, or bites him.
	player.safe_for = 1.0
	player.axe.swing_for_show(AxeSwing.Kind.FOREHAND, 0.55)
	Effects.play(player.get_parent() as Node3D, _from, DuelSounds.execute(), 1.0, 4.0)
	Effects.dust(player.get_parent() as Node3D, _from + Vector3.DOWN * 0.5, -way.normalized(), 0.8, Color(0.62, 0.6, 0.5))


func _rush(delta: float) -> void:
	_gone += delta
	var part := clampf(_gone / _rush_length, 0.0, 1.0)
	player.global_position = _from.lerp(_to, part)
	if part < 1.0:
		return
	var way := ((_to - _from) * Vector3(1, 0, 1)).normalized()
	if is_instance_valid(_victim) and not _victim.is_queued_for_deletion():
		player.note_melee_attack()
		Effects.star(player.get_parent() as Node3D, _victim.global_position + Vector3.UP * 0.6, 1.3)
		var before: Variant = _victim.get(&"health")
		_victim.call(&"finish", _from, way)
		player.report_attack(_victim, before, -1)
	_victim = null
	target = null
	player.busy = false
	player.safe_for = 0.5
	player.velocity = way * 2.0
	Effects.freeze(get_tree(), stop_time)
	executed.emit()
