class_name Hammer
extends Tool
## Everything the dwarf builds on the mountain. The right button picks what: nails (which
## the player knows as pitons) and anchors, or ziplines, whichever make sense where he is.
##
## While the player holds Shift there is an outline. The view and the dwarf stand still, and
## the mouse moves the outline over the rock, wherever it points. A nail stops at the end of
## his reach. On a wall close to the ground, or at the edge of a ledge, it becomes an anchor,
## which starts a line or ends the one he is on, and hangs there with a click. A nail is put
## in place by that click, and the hammering begins at once: see HammerGame for the ways to
## do that. On the ground Shift is also for running, so there he has to stand still. The
## zipline still begins with a click.
##
## A nail goes on from the one that the harness is locked to. Is that not the end of the
## line, then a new line splits off there.

signal said(text: String)
signal struck(quality: int)

enum Job { NAIL, ZIPLINE }
## HELD is only a moment now: the click that places a nail also begins the hammering.
enum Step { IDLE, AIMING, HELD, HAMMERING }

@export_group("Nail marker")
## How far from the dwarf a nail can go, in metres, the same in every direction. Together
## with his Tether this is as long as a stretch of rope gets.
@export var marker_reach := 1.8
## Where it shows up first, above his middle.
@export var marker_start := 1.1
## How far the marker moves on screen for each step of the mouse.
@export var pointer_speed := 1.0

@export_group("Hammering")
## How much faster each perfect blow in a row makes the next one.
@export_range(0.0, 0.3) var faster_in_a_row := 0.07
## It never gets faster than this.
@export var top_tempo := 1.7
## In loose rock: how much faster it goes, and how far a blow gets.
@export var loose_tempo := 1.2
@export var loose_sinks := 0.6

@export_group("Drifting hammer, the old kind")
## How far the hammer moves on screen for each step of the mouse.
@export var steering := 0.8
## The same for the right stick at full tilt, in pixels per second.
@export var stick_steering := 420.0
## How fast it drifts off by itself, in pixels per second at a window height of 900.
@export var drift_speed := 65.0
## How often the drift changes direction. Higher is more restless.
@export var drift_change := 0.45
## How heavy the hammer feels: lower follows the mouse more slowly.
@export var response := 11.0
## How far a blow throws it off the nail, in the same pixels.
@export var recoil := 95.0
## How close to the nail counts.
@export var perfect_radius := 14.0
@export var good_radius := 30.0
## How far each blow drives the nail in. At 1 it is done.
@export var perfect_sinks := 0.5
@export var good_sinks := 0.34
@export var miss_sinks := 0.1

@export_group("Simple gear")
## What a piton is called in his pack, if he only has so many. Empty: as many as he likes.
@export var piton_item := ""
@export var most_pitons := 6
## Leaves out the zipline.
@export var only_pitons := false

const VALID := Color(0.45, 1.0, 0.5, 0.55)
const FINISH := Color(1.0, 0.78, 0.3, 0.65)
const INVALID := Color(1.0, 0.35, 0.25, 0.45)
const TITLES: Array[String] = ["Piton", "Zipline"]
## How far off he can pull out a nail.
const TAKE_REACH := 3.0
## Pointing this close to a nail or anchor that is already there joins the line to it.
const JOIN_NEAR := 0.6
## How far off he can put up an anchor.
const ANCHOR_REACH := 2.8
## A nail up to this high above the ground becomes an anchor.
const ANCHOR_BELOW := 1.5
## Pointing this far below the edge of a ledge still puts it on the edge.
const BELOW_EDGE := 1.0
## How far from the edge or wall the spot on the ground can be that he points at.
const EDGE_REACH := 1.5
## While he is on a line, anything further off than this is only the view behind his nail.
const ANCHOR_SEEN := 7.0
## A clamp on an edge may be this close to where the line began. A plate on a wall has to be
## further off, or low pitons would turn into anchors.
const LOW_EXIT := 1.6
## How long he says why something cannot be done, in seconds.
const COMPLAINT := 1.8
## Each perfect blow in a row rings higher, in semitones.
const SCALE: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19]

var job := Job.NAIL
var step := Step.IDLE
## What the player does while hammering. Null when he does not.
var game: HammerGame
## Perfect blows in a row, from nail to nail.
var streak := 0
var nail_position := Vector3.ZERO
## On the wall dwarf_climb.gd moves it.
var on_wall := false
## The loose rock the nail goes into, if any.
var loose: LooseRock
## What is wrong with the current spot, for the hint.
var problem := ""
var hammering: bool:
	get: return step == Step.HAMMERING

var _nail_normal := Vector3.ZERO
var _sunk := 0.0
var _shown_sunk := 0.0
var _swing := 1.0
var _pointer: ScreenPointer
## Whether he is putting up the first anchor of a new line.
var _starting := false
## Whether it is an anchor instead of a nail, and its place, see AnchorPost.
var _is_anchor := false
var _post := {}
## The nail or anchor of another line to join, its `line` and `index`, or empty.
var _joint := {}
var _spot := {}
var _plan := {}
var _held_from := Player.State.GROUND
## Which nail of his line he goes on from.
var _from := 0
## Something that cannot be done, shown for a moment, see Hint.
var _complaint := {}
var _complaint_left := 0.0


@onready var zip_tool: ZipTool = $ZipTool
@onready var _rest := transform
var _ghost_rope := MeshInstance3D.new()
var _ghost_nail := MeshInstance3D.new()
var _ghost_post := AnchorPost.new()
var _ghost_material := RopeMesh.material(VALID, true)
## Shows through the dwarf, who may be standing in front of the spot.
var _marker_material := RopeMesh.material(VALID, true)
var _iron := RopeMesh.material(RopeBase.IRON)


func _ready() -> void:
	for ghost: MeshInstance3D in [_ghost_rope, _ghost_nail, _ghost_post]:
		ghost.top_level = true
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ghost.material_override = _ghost_material
		ghost.hide()
		add_child(ghost)
	_marker_material.no_depth_test = true
	_ghost_post.paint(_marker_material)
	_ghost_nail.mesh = RopeBase.nail_mesh()
	_pointer = ScreenPointer.new(player)
	player.hurt.connect(func() -> void:
		if player.last_hit != Player.Hit.LIGHT:
			cancel())


func set_equipped(value: bool) -> void:
	super(value)
	cancel()
	_choose(Job.NAIL)


# --- What to build -------------------------------------------------------------------

## Whether something makes sense where the dwarf is now.
func can_build(what: Job) -> bool:
	return what == Job.NAIL or (player.state == Player.State.GROUND and not only_pitons)


func _choose(what: Job) -> void:
	job = what
	zip_tool.set_equipped(equipped and job == Job.ZIPLINE)


func _choose_next() -> void:
	for i in range(1, Job.size()):
		var next := (job + i) % Job.size() as Job
		if can_build(next):
			_choose(next)
			Effects.play(player.get_parent(), player.global_position, Effects.click(), 1.0 + 0.15 * next)
			return


## Off the ground a zipline makes no sense any more.
func _drop_senseless_job() -> void:
	if job == Job.ZIPLINE and player.state == Player.State.CLIMB:
		_choose(Job.NAIL)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"hammer_kind"):
		_change_kind()
	elif event.is_action_pressed(&"aim"):
		if step != Step.IDLE:
			cancel()
		elif not zip_tool.step_back():
			_choose_next()
	elif job == Job.ZIPLINE:
		return # It listens for itself.
	elif event.is_action_pressed(&"fire"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		_use()
	elif event.is_action_released(&"fire") and hammering:
		_blow(game.release())
	elif event.is_action_pressed(&"take_down") and step < Step.HELD:
		_take_down()


func _physics_process(_delta: float) -> void:
	if not equipped:
		return
	if step != Step.IDLE and ((player.harness == null and not _starting) or player.state != _held_from \
			or Input.is_action_just_pressed(&"let_go") or Input.is_action_just_pressed(&"jump")):
		cancel()
	if job == Job.NAIL:
		if step == Step.AIMING and (not Input.is_action_pressed(&"run") or _wants_to_walk()):
			cancel()
		elif step == Step.IDLE and Input.is_action_just_pressed(&"run"):
			_start_aiming()
	if step >= Step.HELD:
		return
	_drop_senseless_job()
	_hide_ghosts()
	problem = ""
	if job == Job.NAIL and step == Step.AIMING:
		_find_spot()


## On the ground Shift is for running as well.
func _wants_to_walk() -> bool:
	return player.state == Player.State.GROUND and player.steering().length() > 0.2


func _hide_ghosts() -> void:
	for ghost: MeshInstance3D in [_ghost_rope, _ghost_nail, _ghost_post]:
		ghost.hide()


# --- Placing a nail ------------------------------------------------------------------

## Looks for rock where the player points, and shows where the rope would run.
func _find_spot() -> void:
	_spot = _pointer.rock()
	_is_anchor = false
	_joint = {}
	if not _starting:
		_joint = _find_joint(_spot)
		if _joint.is_empty():
			_joint = _find_joint(_pointer.rock_towards(_in_reach, player.reach_middle()))
	if not _joint.is_empty():
		_show_joint()
		return
	if _starting:
		if _spot.is_empty():
			return
		_is_anchor = true
		_find_anchor(_spot)
	else:
		_is_anchor = not _spot.is_empty() and player.reach_middle().distance_to(_spot.position) < ANCHOR_SEEN and _find_anchor(_spot)
		if not _is_anchor:
			problem = ""
			_spot = _pointer.rock_towards(_in_reach, player.reach_middle())
			if _spot.is_empty():
				return
			# Its end may be close to the ground or an edge again.
			_is_anchor = _find_anchor(_spot)
	if not _starting:
		if not _is_anchor:
			if _spot.normal.y > Player.WALKABLE_Y and not Boulder.of(_spot):
				problem = "too close to the first anchor"
			elif not player.can_hold_nail(_spot):
				problem = "a piton will not hold here"
			elif piton_item and player.pack.count(piton_item) == 0:
				problem = "no pitons left"
		_plan = player.harness.plan(_post.at.origin if _is_anchor else _spot.position, _post.at.basis.z if _is_anchor else _spot.normal, _is_anchor, _from)
		if problem.is_empty():
			problem = player.harness.why_not(_plan, _from)
		_show_ghost_rope()
	_ghost_material.albedo_color = outline_color()
	_marker_material.albedo_color = outline_color()
	if _is_anchor:
		_ghost_post.ledge = _post.ledge
		_ghost_post.global_transform = _post.at
		_ghost_post.show()
	else:
		_ghost_nail.material_override = _marker_material
		_ghost_nail.global_transform = RopeBase.nail_transform(_spot.position, _spot.normal, 0.0)
		_ghost_nail.show()


## The nail or anchor right beside a spot that the line could be joined to. Empty if none.
func _find_joint(hit: Dictionary) -> Dictionary:
	var best := {}
	if hit.is_empty() or player.reach_middle().distance_to(hit.position) > ANCHOR_SEEN:
		return best
	var here := RopeBase.settled(player.harness, _from)
	var taken := [here]
	for next: Array in here[0].next_to(here[1]):
		taken.append([next[0], next[1]])
	var nearest := JOIN_NEAR
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		for i: int in line.own_points():
			var away: float = line.hook_point(i).distance_to(hit.position)
			if away < nearest and not [line, i] in taken:
				nearest = away
				best = {"line": line, "index": i}
	return best


## The outline of joining the line to something that is already there.
func _show_joint() -> void:
	var line: RopeBase = _joint.line
	var index: int = _joint.index
	var at := line.hook_point(index)
	_spot = {"position": at, "normal": line.normal_at(line.offset_of(index))}
	if line.is_anchor(index):
		_post = line.post_of(index)
		_plan = player.harness.plan(_post.at.origin, _post.at.basis.z, true, _from)
	else:
		_plan = player.harness.plan(at, line.nails[index - 1].normal, false, _from)
	problem = "too far" if player.reach_middle().distance_to(at) > ANCHOR_REACH else player.harness.why_not(_plan, _from, true)
	_ghost_material.albedo_color = outline_color()
	_marker_material.albedo_color = outline_color()
	_show_ghost_rope()
	if line.is_anchor(index):
		_ghost_post.ledge = _post.ledge
		_ghost_post.global_transform = _post.at
		_ghost_post.show()
	else:
		_ghost_nail.material_override = _marker_material
		_ghost_nail.global_transform = RopeBase.nail_transform(at, line.nails[index - 1].normal, 1.0)
		_ghost_nail.show()


func _show_ghost_rope() -> void:
	var line := PackedVector3Array([player.harness.point_at(player.harness.offset_of(_from))])
	line.append_array(_plan.points)
	_ghost_rope.global_transform = Transform3D.IDENTITY
	_ghost_rope.mesh = RopeMesh.tube(line, player.harness.rope_radius, 5)
	_ghost_rope.show()


## On a wall close to the ground, or near the edge of a ledge, there goes an anchor. True if
## so, with its place in `_post`, and `problem` if it cannot be there. The first one of a
## line has nothing else to be, so its outline is always there.
func _find_anchor(hit: Dictionary) -> bool:
	if not _starting and Boulder.of(hit):
		return false
	if not _starting and not player.harness.can_end_at(hit.position, _from, LOW_EXIT):
		return false
	_post = _anchor_on_wall(hit) if hit.normal.y < Player.WALKABLE_Y else _anchor_near(hit.position)
	if not _starting and not (_post.get("ledge", false) and _post.at.origin.y > player.harness.root().global_position.y) \
			and not player.harness.can_end_at(hit.position, _from):
		return false
	if _post.is_empty():
		if not _starting and hit.normal.y < Player.WALKABLE_Y:
			return false
		var out := _level(hit.normal) if hit.normal.y < Player.WALKABLE_Y else Vector3.ZERO
		if out == Vector3.ZERO:
			out = _level(player.global_position - hit.position)
		_post = AnchorPost.place_at(hit.position + hit.normal * AnchorPost.FROM_ROCK, Vector3.BACK if out == Vector3.ZERO else out, false)
		problem = "too far" if _is_too_far(hit) else "it needs a wall by the ground, or an edge"
		return true
	# Out of reach there, a nail on the way is what he needs.
	if not _starting and hit.normal.y < Player.WALKABLE_Y and _in_reach(hit) \
			and player.nail_position().distance_to(_post.at.origin) > player.harness.longest_span:
		return false
	if _is_too_far(hit):
		problem = "too far"
	elif player.beside(_post) == Vector3.INF:
		problem = "no room to stand"
	elif player.wall_at(_post).is_empty():
		problem = "no wall to climb here"
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		for i: int in [0, line.nails.size()]:
			if problem.is_empty() and line.is_anchor(i) and line.hook_point(i).distance_to(_post.at.origin) < 1.2:
				problem = "too close to another anchor"
	return true


func _is_too_far(hit: Dictionary) -> bool:
	return not _in_reach(hit) and player.reach_middle().distance_to(_post.at.origin) > ANCHOR_REACH


## Pointing at a wall: a plate if the ground is right below, a clamp if its edge is right
## above. Empty if neither is.
func _anchor_on_wall(hit: Dictionary) -> Dictionary:
	var out := _level(hit.normal)
	for clear: float in [0.55, 0.3]:
		var ground := player.probe(hit.position + out * clear + Vector3.UP * 0.2, Vector3.DOWN * ((3.2 if _starting else ANCHOR_BELOW) + 0.2))
		if _is_ground(ground):
			return _plate_above(ground.position, out)
	for clear: float in [0.3, 0.7, 1.1]: # Further out where the rock hangs over.
		var beside: Vector3 = hit.position + out * clear
		if not player.probe(hit.position + out * 0.05, out * clear).is_empty() or not player.probe(beside, Vector3.UP * (BELOW_EDGE + 0.4)).is_empty():
			continue
		for inward: float in [0.4, 0.8, 1.2]:
			var over := beside + Vector3.UP * (BELOW_EDGE + 0.4)
			if not player.probe(over, -out * (inward + clear)).is_empty():
				break
			var top := player.probe(over - out * (inward + clear), Vector3.DOWN * (BELOW_EDGE + 0.6))
			if _is_ground(top):
				return _clamp_on(top.position, out)
	return {}


## Pointing at the ground: on the wall or the edge beside it, whichever is closer.
func _anchor_near(ground: Vector3) -> Dictionary:
	var wall := _wall_beside(ground)
	var edge := _edge_beside(ground)
	if not edge.is_empty() and (wall.is_empty() or edge.distance < ground.distance_to(wall.position)):
		return _clamp_on(ground, _level(edge.normal))
	return {} if wall.is_empty() else _plate_above(ground, _level(wall.normal))


func _is_ground(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.normal.y >= Player.WALKABLE_Y and not Boulder.of(hit) and not hit.collider is AnimatableBody3D and not hit.collider is Cargo


## A plate on the wall behind a spot on the ground, always at the same height.
func _plate_above(ground: Vector3, out: Vector3) -> Dictionary:
	var hit := player.probe(ground + out * 0.3 + Vector3.UP * AnchorPost.HEIGHT, -out * 2.4)
	if hit.is_empty() or hit.normal.y >= Player.WALKABLE_Y:
		return {}
	var below := player.probe(hit.position + out * 0.5, Vector3.DOWN * (AnchorPost.HEIGHT + 0.6))
	if not _is_ground(below):
		return {}
	hit = player.probe(Vector3(hit.position.x, below.position.y + AnchorPost.HEIGHT, hit.position.z) + out * 0.6, -out * 1.4)
	return {} if hit.is_empty() else AnchorPost.place_at(hit.position + out * AnchorPost.FROM_ROCK, out, false)


## A clamp on the edge that lies `out` from a spot on top of a ledge.
func _clamp_on(top: Vector3, out: Vector3) -> Dictionary:
	var lip := -INF # As far out as the rock comes near the edge.
	for down: float in [0.06, 0.2, 0.36]:
		var hit := player.probe(top + out * (EDGE_REACH + 1.0) + Vector3.DOWN * down, -out * (EDGE_REACH + 1.6))
		if not hit.is_empty():
			lip = maxf(lip, (hit.position - top).dot(out))
	if lip == -INF:
		return {}
	var ground := player.probe(top + out * (lip - 0.3) + Vector3.UP * 0.6, Vector3.DOWN * 1.2)
	if not _is_ground(ground):
		return {}
	var ring := top + out * (lip + AnchorPost.FROM_ROCK * 0.6)
	ring.y = ground.position.y - AnchorPost.BELOW_EDGE
	return AnchorPost.place_at(ring, out, true)


## The closest edge around a spot on the ground with a wall to climb below it: which way
## the wall faces and how far it is. Empty if there is none.
func _edge_beside(ground: Vector3) -> Dictionary:
	var best := {}
	for i in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
		var over := ground + way * (EDGE_REACH + 0.5)
		if not player.probe(ground + Vector3.UP * 0.6, over - ground).is_empty() \
				or not player.probe(over + Vector3.UP * 0.6, Vector3.DOWN * 2.4).is_empty():
			continue
		var wall := player.probe(over + Vector3.DOWN * 1.3, -way * (EDGE_REACH + 1.5))
		if not player.can_climb(wall) or way.dot(_level(wall.normal)) < 0.6:
			continue
		var distance: float = ((wall.position - ground) * Vector3(1, 0, 1)).length()
		if best.is_empty() or distance < best.distance:
			best = {"normal": wall.normal, "distance": distance}
	return best


## The closest wall around a spot on the ground, at the height of the ring.
func _wall_beside(ground: Vector3) -> Dictionary:
	var best := {}
	var nearest := INF
	for i in 12:
		var hit := player.probe(ground + Vector3.UP * AnchorPost.HEIGHT, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * EDGE_REACH)
		if not hit.is_empty() and absf(hit.normal.y) < Player.WALKABLE_Y:
			var distance: float = ground.distance_to(hit.position)
			if distance < nearest:
				nearest = distance
				best = hit
	return best


func _level(v: Vector3) -> Vector3:
	return (v * Vector3(1, 0, 1)).normalized()


## The marker starts just above the dwarf on a wall, and in front of him on the ground.
func _start_pointing() -> void:
	var first := player.rock_in_reach(Vector2(0.0, marker_start if player.state == Player.State.CLIMB else 0.0))
	_pointer.put_on(player.reach_middle() if first.is_empty() else first.position)


func _in_reach(hit: Dictionary) -> bool:
	return not hit.is_empty() and player.reach_middle().distance_to(hit.position) <= marker_reach


## Whether the mouse moves an outline over the screen. The view stands still meanwhile.
func is_pointing() -> bool:
	return step == Step.AIMING or zip_tool.pointing


## Called by the camera with how far the mouse moved, in pixels, x to the right and y
## down.
func move_marker(motion: Vector2) -> void:
	if step == Step.AIMING:
		_pointer.move(motion * pointer_speed)
	elif zip_tool.pointing:
		zip_tool.move_marker(motion * pointer_speed)


func has_outline() -> bool:
	return step == Step.AIMING and (_ghost_nail.visible or _ghost_post.visible)


func outline_color() -> Color:
	return INVALID if not problem.is_empty() else FINISH if _is_anchor or not _joint.is_empty() else VALID


## A click.
func _use() -> void:
	if Player.free_climbing:
		said.emit("The hammer needs rope climbing (F6)")
	elif hammering:
		_blow(game.press())
	elif step == Step.AIMING:
		_hold()
	elif step == Step.IDLE and player.state in [Player.State.GROUND, Player.State.CLIMB]:
		_complaint = {"at": player.global_position + Vector3.UP * Player.HALF_HEIGHT, "key": &"run", "text": "hold, then point"}
		_complaint_left = COMPLAINT


## Shift goes down: the outline shows, if he is somewhere he can build from.
func _start_aiming() -> void:
	if player.busy or player.hands.are_full() or _wants_to_walk():
		return
	if Player.free_climbing:
		said.emit("The hammer needs rope climbing (F6)")
		return
	if player.harness == null:
		if player.state != Player.State.GROUND:
			return
	elif not player.state in [Player.State.GROUND, Player.State.CLIMB]:
		return
	elif not player.is_on_nail():
		complain(player.harness.hook_point(player.nearest_nail(player.harness)), "lock the harness first", &"grab")
		return
	elif not player.harness.can_build_from(player.locked_nail()):
		complain(player.nail_position(), "the line already splits here")
		return
	_starting = player.harness == null
	_from = 0 if _starting else player.locked_nail()
	_complaint_left = 0.0
	_start_pointing()
	step = Step.AIMING
	# He stands still until the nail is in or put away.
	player.busy = true
	_held_from = player.state
	Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.8)


## Whether there is something to say about what he is building.
func has_hint() -> bool:
	return _complaint_left > 0.0 or (equipped and (step != Step.IDLE or zip_tool.has_hint()))


## Floats over the outline: what a click does there, or why it cannot. See Hint.
func hint() -> Dictionary:
	if _complaint_left > 0.0:
		return _complaint
	if job == Job.ZIPLINE:
		return zip_tool.hint()
	if step != Step.AIMING or _spot.is_empty():
		return {}
	if not _joint.is_empty():
		return _say(_joint.line.handle_of(_joint.index), "join the lines here")
	if _is_anchor:
		return _say(AnchorPost.handle_of(_post), "start a line here" if _starting else "exit here")
	var left := floori(player.harness.left(_from) - _plan.length)
	return _say(_spot.position, ("piton, %d m of rope left" if player.harness.goes_on_from(_from) else "split the line, %d m of rope left") % left)


func _say(at: Vector3, text: String) -> Dictionary:
	return {"at": at, "key": &"fire", "text": text} if problem.is_empty() else {"at": at, "key": &"", "text": problem}


## Something that cannot be done. The hint tells why.
func _refuse() -> void:
	Effects.play(player.get_parent(), player.global_position, Effects.click(), 0.5, 2.0)


## The same, without the sound of a refusal, for something that is told all the time.
func tell(at: Vector3, text: String, key := &"") -> void:
	_complaint = {"at": at, "key": key, "text": text}
	_complaint_left = 0.3


## Says for a moment, at the thing itself, why it cannot be done.
func complain(at: Vector3, text: String, key := &"") -> void:
	_complaint = {"at": at, "key": key, "text": text}
	_complaint_left = COMPLAINT
	_refuse()


## The nail stays put from here on, and the hammering begins. An anchor is done at once.
func _hold() -> void:
	if not problem.is_empty() or _spot.is_empty():
		_refuse()
		return
	if not _joint.is_empty():
		_join()
		return
	if _is_anchor:
		_put_anchor()
		return
	step = Step.HELD
	nail_position = _spot.position
	_nail_normal = _spot.normal
	loose = LooseRock.of(_spot)
	player.turn_towards(nail_position)
	_sunk = 0.0
	_shown_sunk = 0.0
	_ghost_nail.material_override = _iron
	Effects.play(player.get_parent(), nail_position, Effects.click())
	_begin()


func _join() -> void:
	var line := player.harness.line_from(_from)
	var at: Vector3 = _joint.line.hook_point(_joint.index)
	player.turn_towards(at)
	line.join(_joint.line, _joint.index)
	player.lock_to(line, line.nails.size())
	Effects.play(player.get_parent(), at, Effects.twang())
	cancel()


func _put_anchor() -> void:
	var stage := player.get_parent() as Node3D
	player.turn_towards(_post.at.origin)
	if _starting:
		RopeBase.place(stage, _post)
	else:
		var line := player.harness.line_from(_from)
		line.add_anchor(_post)
		player.lock_to(line, line.nails.size())
		Effects.play(stage, _post.at.origin, Effects.twang())
	Effects.play(stage, _post.at.origin, Effects.clang(), 0.6, 3.0)
	Effects.burst(stage, _post.at.origin, Vector3.UP, 16, 2.4, 0.05, Color(0.93, 0.95, 1.0), 0.5)
	cancel()


func _begin() -> void:
	step = Step.HAMMERING
	game = HammerGame.of(Options.read("hammering"), self, _tempo())


# --- Hammering -----------------------------------------------------------------------

## Faster for every perfect blow in a row, and in rock that will not wait.
func _tempo() -> float:
	var fast := minf(1.0 + streak * faster_in_a_row, top_tempo)
	return fast * (loose_tempo + loose.instability * 0.2) if loose else fast


## Another way of hammering, to compare them. Works in the middle of a nail too.
func _change_kind() -> void:
	var next: int = (Options.read("hammering") + 1) % HammerGame.KINDS.size()
	Options.write("hammering", next)
	said.emit("Hammering: %s" % HammerGame.TITLES[next])
	if hammering:
		_begin()


func _process(delta: float) -> void:
	_complaint_left -= delta
	_swing = minf(_swing + delta * 5.0, 1.0)
	if not on_wall:
		transform = _rest * Transform3D(Basis(Vector3.RIGHT, -sin(_swing * PI) * 1.5), Vector3.ZERO)
	if hammering:
		_blow(game.tick(delta))
		_shown_sunk = lerpf(_shown_sunk, _sunk, 1.0 - exp(-30.0 * delta))
	if step >= Step.HELD:
		_ghost_nail.global_transform = nail_place()


## 0 at the moment of a blow, 1 when the hammer is up again.
func swing() -> float:
	return _swing


## The nail he holds or hammers in, as deep as it is.
func nail_place() -> Transform3D:
	return RopeBase.nail_transform(nail_position, _nail_normal, _shown_sunk)


## Called by the camera with how far the mouse moved, x to the right and y down, if the
## game steers something.
func steer(motion: Vector2) -> void:
	if hammering:
		game.steer(motion)


## Whether the view has to stand still while he hammers.
func holds_view() -> bool:
	return hammering and (game.steers() or Input.is_action_pressed(&"run"))


func quality_now() -> int:
	return game.quality_now() if hammering else HammerGame.GLANCING


## What came of a click, or of waiting too long. See HammerGame.
func _blow(quality: int) -> void:
	if quality == HammerGame.NOTHING:
		return
	_swing = 0.0
	streak = streak + 1 if quality == HammerGame.PERFECT else 0
	var sinks := game.sinks[quality]
	_sunk += sinks * loose_sinks if loose else sinks
	var stage := player.get_parent() as Node3D
	var ring := pow(2.0, SCALE[mini(streak, SCALE.size()) - 1] / 12.0) if streak else [0.62, 0.9][quality] as float
	Effects.play(stage, nail_position, Effects.clang(), ring)
	if streak >= 3:
		Effects.play(stage, nail_position, Effects.clang(), ring * 1.5, -9.0)
	Effects.burst(stage, nail_position, _nail_normal, [3, 9, 20 + mini(streak, 10) * 3][quality], [2.0, 4.0, 7.0][quality], 0.025,
			Color(1.0, 0.8, 0.4), 0.35)
	struck.emit(quality)
	game.tempo = _tempo()
	if loose:
		loose.take_blow(quality)
		if not hammering:
			return # It came down.
	if _sunk >= 0.99:
		var line := player.harness.line_from(_from)
		line.add_nail(nail_position, _nail_normal)
		if piton_item:
			player.pack.take(piton_item, 1)
		player.lock_to(line, line.nails.size())
		Effects.play(stage, nail_position, Effects.twang())
		_stop()


# --- Taking things down ----------------------------------------------------------------

## Pulls out the nail or anchor he looks at, or else the closest one. Only the loose end of
## a line, and while climbing only if something else holds him.
func _take_down() -> void:
	var line: RopeBase = null
	var least := INF
	var held: RopeBase = null
	for other: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		var last := other.nails.size()
		if last == 0 and (other is Branch or not other.is_own_work() or player.state != Player.State.GROUND):
			continue
		var away := player.global_position.distance_to(other.hook_point(last))
		if away > (TAKE_REACH if last > 0 else player.base_reach):
			continue
		if other.branches.has(last) or other.has_joined(last):
			held = other
			continue
		# Anything he looks at comes before anything he does not.
		var rank := away + (0.0 if player.is_looking_at(other.hook_point(last)) else 100.0)
		if rank < least:
			least = rank
			line = other
	if line == null:
		if held:
			complain(held.hook_point(held.nails.size()), "another line hangs here")
		else:
			_refuse()
		return
	var index := line.nails.size()
	if player.state == Player.State.CLIMB and not player.is_held_without(line, index):
		complain(line.hook_point(index), "nothing else holds you")
		return
	cancel()
	player.lose_hold(line, index)
	if piton_item and index > 0 and line.nails[-1].post == null and line.nails[-1].joint == null:
		player.pack.store(piton_item, 1, most_pitons)
	if index > 0:
		line.remove_last_nail()
	else:
		line.take_away()
	Effects.play(player.get_parent(), player.global_position, Effects.clang(), 0.7)


func cancel() -> void:
	_stop()
	_hide_ghosts()


func _stop() -> void:
	if step != Step.IDLE:
		player.busy = false
	step = Step.IDLE
	game = null
	loose = null
