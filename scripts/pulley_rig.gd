class_name PulleyRig
extends Node3D
## A small winch that he carries with him: a wheel on a bracket, set on any edge. One key
## fetches what lies straight below the wheel, or lets it down there. It takes any Cog.

## From floor to floor.
const ROPE := 8.5
## Metres per second.
const DROP := 16.0
const HAUL := 6.5
const LOWER := 8.0
const SWING := 0.28
const CATCH := 1.8
## The wheel: how far out from the foot, and how high.
const OUT := 1.0
const HIGH := 0.95
const FOOT_IN := 0.35
## With no cog this near, counted along the ground, it does not offer itself.
const NEAR := 14.0
const MASK := 5
const GREEN := Color(0.45, 1.0, 0.45)

var player: Player
var rig: CameraRig
## The cog it is about: on his back, or the one nearest to the wheel.
var cog: Cog
var stands := false
## The cog hangs on the hook.
var held := false
## How far out the wheel is. Set it before the winch enters the tree: a wall that leans
## outward at the foot needs more.
var out_by := OUT
## How far to the side of the plumb line it takes the cog.
var catch_by := CATCH

var _out := Vector3.FORWARD
var _place := {}
var _model := Node3D.new()
var _wheel := Node3D.new()
var _hook := Node3D.new()
var _sling := Node3D.new()
var _line: MeshInstance3D
var _ghost := MeshInstance3D.new()
var _drawn := {}
var _trip: Tween
## Where the hook is, below the wheel.
var _depth := 0.35
var _clicked := 0.0


func _ready() -> void:
	add_to_group(&"pulley_rig")
	add_to_group(&"usable")
	_model.top_level = true
	_model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_model)
	var wood := FacetBuilder.new(1)
	WallBasket._color(wood, HighBasinLand.TIMBER)
	for part in _parts():
		wood.box(Transform3D(Basis(Vector3.RIGHT, part[2]), part[0]), part[1])
	WallBasket._show(wood, _model)
	var wheel := FacetBuilder.new(2)
	WallBasket._color(wheel, Color(0.92, 0.55, 0.18))
	for i in 4:
		wheel.box(Transform3D(Basis(Vector3.RIGHT, PI * i / 4.0), Vector3.ZERO), Vector3(0.16, 0.6, 0.25))
	WallBasket._show(wheel, _wheel)
	_model.add_child(_wheel)
	_wheel.position = Vector3(0, HIGH, -out_by)
	_hook.top_level = true
	_hook.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_model.add_child(_hook)
	var iron := FacetBuilder.new(4)
	WallBasket._color(iron, WallClimb.RED)
	iron.box(Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3.ZERO), Vector3(0.2, 0.2, 0.1))
	WallBasket._show(iron, _hook)
	# The sling round the cog.
	var ropes := FacetBuilder.new(3)
	WallBasket._color(ropes, Color(0.80, 0.68, 0.45))
	for i in 4:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0) * 0.6 + Vector3.DOWN * 1.05
		ropes.box(Transform3D(Basis.looking_at(way), way / 2.0), Vector3(0.05, 0.05, way.length()))
	_sling.name = "Sling"
	_hook.add_child(_sling)
	WallBasket._show(ropes, _sling)
	_line = Drawbridge.link(_model)
	_line.material_override = BasinPaint.plain(Color(0.80, 0.68, 0.45))
	_line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_line.set_meta(&"no_look", true)
	_model.hide()
	var chalk := RopeMesh.material(Color.WHITE, true)
	chalk.vertex_color_use_as_albedo = true
	chalk.no_depth_test = true
	_ghost.material_override = chalk
	_ghost.top_level = true
	_ghost.set_meta(&"no_look", true)
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ghost)


## The boxes it is made of: middle, size, and turn about X.
func _parts() -> Array[Array]:
	return [
		[Vector3(0, 0.06, 0.05), Vector3(0.5, 0.12, 0.7), 0.0],
		[Vector3(0, 0.5, 0.0), Vector3(0.14, 0.9, 0.14), 0.0],
		[Vector3(0, 0.95, 0.08 - out_by / 2.0), Vector3(0.12, 0.12, out_by + 0.1), 0.0],
		[Vector3(0, 0.62, -0.3), Vector3(0.09, 0.09, 0.8), 0.75],
	]


func foot() -> Vector3:
	return _model.global_position


func is_working() -> bool:
	return _trip != null and _trip.is_running()


# --- Setting it up and packing it up --------------------------------------------------------

## The edge in front of him, or empty: where it would stand ("at") and which way is "out".
func _edge() -> Dictionary:
	if stands or player.state != Player.State.GROUND or player.busy:
		return {}
	var feet := player.global_position + Vector3.DOWN * Player.HALF_HEIGHT
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw)
	for i in range(1, 10):
		var over := feet + ahead * (0.25 * i)
		if not _ray(player.global_position, over + Vector3.UP * Player.HALF_HEIGHT, 1).is_empty():
			return {}
		if not _ray(over + Vector3.UP * 0.6, over + Vector3.DOWN * 1.6).is_empty():
			continue
		var low := over + Vector3.DOWN * 0.35
		var face := _ray(low, low - ahead * 1.2, 1)
		if face.is_empty() or absf(face.normal.y) > 0.6:
			return {}
		var out: Vector3 = (face.normal * Vector3(1, 0, 1)).normalized()
		var at: Vector3 = face.position - out * FOOT_IN
		var ground := _ray(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.8)
		return {} if ground.is_empty() else {"at": ground.position, "out": out}
	return {}


func can_pack() -> bool:
	return is_beside() and player.back_load == null


func is_beside() -> bool:
	var to := foot() - player.global_position
	return stands and not is_working() and player.state == Player.State.GROUND \
			and absf(to.y) < 1.8 and (to * Vector3(1, 0, 1)).length() < player.hands.reach


func set_up(place: Dictionary) -> void:
	_out = place.out
	_model.global_transform = Transform3D(Basis.looking_at(_out), place.at)
	_model.show()
	_model.scale = Vector3.ONE * 0.6
	create_tween().tween_property(_model, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stands = true
	_depth = 0.35
	Effects.play(get_parent(), foot(), Effects.bonk(), 1.1, -2.0)


## Where it stands, for a save, or empty.
func place() -> Dictionary:
	return _here() if stands else {}


func pack_up() -> void:
	remove()
	Effects.play(get_parent(), player.global_position, Effects.bonk(), 1.5, -4.0)


func remove() -> void:
	if is_working():
		_trip.kill()
		player.busy = false
	_let_go()
	cog = null
	_place = {}
	stands = false
	_model.hide()


# --- As a thing to use ------------------------------------------------------------------------

func offer(hands: Hands) -> String:
	if hands.are_full():
		return ""
	if not is_instance_valid(cog):
		return "Q: pack up" if stands and is_beside() else ""
	if stands:
		if not is_beside():
			return ""
		if _is_below():
			return "E: haul up the cog   Q: pack up"
		if _is_at_hand():
			return "E: let the cog down" if _depth_below() <= ROPE else "The rope is too short to let it down here.  Q: pack up"
		return _why_not() + "  Q: pack up"
	if _place.is_empty():
		return ""
	return "E: set the winch here" + ("" if _is_below(_place) or _is_at_hand(_place) else ".  " + _why_not(_place))


func use(_hands: Hands) -> void:
	if not stands:
		if not _place.is_empty():
			set_up(_place)
	elif not is_instance_valid(cog) or not is_beside():
		pass
	elif _is_below():
		_fetch()
	elif _is_at_hand() and _depth_below() <= ROPE:
		_let_down()


func spot() -> Vector3:
	return foot() if stands else Vector3.INF


# --- What it can reach ----------------------------------------------------------------------------

func _pick(place: Dictionary) -> Cog:
	if player.back_load is Cog:
		return player.back_load
	var best: Cog = null
	var least := NEAR
	for thing in get_tree().get_nodes_in_group(&"usable"):
		if not thing is Cog or not thing.is_lying() or thing.global_position.y > place.at.y + 1.0:
			continue
		var away: float = ((thing.global_position - place.at - place.out * out_by) * Vector3(1, 0, 1)).length()
		if away < least:
			least = away
			best = thing
	return best


func _here() -> Dictionary:
	return {"at": foot(), "out": _out}


## The middle of the wheel.
func _hub(place: Dictionary) -> Vector3:
	return place.at + Vector3.UP * HIGH + place.out * out_by


## How far down the ground is straight below the wheel, counted from the ledge.
func _depth_below(place := _here()) -> float:
	var hub := _hub(place)
	var hit := _ray(hub, hub + Vector3.DOWN * 60.0)
	return INF if hit.is_empty() else hub.y - HIGH - hit.position.y


func _is_below(place := _here()) -> bool:
	var to: Vector3 = cog.global_position - place.at
	return _is_under(place) and -to.y <= ROPE + 0.2


func _is_under(place: Dictionary) -> bool:
	var hub := _hub(place)
	var to := cog.global_position - hub
	return cog.is_lying() and to.y < -HIGH - 1.0 and (to * Vector3(1, 0, 1)).length() < catch_by \
			and absf(cog.global_position.y - Cog.LYING - (hub.y - HIGH - _depth_below(place))) < 0.4


## On his back, or beside the winch.
func _is_at_hand(place := _here()) -> bool:
	if player.back_load == cog:
		return true
	var to: Vector3 = cog.global_position - place.at
	return cog.is_lying() and absf(to.y) < 0.8 and to.length() < 2.6


func _why_not(place := _here()) -> String:
	return "The rope is too short to reach the cog" if _is_under(place) else "The cog is not below it"


# --- Up and down ------------------------------------------------------------------------------------

func _start() -> void:
	player.busy = true
	player.show_tool(false)
	_trip = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _done() -> void:
	_let_go()
	cog.global_basis = Basis.IDENTITY
	_depth = 0.35
	player.busy = false
	player.show_tool(true)
	Effects.play(get_parent(), cog.global_position, Effects.bonk(), 0.8, -2.0)


func _fetch() -> void:
	_start()
	var hub := _hub(_here())
	var from := cog.global_position
	var deep := hub.y - from.y - 1.1
	var top := hub + Vector3.DOWN * 1.45
	_trip.tween_property(self, "_depth", deep, deep / DROP)
	_trip.tween_callback(_take)
	_trip.tween_method(_haul.bind(from, top), 0.0, 1.0, (top.y - from.y) / HAUL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_trip.tween_method(_swing.bind(top, _room()), 0.0, 1.0, SWING)
	_trip.tween_callback(_done)


func _let_down() -> void:
	_start()
	var hub := _hub(_here())
	if player.back_load == cog:
		cog.put_down(_room())
	var from := cog.global_position
	var top := hub + Vector3.DOWN * 1.45
	var down := Vector3(hub.x, foot().y - _depth_below() + Cog.LYING, hub.z)
	_take()
	_trip.tween_method(_swing.bind(from, top), 0.0, 1.0, SWING)
	_trip.tween_method(_haul.bind(top, down), 0.0, 1.0, (top.y - down.y) / LOWER)
	_trip.tween_callback(_done)


func _take() -> void:
	held = true
	cog.set_physics_process(false)
	Effects.play(get_parent(), cog.global_position, Effects.clang(), 1.4, -4.0)


func _let_go() -> void:
	held = false
	if is_instance_valid(cog):
		cog.set_physics_process(true)


## Straight up or down. A cog that lay to the side comes in under the wheel first.
func _haul(share: float, from: Vector3, to: Vector3) -> void:
	var side := from.lerp(to, minf(share * 4.0, 1.0))
	_move(Vector3(side.x, lerpf(from.y, to.y, share), side.z))


## In a small arc over the edge.
func _swing(share: float, from: Vector3, to: Vector3) -> void:
	_move(from.lerp(to, share) + Vector3.UP * sin(share * PI) * 0.75)


func _move(to: Vector3) -> void:
	cog.global_position = to


## Where the cog goes on the ledge: beside the winch, not on him.
func _room() -> Vector3:
	var side := _out.cross(Vector3.UP)
	for way: Vector2 in [Vector2(1.15, 0.6), Vector2(-1.15, 0.6), Vector2(0, 1.5), Vector2(1.3, 1.6), Vector2(-1.3, 1.6)]:
		var at := foot() + side * way.x - _out * way.y
		var him := (player.global_position - at) * Vector3(1, 0, 1)
		var floor_ := _ray(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.5)
		if him.length() > 0.9 and not floor_.is_empty() and _ray(foot() + Vector3.UP * 0.5, at + Vector3.UP * 0.5).is_empty():
			return floor_.position + Vector3.UP * Cog.LYING
	return foot() - _out * 0.7 + Vector3.UP * Cog.LYING


func _ray(from: Vector3, to: Vector3, mask := MASK) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


func _physics_process(_delta: float) -> void:
	if not is_working():
		cog = _pick(_here() if stands else {"at": player.global_position, "out": Vector3.ZERO})
	if cog == null:
		_place = {}
		_ghost.hide()
		return
	_place = _edge()
	var prompt := player.hands.prompt
	_ghost.visible = not _place.is_empty() and prompt.contains("set the winch")
	if _ghost.visible:
		_draw_ghost()
	if is_working():
		player.hands.prompt = ""


# --- What it looks like -------------------------------------------------------------------------

## The winch in green outlines, its plumb line, and a ring on the ground: what lies in it
## can be hauled up. The part that the rope cannot reach is red.
func _draw_ghost() -> void:
	if _drawn.has("at") and _drawn.at.distance_to(_place.at) < 0.02 and _drawn.out.distance_to(_place.out) < 0.02:
		return
	_drawn = _place
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stand := Transform3D(Basis.looking_at(_place.out), _place.at)
	for part in _parts():
		_outline(tool, stand * Transform3D(Basis(Vector3.RIGHT, part[2]), part[0]), part[1])
	var hub := _hub(_place)
	var side: Vector3 = _place.out
	for i in 12:
		_bar(tool, hub + side.rotated(stand.basis.x, TAU * i / 12.0) * 0.3, hub + side.rotated(stand.basis.x, TAU * (i + 1) / 12.0) * 0.3, GREEN, 0.02)
	var deep := _depth_below(_place)
	var end := hub + Vector3.DOWN * (HIGH + minf(deep, ROPE))
	var color := GREEN if deep <= ROPE else Color(1.0, 0.35, 0.25)
	var long := hub.y - end.y
	for i in int(long / 0.6):
		_bar(tool, hub + Vector3.DOWN * (0.6 * i + 0.3), hub + Vector3.DOWN * (0.6 * i + 0.6), color, 0.025)
	var ring := catch_by if deep <= ROPE else 0.3
	for i in 24:
		_bar(tool, end + Vector3(ring, 0.06, 0).rotated(Vector3.UP, TAU * i / 24.0), end + Vector3(ring, 0.06, 0).rotated(Vector3.UP, TAU * (i + 1) / 24.0), color, 0.04)
	_ghost.mesh = tool.commit()


func _outline(tool: SurfaceTool, at: Transform3D, size: Vector3) -> void:
	for axis in 3:
		for a: float in [-0.5, 0.5]:
			for b: float in [-0.5, 0.5]:
				var from := Vector3.ZERO
				from[axis] = -0.5
				from[(axis + 1) % 3] = a
				from[(axis + 2) % 3] = b
				var to := from
				to[axis] = 0.5
				_bar(tool, at * (from * size), at * (to * size), GREEN, 0.015)


func _bar(tool: SurfaceTool, a: Vector3, b: Vector3, color: Color, thick: float) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized() * thick
	var up := side.cross(along)
	tool.set_color(color)
	for wide: Vector3 in [side, up]:
		for v: Vector3 in [a - wide, a + wide, b + wide, a - wide, b + wide, b - wide, a - wide, b + wide, a + wide, a - wide, b - wide, b + wide]:
			tool.add_vertex(v)


func _process(delta: float) -> void:
	if not stands:
		return
	_sling.visible = held
	var hub := _hub(_here())
	var before := _hook.global_position.y
	_hook.global_position = cog.global_position + Vector3.UP * 1.1 if held else hub + Vector3.DOWN * _depth
	Drawbridge.stretch(_line, hub, _hook.global_position)
	var moved := _hook.global_position.y - before
	if is_working():
		_wheel.rotation.x += moved * 3.0
		_clicked += absf(moved)
		if _clicked > 0.8:
			_clicked = 0.0
			Effects.play(get_parent(), hub, Effects.click(), 1.0 + 0.4 * _wheel.rotation.x - floorf(0.4 * _wheel.rotation.x), -10.0)
