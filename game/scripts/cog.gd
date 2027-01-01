class_name Cog
extends Node3D
## The new wooden cogwheel for the lift. In the lightest weight class: it goes on his back,
## where his son would sit, and there is room for only one of them.

const RADIUS := 0.62
## On his back, behind the harness.
const ON_BACK := Vector3(0, 0.12, 0.39)
const LYING := 0.13

var player: Player
var seat: LoadSeat

var _on_back := false
var _look_wait := 0.0


func _ready() -> void:
	add_to_group(&"usable")
	model(BasinBuilder.new(5)).part(self)


## Lies flat, with its axle along Y.
static func model(into: BasinBuilder) -> BasinBuilder:
	var pale := Color(0.80, 0.62, 0.38)
	into.use(BasinPaint.WOOD, pale)
	into.round_beam(Vector3.DOWN * 0.1, Vector3.UP * 0.1, RADIUS * 0.84, RADIUS * 0.84, 12, pale.lightened(0.1))
	for i in 10:
		var turn := Basis(Vector3.UP, TAU * i / 10.0)
		into.box(Transform3D(turn, turn * Vector3(RADIUS * 0.92, 0, 0)), Vector3(0.24, 0.2, 0.2))
	into.use(BasinPaint.WOOD, pale.darkened(0.3))
	for i in 3:
		into.box(Transform3D(Basis(Vector3.UP, PI * i / 3.0), Vector3.ZERO), Vector3(RADIUS * 1.6, 0.25, 0.13))
	into.use(BasinPaint.PALE, Color(0.36, 0.36, 0.42))
	into.round_beam(Vector3.DOWN * 0.16, Vector3.UP * 0.16, 0.17, 0.17, 8)
	return into


func is_lying() -> bool:
	return not _on_back and seat == null


func to_back() -> void:
	seat = null
	_on_back = true
	reparent(player.visual)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	player.back_load = self
	follow(Transform3D.IDENTITY)
	reset_physics_interpolation()
	Effects.play(player.get_parent(), global_position, Effects.bonk(), 0.8, -4.0)


## Goes where his torso goes.
func follow(torso: Transform3D) -> void:
	transform = torso * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), ON_BACK)


func put_down(at: Vector3) -> void:
	_leave_back()
	reparent(player.get_parent())
	global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), at + Vector3.UP * LYING)
	reset_physics_interpolation()
	Effects.play(player.get_parent(), at, Effects.bonk(), 0.7, -2.0)


func put_in(where: LoadSeat) -> void:
	_leave_back()
	seat = where
	reparent(where.holder)
	create_tween().tween_property(self, "transform", where.cog_place, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Effects.play(player.get_parent(), global_position, Effects.bonk(), 0.7)


func _leave_back() -> void:
	if _on_back:
		player.back_load = null
	_on_back = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## When the land has only just been made.
func wait_for_ground() -> void:
	_look_wait = 2.0


## A drawbridge can go up under it, or it was put too close to an edge.
func _physics_process(delta: float) -> void:
	_look_wait -= delta
	if _look_wait > 0.0 or not is_lying():
		return
	_look_wait = 0.4
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 60.0, 5)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.position.y < -0.2:
		global_position = player.last_safe.origin + Vector3.DOWN * (Player.HALF_HEIGHT - LYING)
	elif global_position.y - hit.position.y > 0.5:
		var deep: float = global_position.y - hit.position.y
		_look_wait = sqrt(deep * 0.1) + 0.3
		create_tween().tween_property(self, "global_position", hit.position + Vector3.UP * LYING, sqrt(deep * 0.1)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func offer(hands: Hands) -> String:
	if not is_lying() or hands.are_full():
		return ""
	return "Your back is full" if hands.player.son.state == Son.State.CARRIED else "E: carry the cog"


func use(hands: Hands) -> void:
	if hands.player.son.state == Son.State.CARRIED:
		hands.player.notice.emit("Your back is full. C puts the boy down")
	else:
		to_back()


func spot() -> Vector3:
	return global_position
