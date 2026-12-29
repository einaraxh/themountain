class_name ZipTool
extends Tool
## Builds a zipline: first the start, close to the dwarf, then a lower place in view for
## the boy to land. For both, a click stops the view and brings up an outline that the mouse
## moves over the ground and the rock, and the next click builds it. Flat ground gets a
## frame, a wall gets a bracket. The rope and the dwarf hanging from it both need a clear
## path. Belongs to the Hammer, which decides when it is in use.

const VALID := Color(0.45, 1.0, 0.5, 0.6)
const INVALID := Color(1.0, 0.35, 0.25, 0.5)
## Leaving the start post behind packs it up again.
const STAY_CLOSE := 5.0
## How far a bracket keeps the rope from the wall, measured at the ground.
const FROM_WALL := 0.6
## How far from the dwarf the start can go.
const START_REACH := 2.6

@export var max_length := 45.0
@export var min_length := 6.0
## The line has to drop at least this much per metre across.
@export_range(0.0, 1.0) var least_drop := 0.1
## In degrees below level.
@export_range(10.0, 85.0) var steepest := 60.0
## How much the rope hangs, as a share of its length.
@export_range(0.0, 0.1) var sag := 0.03

## What is wrong with the current spot.
var problem := ""

## Whether the mouse moves an outline over the screen. The view stands still meanwhile.
var pointing := false

var _pointer: ScreenPointer
var _hint := {}
## The start post, while the far end still has to be chosen.
var _line: Zipline
var _spot := Vector3.ZERO
## The wall behind the start, if it gets a bracket.
var _wall := {}
var _plan := {}

var _ghost_post := MeshInstance3D.new()
var _ghost_rope := MeshInstance3D.new()
var _ghost_ring := MeshInstance3D.new()
var _ghost_material := RopeMesh.material(VALID, true)


func _ready() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.75
	ring.outer_radius = 0.95
	ring.rings = 24
	ring.ring_segments = 4
	_ghost_ring.mesh = ring
	_pointer = ScreenPointer.new(player)
	player.hurt.connect(func() -> void:
		if player.last_hit != Player.Hit.LIGHT:
			_stop_pointing())
	_ghost_material.disable_fog = true # Far landing places should stay readable.
	for ghost: MeshInstance3D in [_ghost_post, _ghost_rope, _ghost_ring]:
		ghost.top_level = true
		ghost.material_override = _ghost_material
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ghost.hide()
		add_child(ghost)


func set_equipped(value: bool) -> void:
	super(value)
	if not value:
		_stop_pointing()
		_pack_up()
		_hint = {}


func is_aiming() -> bool:
	return _line != null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fire"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		_use()
	elif event.is_action_pressed(&"take_down"):
		_take_down()


func _physics_process(_delta: float) -> void:
	if not equipped:
		return
	_hide_ghosts()
	_hint = {}
	problem = ""
	if pointing and (player.state != Player.State.GROUND or Input.is_action_just_pressed(&"let_go") or Input.is_action_just_pressed(&"jump")):
		_stop_pointing()
	if _line and player.global_position.distance_to(_line.start_ground) > STAY_CLOSE:
		_pack_up()
		player.notice.emit("Packed up the zipline")
	if pointing:
		if _line:
			_find_landing()
		else:
			_find_start()
	elif _line:
		var top := Zipline.top(_line.start_ground)
		_hint = {"at": top, "key": &"fire", "text": "aim for the far end"}
	else:
		var near := Zipline.closest(get_tree(), player.global_position, 3.0)
		if near:
			var here := player.global_position
			var end := near.start_ground if here.distance_to(near.start_ground) < here.distance_to(near.end_ground) else near.end_ground
			if player.is_looking_at(Zipline.top(end)):
				_hint = {"at": Zipline.top(end), "key": &"take_down", "text": "take down"}


func has_hint() -> bool:
	return equipped and (pointing or not _hint.is_empty())


## What a click does, floating over the outline, or why it cannot be. See Hint.
func hint() -> Dictionary:
	return _hint


func _say(at: Vector3, text: String) -> void:
	_hint = {"at": at, "key": &"fire", "text": text} if problem.is_empty() else {"at": at, "key": &"", "text": problem}


func move_marker(motion: Vector2) -> void:
	_pointer.move(motion)


func _near_enough(hit: Dictionary) -> bool:
	return not hit.is_empty() and player.reach_middle().distance_to(hit.position) <= START_REACH


## The view stands still from here on, and so does the dwarf.
func _start_pointing() -> void:
	if player.state != Player.State.GROUND or player.busy:
		return
	if player.son.state != Son.State.CARRIED:
		player.notice.emit("The boy is not with you. Pick him up first")
		return
	if _line:
		_pointer.at = player.get_viewport().get_visible_rect().size / 2.0
	else:
		var first := player.rock_in_reach(Vector2.ZERO)
		_pointer.put_on(player.reach_middle() if first.is_empty() else first.position)
	pointing = true
	player.busy = true
	Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.8)


func _stop_pointing() -> void:
	if pointing:
		pointing = false
		player.busy = false
	_hide_ghosts()


## The right button takes back the last step. False if there is nothing to take back.
func step_back() -> bool:
	if pointing:
		_stop_pointing()
	elif _line:
		_pack_up()
	else:
		return false
	Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.7)
	return true


func _hide_ghosts() -> void:
	for ghost: MeshInstance3D in [_ghost_post, _ghost_rope, _ghost_ring]:
		ghost.hide()


func _use() -> void:
	if not pointing:
		_start_pointing()
	elif not problem.is_empty() or _hint.is_empty():
		Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.5, 2.0)
	elif _line:
		_stop_pointing()
		_throw()
	else:
		_stop_pointing()
		player.turn_towards(_spot)
		_line = Zipline.new()
		player.get_parent().add_child(_line)
		_line.start_at(_spot, _wall)
		Effects.play(player.get_parent(), _spot, Effects.clang(), 0.8)
		Effects.burst(player.get_parent(), _spot, Vector3.UP, 10, 2.0, 0.04, Color(0.93, 0.95, 1.0), 0.5)


func _throw() -> void:
	player.turn_towards(_plan.end)
	_line.aim_at(_plan)
	player.son.throw_to(_line)
	_line = null


func _pack_up() -> void:
	if _line:
		_line.take_down()
		_line = null


func _take_down() -> void:
	_stop_pointing()
	if _line:
		_pack_up()
		return
	var line := Zipline.closest(get_tree(), player.global_position, 3.0)
	if line and player.zipline == null:
		line.take_down()
		Effects.play(player.get_parent(), player.global_position, Effects.twang())
		player.notice.emit("Took down the zipline")


# --- Finding places ----------------------------------------------------------------

## The ground he points at, or the ground right below the wall he points at.
func _find_start() -> void:
	var hit := _pointer.rock()
	if hit.is_empty():
		return
	var too_far := not _near_enough(hit)
	var at: Vector3 = hit.position
	_wall = {}
	if hit.normal.y < Player.WALKABLE_Y:
		var out := _flat(hit.normal)
		hit = _ray(hit.position + out * FROM_WALL + Vector3.UP * 0.1, Vector3.DOWN * 3.0)
		_wall = _bracket_place(hit, out)
		if hit.is_empty() or hit.normal.y < Player.WALKABLE_Y:
			problem = "No flat ground there"
		elif _wall.is_empty():
			problem = "This wall is too uneven"
		if too_far:
			problem = "too far"
		if not problem.is_empty():
			_ghost_material.albedo_color = INVALID
			_show_ghost(at if hit.is_empty() else hit.position, Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw), _wall)
			_say(at, "")
			return
	_spot = hit.position
	if too_far:
		problem = "too far"
	elif Zipline.closest(get_tree(), _spot, 2.0):
		problem = "Too close to another zipline"
	elif not _ray(_spot + Vector3.UP * 0.2, Vector3.UP * (Zipline.POST_HEIGHT + 0.2)).is_empty():
		problem = "Not enough height here"
	_ghost_material.albedo_color = VALID if problem.is_empty() else INVALID
	_show_ghost(_spot, Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw), _wall)
	_say(Zipline.top(_spot), "start a zipline here")


func _show_ghost(ground: Vector3, along: Vector3, wall: Dictionary) -> void:
	_ghost_post.mesh = Zipline.support_mesh(ground, wall)
	_ghost_post.global_transform = Zipline.support_transform(ground, along, wall)
	_ghost_post.show()


## Where a bracket would sit to hold the rope above this ground. `out` points away from
## the wall. Empty when there is no good wall at that height.
func _bracket_place(ground: Dictionary, out: Vector3) -> Dictionary:
	if ground.is_empty() or ground.normal.y < Player.WALKABLE_Y:
		return {}
	var tip := Zipline.top(ground.position)
	var hit := _ray(tip, -out * (FROM_WALL + 1.1))
	if hit.is_empty() or absf(hit.normal.y) > Player.WALKABLE_Y or tip.distance_to(hit.position) < 0.4:
		return {}
	return {"at": hit.position, "normal": hit.normal}


func _flat(v: Vector3) -> Vector3:
	return (v * Vector3(1, 0, 1)).normalized()


## A landing place where he points. Pointing at a wall puts a bracket
## on it if there is ground to land on right below, or else picks the ground further down.
func _find_landing() -> void:
	var hit := _pointer.rock(_pointer.at, max_length * 1.6)
	if hit.is_empty():
		problem = "Point at a lower place for the boy to land"
		_say(Zipline.top(_line.start_ground), "")
		return
	var ground: Vector3 = hit.position
	var wall := {}
	if hit.normal.y < Player.WALKABLE_Y:
		var out := _flat(hit.normal)
		var below := _ray(hit.position + out * FROM_WALL, Vector3.DOWN * 4.0)
		wall = _bracket_place(below, out)
		if wall.is_empty():
			below = _ray(hit.position + out * 0.9, Vector3.DOWN * 12.0)
		if not below.is_empty() and below.normal.y >= Player.WALKABLE_Y:
			ground = below.position
		else:
			problem = "No flat ground there"
	_plan = plan(_line.start_ground, ground, wall)
	if problem.is_empty():
		problem = _plan.problem
	_ghost_material.albedo_color = VALID if problem.is_empty() else INVALID
	_ghost_ring.global_position = ground + Vector3.UP * 0.12
	_ghost_ring.show()
	_show_ghost(ground, ground - _line.start_ground, wall)
	_ghost_rope.global_transform = Transform3D.IDENTITY
	_ghost_rope.mesh = RopeMesh.tube(Zipline.curve(Zipline.top(_line.start_ground), Zipline.top(ground), _plan.sag), 0.06)
	_ghost_rope.show()
	_say(Zipline.top(ground), "throw the boy, %d m" % roundi(_line.start_ground.distance_to(ground)))


## Everything there is to know about a line between two places on the ground.
## `problem` is empty when it can be built.
func plan(start: Vector3, end: Vector3, end_wall := {}) -> Dictionary:
	var way := end - start
	var across := Vector2(way.x, way.z).length()
	var drop := -way.y / maxf(across, 0.01)
	# A gentle line gets a tighter rope, so that it never runs uphill at the end.
	var result := {"start": start, "end": end, "end_wall": end_wall, "sag": minf(sag, maxf(drop, 0.0) * 0.2), "problem": "",
			"landing": end, "boy": end}
	if way.length() < min_length:
		result.problem = "Too close"
	elif drop < least_drop:
		result.problem = "It has to be lower down"
	elif way.length() > max_length:
		result.problem = "Too far: %d of %d m" % [ceili(way.length()), roundi(max_length)]
	elif rad_to_deg(atan(drop)) > steepest:
		result.problem = "Too steep"
	else:
		var stands := _stands(end, way)
		if stands.size() < 2:
			result.problem = "Not enough room to land"
		elif not _clear(start, end, result.sag):
			result.problem = "Something is in the way"
		else:
			result.landing = stands[0]
			result.boy = stands[1]
	return result


## Spots around the end post with ground to stand on and nothing overhead.
func _stands(end: Vector3, way: Vector3) -> Array[Vector3]:
	var found: Array[Vector3] = []
	if not _ray(end + Vector3.UP * 0.2, Vector3.UP * (Zipline.POST_HEIGHT + 0.2)).is_empty():
		return found
	var ahead := (way * Vector3(1, 0, 1)).normalized()
	var side := ahead.cross(Vector3.UP)
	for offset: Vector3 in [ahead, side, -side, -ahead]:
		var hit := _ray(end + offset * 0.95 + Vector3.UP * 1.0, Vector3.DOWN * 1.7)
		if hit.is_empty() or hit.normal.y < Player.WALKABLE_Y or not _ray(end + Vector3.UP, offset * 0.95).is_empty():
			continue
		if _ray(hit.position + Vector3.UP * 0.2, Vector3.UP * 1.4).is_empty():
			found.append(hit.position)
	return found


## Checks the rope itself and the room the dwarf needs while hanging under it.
func _clear(start: Vector3, end: Vector3, hang: float) -> bool:
	var points := Zipline.curve(Zipline.top(start), Zipline.top(end), hang)
	var whole := start.distance_to(end)
	var body := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.38
	body.shape = ball
	body.collision_mask = player.collision_mask
	body.exclude = [player.get_rid()]
	var space := get_world_3d().direct_space_state
	for i in points.size() - 1:
		var step := points[i + 1] - points[i]
		if not _ray(points[i], step).is_empty():
			return false
		body.transform.origin = _belly(points, i, whole)
		body.motion = _belly(points, i + 1, whole) - body.transform.origin
		if space.cast_motion(body)[0] < 1.0:
			return false
	return true


func _belly(points: PackedVector3Array, i: int, whole: float) -> Vector3:
	return points[i] + Vector3.DOWN * (Zipline.hang_at(whole * i / (points.size() - 1), whole) + 0.22)


func _ray(from: Vector3, reach: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + reach, player.collision_mask, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)
