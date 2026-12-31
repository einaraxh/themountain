class_name GoblinYard
extends Node3D
## The goblins' camp in front of the great door. It looks empty. When he is well inside, or
## touches their iron, a horn blows and they crawl out of every hole, more and more of them,
## until he is outside again. They cannot be beaten for now, and are not meant to be.

signal sprung
signal left_alone

## Nearer than this to the heap they show themselves.
const NEAR_HEAP := 6.0
const NEAR_DOOR := 12.0
## At most this many at once, and seconds between two of them, first and later.
const MOST := 16
const FIRST := 6
const PAUSE := Vector2(0.9, 0.35)
## They stop at the mouth of the cleft, and jeer for a while.
const JEER := 4.0
const WAY_OUT: Array[Vector2] = [Vector2(136, -164), Vector2(129, -158), Vector2(120.5, -153.5), Vector2(113, -145), Vector2(106, -136), Vector2(98, -131), Vector2(92.5, -124.5), Vector2(84, -110)]
const PATHS := AABB(Vector3(74, 5, -182), Vector3(94, 14, 82))

var player: Player
## The map, which knows its HOLES and hole().
var land: Node3D
var alarm := false

var _out: Array[Goblin] = []
var _wait := 0.0
var _since := 0.0
var _count := 0
var _outside := 0.0
var _rest := 0.0
var _holes: Array[Transform3D] = []
var _drums := AudioStreamPlayer.new()
var _paths := NavigationRegion3D.new()


func setup(with: Player, on_land: Node3D) -> void:
	player = with
	land = on_land
	for i: int in land.HOLES.size():
		_holes.append(land.hole(i))
	var beat: AudioStreamOggVorbis = preload("res://sounds/basin/music_danger.ogg").duplicate()
	beat.loop = true
	_drums.stream = beat
	_drums.bus = &"Music"
	_drums.volume_db = -60.0
	_drums.pitch_scale = 1.12
	add_child(_drums)
	_find_paths()


func _find_paths() -> void:
	var net := NavigationMesh.new()
	net.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	net.geometry_collision_mask = 5
	net.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	net.geometry_source_group_name = &"walkable"
	net.agent_height = 1.0
	net.agent_radius = 0.5
	net.agent_max_climb = 0.25
	net.cell_size = 0.25
	net.cell_height = 0.125
	net.filter_baking_aabb = PATHS
	_paths.navigation_mesh = net
	add_child(_paths)
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, net.cell_size)
	NavigationServer3D.map_set_cell_height(map, net.cell_height)
	await get_tree().physics_frame
	_paths.bake_navigation_mesh(true)


func is_chasing() -> bool:
	return alarm


func has_him() -> bool:
	return HighActLand.in_yard(player.global_position)


## Along the way to the mouth, round the fences and the spur.
func way_out(from: Vector3) -> Vector3:
	var here := Vector2(from.x, from.z)
	var next := WAY_OUT[0]
	var closest := INF
	for i in WAY_OUT.size() - 1:
		var away := Geometry2D.get_closest_point_to_segment(here, WAY_OUT[i], WAY_OUT[i + 1]).distance_to(here)
		if away < closest:
			closest = away
			next = WAY_OUT[i + 1]
	return Vector3(next.x - here.x, 0.0, next.y - here.y).normalized()


func nearest_hole(from: Vector3) -> Vector3:
	var best := _holes[0].origin
	for one in _holes:
		if one.origin.distance_to(from) < best.distance_to(from):
			best = one.origin
	return best


func spring() -> void:
	if alarm:
		return
	alarm = true
	_since = 0.0
	_outside = 0.0
	_count = 0
	_wait = 1.0
	var horn := BasinSounds._speaker(preload("res://sounds/harbour/horn_2.ogg"), 4.0, 40.0, 300.0)
	horn.pitch_scale = 1.6
	horn.finished.connect(horn.queue_free)
	add_child(horn)
	horn.global_position = HighActLand.DOOR + Vector3.UP * 14.0
	horn.play()
	Effects.play(land, player.global_position, Effects.rumble(), 0.8, 2.0)
	_drums.play()
	sprung.emit()


func calm_down() -> void:
	if alarm:
		alarm = false
		_rest = 6.0
		left_alone.emit()


## At once, when he has been thrown out.
func clear() -> void:
	calm_down()
	for one: Variant in _out:
		if is_instance_valid(one):
			one.queue_free()
	_out.clear()


func _physics_process(delta: float) -> void:
	_drums.volume_db = move_toward(_drums.volume_db, -2.0 if alarm else -60.0, delta * (60.0 if alarm else 14.0))
	if _drums.playing and _drums.volume_db <= -59.0:
		_drums.stop()
	_out = _out.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_queued_for_deletion())
	_rest -= delta
	var here := player.global_position
	if not alarm:
		var close := Spider._flat_between(here, HighActLand.HEAP) < NEAR_HEAP or Spider._flat_between(here, HighActLand.DOOR) < NEAR_DOOR
		if _rest <= 0.0 and has_him() and close and player.state != Player.State.FLY and here.y < 20.0:
			spring()
		return
	_since += delta
	if has_him():
		_outside = 0.0
	else:
		_outside += delta
		if _outside > JEER:
			calm_down()
			return
	_wait -= delta
	if _wait <= 0.0 and _out.size() < MOST and has_him():
		_wait = 0.12 if _count < FIRST else lerpf(PAUSE.x, PAUSE.y, clampf(_since / 20.0, 0.0, 1.0))
		_send_one()


## From the nearest hole that is not between him and the way out, so that there is always
## somewhere to run: they come from behind and from the sides.
func _send_one() -> void:
	var here := player.global_position
	var out := way_out(here)
	var spots := _holes.filter(func(one: Transform3D) -> bool:
		var to := (one.origin - here) * Vector3(1, 0, 1)
		return to.length() > (11.0 if _count < FIRST else 5.0) and to.normalized().dot(out) < 0.45)
	if spots.is_empty():
		spots = _holes.duplicate()
	spots.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.distance_to(here) < b.origin.distance_to(here))
	var hole: Transform3D = spots[_count % mini(4, spots.size())]
	_count += 1
	var one := Goblin.make(hole, player, self)
	land.get_parent().add_child(one)
	_out.append(one)
	Effects.play(land, hole.origin, Effects.crack(), 0.7, 0.0)
	Effects.dust(land, hole.origin, Vector3.UP, 1.0, Color(0.45, 0.38, 0.30))
