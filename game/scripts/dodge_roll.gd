class_name DodgeRoll
extends Node
## Rolling out of the way: where he is going, or backwards if he stands still. Nothing can
## hurt him for most of it. He has up to three rolls, and they come back one at a time.
## Not on a rope, and not with his hands or his back full.

signal rolled

const ACTION := &"dodge"
const KEY := KEY_CTRL
const MOST := 3
const GROUP := &"dodge_roll"

@export var refill_time := 3.0
@export var distance := 4.0
@export var time := 0.4
## Seconds from the start in which nothing hurts him.
@export var safe_time := 0.34

var player: Player
var webbing: Webbing
## Rolls he has, with the one that is coming back as a fraction.
var stock := float(MOST)

var _left := 0.0
var _asked := 0.0


func _init(who: Player, web: Webbing) -> void:
	player = who
	webbing = web
	process_physics_priority = 2 # After he has moved, for his spin.


static func listen_for(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var press := InputEventKey.new()
	press.physical_keycode = key
	InputMap.action_add_event(action, press)


func _ready() -> void:
	add_to_group(GROUP)
	listen_for(ACTION, KEY)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION):
		_asked = 0.18 # A press just too early is kept.


func is_rolling() -> bool:
	return _left > 0.0


func can_roll() -> bool:
	return player.can_process() and stock >= 1.0 and not is_rolling() and not player.busy and not webbing.is_pinned() \
			and player.harness == null and player.back_load == null and not player.hands.are_full() \
			and player.state == Player.State.GROUND and player.health > 0.0


func give_one() -> void:
	stock = minf(stock + 1.0, MOST)


func _physics_process(delta: float) -> void:
	stock = minf(stock + delta / refill_time, MOST)
	_asked -= delta
	if is_rolling():
		_left -= delta
		if _left <= 0.0:
			player.visual.rotation.x = 0.0
		else:
			player.visual.rotation.x = -TAU * (1.0 - pow(_left / time, 1.4))
	if _asked > 0.0 and can_roll():
		_asked = 0.0
		roll(player.steering())


func roll(wish: Vector3) -> void:
	if not can_roll():
		return
	var way := wish.normalized() if wish.length() > 0.2 else Vector3.BACK.rotated(Vector3.UP, player.camera_yaw)
	stock -= 1.0
	_left = time
	player.get_up()
	player.safe_for = safe_time
	for tool in player.tools:
		if tool is Axe:
			tool.break_off(time)
	player.visual.rotation.y = atan2(-way.x, -way.z)
	player.lunge(way, distance * (1.0 - 0.12 * webbing.layers), time)
	webbing.tear()
	Effects.play(player.get_parent() as Node3D, player.global_position, DuelSounds.roll(), 1.0, 2.0)
	Effects.dust(player.get_parent() as Node3D, player.global_position + Vector3.DOWN * 0.55, -way, 0.4, Color(0.62, 0.6, 0.5))
	rolled.emit()
