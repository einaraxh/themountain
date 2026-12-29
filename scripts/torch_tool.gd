extends LanternTool
## A burning torch in his hand, and a bundle of more. A click sets one where the outline shows: on a
## wall in an iron bracket, or on the floor between a few stones. The one in his hand is never used up.

const Torch := preload("res://scripts/torch.gd")
const Shape := preload("res://scripts/torch_shape.gd")

signal placed(torch: Node3D)

@export_group("Placing")
@export var most := 12
## How far from his chest he can set one, in metres.
@export var arm := 2.6
## Metres between two torches.
@export var apart := 1.2

var left := 12

## Where the next one would go: position and normal. Empty when there is no room.
var _place := {}
var _outlines: Array[Node3D] = []
var _pause := 0.0
var _hold := Vector3.ZERO


func _init() -> void:
	title = "Torch"
	light_range = 9.5
	light_energy = 0.6
	plain_energy = 2.0
	# His fist holds the shaft a bit above its foot.
	hold_at = Vector3(0.66, 0.22, -0.42)
	_hold = hold_at
	var body := Node3D.new()
	body.name = "Body"
	add_child(body)
	var stick := Node3D.new()
	stick.position.y = -0.2
	body.add_child(stick)
	Shape.stick(stick)
	Shape.fire(stick)
	var fire := Marker3D.new()
	fire.name = "Flame"
	fire.position.y = Shape.FIRE - 0.12
	body.add_child(fire)


func _ready() -> void:
	super()
	left = most
	var look := RopeMesh.material(Color(1.0, 0.80, 0.42, 0.75), true)
	for wall: bool in [false, true]:
		var outline := Node3D.new()
		Torch.build(outline, wall, look)
		outline.top_level = true
		outline.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		outline.hide()
		add_child(outline)
		_outlines.append(outline)


## For the picture on the bar: without the outlines, and without the light.
func icon_model() -> Node3D:
	var model := Node3D.new()
	Shape.stick(model)
	for one: Array in [[0.085, 0.40, Color(1.0, 0.58, 0.16)], [0.05, 0.24, Color(1.0, 0.86, 0.45)]]:
		Shape.part(model, Shape.rod(one[0], 0.0, one[1], 5), Transform3D(Basis.IDENTITY, Vector3.UP * (Shape.LENGTH + 0.08 + one[1] / 2.0)), Shape.paint(one[2]))
	return model


func set_equipped(value: bool) -> void:
	super(value)
	if not value:
		for outline in _outlines:
			outline.hide()


func _physics_process(delta: float) -> void:
	super(delta)
	_pause = maxf(_pause - delta, 0.0)
	hold_at = hold_at.lerp(_hold, 1.0 - exp(-9.0 * delta))
	var ready := equipped and player.state == Player.State.GROUND and not player.hands.are_full() and not player.busy
	_place = _find_place() if ready and left > 0 else {}
	for wall in 2:
		_outlines[wall].visible = not _place.is_empty() and _pause <= 0.0 and (wall == 1) == _is_wall(_place)
		if _outlines[wall].visible:
			_outlines[wall].global_transform = Torch.pose(_place.position, _place.normal)
	prompt = "Click: place torch (%d left)" % left if _place else "No torches left" if left == 0 else ""


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"fire") or _pause > 0.0:
		return
	if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if _place.is_empty() or left <= 0:
		player.notice.emit("No torches left. Take one back with E" if left <= 0 else "No room for a torch there")
		return
	_set_it()


func _set_it() -> void:
	var torch := Torch.new()
	torch.on_wall = _is_wall(_place)
	var at := Torch.pose(_place.position, _place.normal)
	torch.transform = at
	torch.taken.connect(func(_torch: Node3D) -> void: left = mini(left + 1, most))
	player.get_parent().add_child(torch)
	left -= 1
	_pause = 0.35
	# He turns to it and reaches out.
	var way := at.origin - player.global_position
	player.visual.rotation.y = atan2(-way.x, -way.z)
	hold_at = _hold + Vector3(-0.25, 0.25 if torch.on_wall else -0.35, -0.35)
	Effects.play(player.get_parent(), at.origin, Effects.clack() if torch.on_wall else Effects.bonk(), 0.9, -4.0)
	Effects.burst(player.get_parent(), torch.flame(), Vector3.UP, 10, 1.8, 0.03, Color(1.0, 0.7, 0.3), 0.6)
	placed.emit(torch)


static func _is_wall(place: Dictionary) -> bool:
	return not place.is_empty() and place.normal.y <= Player.WALKABLE_Y


## What he looks at, if he can reach it. Otherwise the wall that way, or the floor in front of him.
func _find_place() -> Dictionary:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return {}
	var chest := player.global_position + Vector3.UP * 0.45
	var look := -eye.global_basis.z
	# From beside him on, so that nothing between him and the camera counts.
	var start := eye.global_position + look * maxf((chest - eye.global_position).dot(look), 0.0)
	var seen := _ray(start, start + look * 30.0)
	if _fits(seen, chest):
		return seen
	var goal: Vector3 = seen.position if seen else start + look * 30.0
	var way := (goal - chest)
	# High enough to be seen over his head.
	var hand := chest + Vector3.UP * 0.65
	way.y = clampf(way.y, -0.1 * Vector2(way.x, way.z).length(), 0.5 * Vector2(way.x, way.z).length())
	var wall := _ray(hand, hand + way.normalized() * arm)
	if _is_wall(wall) and _fits(wall, chest):
		return wall
	# To the right, where he does not hide it.
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw - 0.6) * 1.6
	if _ray(chest, chest + ahead).is_empty():
		var ground := _ray(chest + ahead, chest + ahead + Vector3.DOWN * 2.2)
		if _fits(ground, chest) and not _is_wall(ground):
			return ground
	return {}


func _fits(hit: Dictionary, chest: Vector3) -> bool:
	if hit.is_empty() or chest.distance_to(hit.position) > arm or hit.normal.y < -0.6:
		return false
	var feet := player.global_position.y - Player.HALF_HEIGHT
	if _is_wall(hit) and (hit.position.y < feet + 0.5 or hit.position.y > player.global_position.y + 1.7):
		return false
	# Not right under him, and not into another one.
	if Vector2(hit.position.x - chest.x, hit.position.z - chest.z).length() < 0.6:
		return false
	for torch: Node3D in get_tree().get_nodes_in_group(&"torches"):
		if torch.global_position.distance_to(hit.position) < apart:
			return false
	return _ray(chest, hit.position + hit.normal * 0.1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid()]))
