class_name Bait
extends Tool
## Hay for goats. The boy holds it up while the dwarf aims, and a click makes him throw it
## onto the marked boulder: the one in range nearest the middle of the screen. Works on the
## wall too.

## How far he can throw, in metres.
@export var throw_range := 14.0
@export var throw_speed := 15.0
## Full width of the arc it picks a boulder within, round the middle of the view, in degrees.
@export_range(2.0, 180.0) var snap_angle := 70.0
## Another boulder has to be this many degrees closer before the pick changes.
@export var stickiness := 2.0
## Seconds before he has the next one ready.
@export var pause := 0.9

## The boulder it would go to.
var target: Boulder = null

var _since := 100.0
var _way := MeshInstance3D.new()


func _ready() -> void:
	_way.top_level = true
	_way.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_way.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_way.material_override = RopeMesh.material(Color(1.0, 0.86, 0.45, 0.4), true)
	add_child(_way)


func set_equipped(value: bool) -> void:
	super(value)
	target = null


## The hay itself is in the boy's hand.
func icon_model() -> Node3D:
	return BaitBundle.new()


func can_aim() -> bool:
	return player.state in [Player.State.GROUND, Player.State.AIR, Player.State.ZIP, Player.State.CLIMB]


func can_throw() -> bool:
	return _since >= pause and player.son.state == Son.State.CARRIED


## 1 right after a throw, going down to 0. For his arm.
func just_thrown() -> float:
	return clampf(1.0 - _since / 0.45, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fire"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		_throw()


func _physics_process(delta: float) -> void:
	_since += delta
	target = _pick() if equipped and player.aiming else null
	prompt = ""
	if equipped and player.aiming:
		if player.son.state != Son.State.CARRIED:
			prompt = "The boy is not here to throw it"
		elif target == null:
			prompt = "No boulder in range"
	_way.visible = target != null and can_throw()
	if _way.visible:
		var line := PackedVector3Array()
		for i in 17:
			line.append(ThrownBait.path(_hand(), target, _side_of(target), i / 16.0))
		_way.global_transform = Transform3D.IDENTITY
		_way.mesh = RopeMesh.tube(line, 0.018, 4)


func _throw() -> void:
	if not player.aiming:
		player.notice.emit("Aim before you throw")
	elif target == null or not can_throw():
		Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.5, 2.0)
	else:
		_since = 0.0
		ThrownBait.throw(player.get_parent() as Node3D, _hand(), target, throw_speed)
		Effects.play(player.get_parent(), player.global_position, Effects.swish(), 1.3)


func _hand() -> Vector3:
	return (player.son.get_node(^"Figure") as SonFigure).hand()


func _side_of(rock: Boulder) -> float:
	return 1.0 if (_hand() - rock.top()).dot(rock.global_basis.x) > 0.0 else -1.0


func _pick() -> Boulder:
	var camera := get_viewport().get_camera_3d()
	var best: Boulder = null
	var best_angle := snap_angle / 2.0
	for rock: Boulder in get_tree().get_nodes_in_group(&"boulders"):
		if rock.top().distance_to(player.global_position) > throw_range or _has_bait(rock):
			continue
		var angle := rad_to_deg((rock.top() - camera.global_position).angle_to(-camera.global_basis.z))
		if rock == target:
			angle -= stickiness
		if angle < best_angle and _is_clear(rock):
			best_angle = angle
			best = rock
	return best


func _has_bait(rock: Boulder) -> bool:
	return player.get_parent().get_children().any(func(node: Node) -> bool:
		return node is ThrownBait and (node as ThrownBait).goal() == rock)


func _is_clear(rock: Boulder) -> bool:
	var before := _hand()
	for i in range(1, 11):
		var next := ThrownBait.path(_hand(), rock, _side_of(rock), i / 10.0)
		if not player.probe(before, next - before).is_empty():
			return false
		before = next
	return true
