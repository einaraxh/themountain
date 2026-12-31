class_name Hands
extends Node
## What the dwarf does with his hands: carrying heavy things, pushing the cart, turning a
## winch and putting his son down. Everything he can use is in the group "usable" and has:
## offer(hands), the words on the screen or "" for nothing right now; use(hands); and
## spot(), where it is.

@export var player: Player
## How far away he can use something.
@export var reach := 2.1
@export_group("Carrying")
@export var carry_speed := 2.0
## How far off the middle of the view, in degrees, something may be to throw the boy at it.
@export var boy_aim := 24.0
## Forwards and up, in metres per second.
@export var throw_speed := Vector2(4.5, 3.0)
@export var sway := 0.07

const OVERHEAD := Vector3(0, 1.12, 0)
const BoyTarget := preload("res://scripts/boy_target.gd")
## From the middle of the cart to the dwarf pushing it.
const BEHIND := 1.45

## What he carries, if anything.
var cargo: Cargo
var cart: Cart
var winch: Winch
## What he steers, if he stands at its helm: the barge (CloudBarge) or the old lift (SkiLift).
var helm: Node3D
## Whether his son lies on his hand.
var boy := false
var prompt := ""
## Where the boy would fly if he were let go now (boy_target.gd), if anywhere.
var boy_target: Node3D
## Held up for as long as the key is.
var _boy_held := false
var _boy_way := MeshInstance3D.new()

## The end of the cart he stands at: 1 or -1 along the track.
var end := 1.0
var _steps := 0.0
## Shows where the boy will sit. Empty while there is no room.
var _boy_place := {}
var _boy_ring := MeshInstance3D.new()
var _boy_paint := RopeMesh.material(Color.WHITE, true)


func _ready() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.26
	ring.rings = 16
	ring.ring_segments = 5
	_boy_ring.mesh = ring
	_boy_ring.material_override = _boy_paint
	_boy_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boy_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_boy_ring.hide()
	add_child(_boy_ring)
	_boy_way.top_level = true
	_boy_way.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boy_way.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_boy_way.material_override = RopeMesh.material(Color(1.0, 0.86, 0.45, 0.4), true)
	add_child(_boy_way)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"boy") and helm:
		helm.called_boy.emit()
	elif event.is_action_pressed(&"boy") and not player.busy:
		_boy_key()
	elif boy and _boy_held and event.is_action_released(&"boy"):
		_let_boy_go()
	elif boy and event.is_action_pressed(&"fire"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		_let_boy_go()
		get_viewport().set_input_as_handled() # Not a stroke of the tool as well.
	elif boy and (event.is_action_pressed(&"aim") or event.is_action_pressed(&"let_go")):
		boy_to_back()
		get_viewport().set_input_as_handled()
	elif cargo and event.is_action_pressed(&"fire"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
		player.visual.rotation.y = player.camera_yaw
		_part_with(ahead * throw_speed.x + Vector3.UP * throw_speed.y)
		Effects.play(player.get_parent(), player.global_position, Effects.swish(), 0.6)
	elif cargo and event.is_action_pressed(&"let_go"):
		put_down()


func are_full() -> bool:
	return cargo != null or cart != null or winch != null or helm != null or boy


func _physics_process(delta: float) -> void:
	prompt = ""
	if boy and (player.flailing or not player.state in [Player.State.GROUND, Player.State.AIR]):
		boy_to_back() # He needs that hand.
	if boy and _boy_held and not Input.is_action_pressed(&"boy"):
		boy_to_back() # Let go while the game was paused.
	boy_target = _pick_boy_target() if boy else null
	_boy_place = _place_for_boy() if boy else {}
	_boy_ring.visible = boy and boy_target == null
	_show_boy_way()
	if boy:
		_show_boy_ring()
	if (cart or winch or helm) and player.state != Player.State.WORK:
		stop_working() # Something else took hold of him.
	if cart:
		prompt = "Walk to push or pull.  E: let go"
	elif winch:
		prompt = "W: lower   S: raise   E: let go"
	elif helm:
		prompt = helm.helm_prompt()
	elif boy:
		prompt = "Let go of Q: %s   Right click: onto your back" % (boy_target.offer.call() if boy_target else "put him down")
	elif player.looks_at_rope():
		pass # E is for the rope now, and that has a sign of its own.
	elif player.state == Player.State.GROUND:
		var thing := _nearest()
		if thing:
			prompt = thing.call(&"offer", self)
		elif cargo:
			prompt = "E: put down   Click: throw"
	# A heavy load makes him waddle.
	var walking := cargo != null and player.velocity.length() > 0.5
	_steps += delta * 8.0
	player.visual.rotation.z = lerpf(player.visual.rotation.z, sin(_steps) * sway if walking else 0.0, 1.0 - exp(-12.0 * delta))


## E. True if there was something to do.
func use() -> bool:
	if boy:
		put_boy_down()
		return true
	var thing := _nearest()
	if thing:
		thing.call(&"use", self)
		return true
	if cargo:
		put_down()
		return true
	return false


## The closest thing that has something to offer, preferring what is in front of him.
func _nearest() -> Node3D:
	var best: Node3D = null
	var best_rank := INF
	var ahead := -player.visual.global_basis.z
	for thing: Node3D in get_tree().get_nodes_in_group(&"usable"):
		var to: Vector3 = (thing.call(&"spot") as Vector3) - player.global_position
		if absf(to.y) > 1.8:
			continue
		to.y = 0.0
		if to.length() > reach or thing.call(&"offer", self) == "":
			continue
		var rank := to.length() + ahead.angle_to(to) / PI * 1.5
		if rank < best_rank:
			best_rank = rank
			best = thing
	return best


# --- Carrying ----------------------------------------------------------------------

func pick_up(thing: Cargo) -> void:
	cargo = thing
	player.show_tool(false)
	thing.settle_in(player.visual, OVERHEAD, true)
	Effects.play(player.get_parent(), player.global_position, Effects.bonk(), 0.6, -6.0)


func put_down() -> void:
	_part_with(Vector3.ZERO)


## Hands the load over to something else, such as the cart.
func give() -> Cargo:
	var thing := cargo
	cargo = null
	player.show_tool(true)
	return thing


func _part_with(speed: Vector3) -> void:
	var at := _free_spot(speed == Vector3.ZERO)
	give().break_loose(player.get_parent(), at, speed)


## Where the load can go without ending up inside a wall or another barrel, which would
## shoot it out again: ahead of him, else to a side, else over his head.
func _free_spot(gently: bool) -> Vector3:
	var ahead := -player.visual.global_basis.z
	for height: float in [0.1, 0.55, 1.15] if gently else [1.1]:
		for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, PI]:
			var way := ahead.rotated(Vector3.UP, turn) * 0.95
			var at := player.global_position + way + Vector3.UP * height
			if player.probe(player.global_position, way).is_empty() and cargo.has_room(at, gently):
				return at
	return player.global_position + OVERHEAD


# --- The boy -----------------------------------------------------------------------

## Takes him in hand while the key is held, or picks him up again.
func _boy_key() -> void:
	var son := player.son
	if boy:
		_let_boy_go()
	elif player.state != Player.State.GROUND or are_full():
		return
	elif player.back_load:
		_put_load_down()
	elif son.state == Son.State.CARRIED:
		boy = true
		_boy_held = true
		player.show_tool(false)
		son.hold_up()
	elif son.state == Son.State.WAITING:
		var to := son.spot() - player.global_position
		if absf(to.y) <= 1.8 and Vector2(to.x, to.z).length() <= reach:
			son.use(self)
		else:
			player.notice.emit("The boy is too far away")


## Into the marked place if there is one, else onto the ground in front of him.
func _let_boy_go() -> void:
	boy_target = _pick_boy_target()
	if boy_target == null:
		put_boy_down()
		if boy:
			boy_to_back() # There was no room.
		return
	var way := boy_target.global_position - player.global_position
	player.visual.rotation.y = atan2(-way.x, -way.z)
	boy = false
	player.show_tool(true)
	player.son.toss_to(boy_target)
	boy_target = null


## The place in range nearest the middle of the view that can take him, with a free way there.
func _pick_boy_target() -> Node3D:
	var camera := get_viewport().get_camera_3d()
	var best: Node3D = null
	var best_angle := boy_aim
	for target: Node3D in get_tree().get_nodes_in_group(BoyTarget.GROUP):
		if target.global_position.distance_to(player.global_position) > target.reach or target.offer.call() == "":
			continue
		var angle: float = target.off_view(camera) - (3.0 if target == boy_target else 0.0)
		if angle < best_angle and _boy_way_is_free(target):
			best_angle = angle
			best = target
	return best


func _boy_way_is_free(target: Node3D) -> bool:
	var from := player.global_position + Vector3.UP * 0.8
	var before := from
	for i in range(1, 9):
		var next := BoyTarget.path(from, target.global_position, i / 9.0)
		if not player.probe(before, next - before).is_empty():
			return false
		before = next
	return true


func _show_boy_way() -> void:
	_boy_way.visible = boy_target != null
	if boy_target:
		var line := PackedVector3Array()
		for i in 17:
			line.append(BoyTarget.path(player.son.global_position, boy_target.global_position, i / 16.0))
		_boy_way.global_transform = Transform3D.IDENTITY
		_boy_way.mesh = RopeMesh.tube(line, 0.022, 4)


## Whatever he has on his back instead of the boy.
func _put_load_down() -> void:
	var place := _place_for_boy()
	if place.is_empty():
		player.notice.emit("No room for it there")
		Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.5, 2.0)
	else:
		player.back_load.call(&"put_down", place.position)


func put_boy_down() -> void:
	# The key can come right after he was taken up, before the ring has been moved.
	_boy_place = _place_for_boy()
	if _boy_place.is_empty():
		player.notice.emit("No room for him there")
		Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.5, 2.0)
		return
	boy = false
	player.show_tool(true)
	player.son.put_down(_boy_place.position, _boy_place.collider as Node3D)


func boy_to_back() -> void:
	boy = false
	player.show_tool(true)
	player.son.to_back()


## Level ground in front of him, with nothing in between. A little to the left, the side
## he is held on, or the dwarf would hide him from the camera.
func _place_for_boy() -> Dictionary:
	for turn: float in [0.9, -0.9, 0.0]:
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw + turn)
		for distance: float in [1.05, 0.75]:
			if not player.probe(player.global_position, ahead * (distance + 0.25)).is_empty():
				continue
			var hit := player.probe(player.global_position + ahead * distance, Vector3.DOWN * 1.7)
			if not hit.is_empty() and hit.normal.y >= Player.WALKABLE_Y and not hit.collider is Cargo and not Boulder.of(hit):
				return hit
	return {}


func _show_boy_ring() -> void:
	var good := not _boy_place.is_empty()
	_boy_paint.albedo_color = Color(1.0, 0.82, 0.35, 0.9) if good else Color(1.0, 0.25, 0.2, 0.7)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	var at: Vector3 = _boy_place.position if good else player.global_position + ahead * 0.9 + Vector3.DOWN * (Player.HALF_HEIGHT - 0.05)
	var up: Vector3 = _boy_place.normal if good else Vector3.UP
	_boy_ring.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), at + up * 0.04)


# --- Pushing and turning -------------------------------------------------------------

func take_hold(of_cart: Cart, at_end: float) -> void:
	cart = of_cart
	end = at_end
	cart.pusher = self
	_start_working()


func take_crank(of_winch: Winch) -> void:
	winch = of_winch
	_start_working()


func take_helm(of_barge: Node3D) -> void:
	helm = of_barge
	_start_working()


func _start_working() -> void:
	player.show_tool(false)
	player.state = Player.State.WORK
	player.velocity = Vector3.ZERO


func stop_working() -> void:
	if cart:
		cart.pusher = null
	cart = null
	winch = null
	helm = null
	player.show_tool(true)
	if player.state == Player.State.WORK:
		player.state = Player.State.AIR # Finds the ground by itself.


## Drops everything, for when he falls or takes out a tool.
func empty() -> void:
	if boy:
		boy_to_back()
	if cargo:
		put_down()
	if cart or winch or helm:
		stop_working()


## Called by the player instead of walking.
func work(delta: float) -> void:
	for action: StringName in [&"grab", &"let_go", &"jump"]:
		if Input.is_action_just_pressed(action):
			stop_working()
			return
	if winch:
		_turn(delta)
	elif helm:
		helm.steer(self, delta)
	elif cart:
		_push(delta)


func _push(delta: float) -> void:
	if cart.falling:
		stop_working()
		return
	var along := cart.track.along_at(cart.at)
	cart.push = clampf(player.steering().dot(along), -1.0, 1.0)
	if absf(cart.push) < 0.3:
		cart.push = 0.0
	var foot := cart.at + end * BEHIND
	_walk_to(cart.track.point_at(foot) + Vector3.UP * (Player.HALF_HEIGHT + 0.02), delta)
	player.face(-along * end, delta)
	var bridge := cart.track.bridge_at(foot)
	if bridge and not bridge.is_level():
		stop_working()


func _turn(delta: float) -> void:
	var wanted := Input.get_axis(&"move_back", &"move_forward")
	_walk_to(winch.stand.global_position + Vector3.UP * (Player.HALF_HEIGHT + 0.02 + 0.05 * absf(sin(winch.turned))), delta)
	player.face(winch.global_position - player.global_position, delta)
	if absf(wanted) > 0.3 and winch.turn(signf(wanted), delta):
		player.notice.emit("The drawbridge is down" if wanted > 0.0 else "The drawbridge is up")
		stop_working()


func _walk_to(goal: Vector3, delta: float) -> void:
	player.global_position = player.global_position.move_toward(goal, 9.0 * delta)
