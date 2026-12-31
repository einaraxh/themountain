@tool
class_name CaveMap
extends Node3D
## A cave made of tunnels (CaveTunnel) and rooms (CaveRoom), the first stage: one smooth hollow with a
## single skin round it, floors, drops and ledges. Everything follows a moment after something is moved
## in the editor, and nothing that is made here is saved with the scene.

## Everything has been made anew.
signal built

## Seconds without a change before everything is worked out again.
const CALM := 0.3
const ROPE := 0.06
## Metres between the points of every mesh, the same in the whole game: the land maps have it too.
const SIZE := 1.5
const Rubble := preload("res://map_tools/cave_rubble.gd")

## Metres between the points of the skin, the floors and the walls.
@export_range(0.5, 3.0, 0.1) var spacing := SIZE
## How softly tunnels and rooms melt together, in metres. 0 leaves a sharp edge.
@export_range(0.0, 10.0, 0.5) var blend := 4.0
## Build the standalone forecourt and shell around the cave. A terrain bake supplies its own bluff.
@export var build_exterior := true
@export_group("Stone (stage 2)")
## Tiles for everything upright and for everything he walks on. Without them it is plain paint.
@export var wall_tile: Texture2D
@export var floor_tile: Texture2D
@export_group("")

## Whether every triangle has thin lines round it. Not from the start when there are tiles.
var lined := true:
	set(value):
		lined = value
		paint.set_shader_parameter(&"lined", lined)

var paint := MapPlatform.matte(Color.WHITE, Color.WHITE)
var shape: CaveShape
var skin: CaveSkin
var skin_body: StaticBody3D
var floors: Array[CaveFloor] = []
## What can be climbed, and everything else he can stand on or bump into.
var climbs: Array[StaticBody3D] = []
var solids: Array[StaticBody3D] = []
## What he can walk on safely, and what is only the round bottom of the hollow.
var grounds: Array[StaticBody3D] = []
## Ground, wall and bluff outside.
var outside: Node3D
var ropes: Node3D

var _made: Node3D
var _seen := 0
var _wait := 0.0


func _ready() -> void:
	paint.set_shader_parameter(&"painted", true)
	if wall_tile and floor_tile:
		paint.shader = preload("res://map_tools/cave_rock.gdshader")
		paint.set_shader_parameter(&"wall_tile", with_far(wall_tile))
		paint.set_shader_parameter(&"floor_tile", with_far(floor_tile))
		lined = false
	paint.set_shader_parameter(&"lined", lined)
	build()
	_seen = _state().hash()
	set_process(Engine.is_editor_hint())


func _process(delta: float) -> void:
	var now := _state().hash()
	if now != _seen:
		_seen = now
		_wait = CALM
	elif _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			build()


func _state() -> Array:
	var found := [spacing, blend, build_exterior]
	for one in get_children():
		if one is CaveTunnel or one is CaveRoom or one is CaveLedge or one is CaveRock or one is CaveFace:
			found.append([one.visible, one.state()])
	return found


## The tiles have no smaller versions of themselves, which shaders need far away and for their average
## colour.
static func with_far(tile: Texture2D) -> ImageTexture:
	var picture := tile.get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


func _all(kind: Variant) -> Array:
	return get_children().filter(func(one: Node) -> bool: return is_instance_of(one, kind) and one.visible)


func tunnels() -> Array:
	return _all(CaveTunnel).filter(func(one: CaveTunnel) -> bool: return one.curve and one.curve.point_count > 1)


func face() -> CaveFace:
	var found := _all(CaveFace)
	return found[0] if found else null


func build() -> void:
	if _made:
		remove_child(_made)
		_made.queue_free()
	_made = Node3D.new()
	outside = Node3D.new()
	ropes = Node3D.new()
	climbs = []
	solids = []
	grounds = []
	floors = []
	_made.add_child(outside)
	_made.add_child(ropes)
	skin = null
	skin_body = null
	shape = _hollow()
	if not shape.hollows.is_empty():
		skin = CaveSkin.new(shape, spacing)
		skin.make()
		_add_floors()
		skin.settle(_ground_faces(), shape)
		var part := CavePart.new()
		part.corners = skin.corners()
		for light in skin.corner_lights():
			part.colors.append(Color(CavePart.ROCK.r * light, CavePart.ROCK.g * light, CavePart.ROCK.b * light))
		skin_body = _add(part, "Skin", _made)
		for ledge: CaveLedge in _all(CaveLedge):
			_add_ledge(ledge)
		for rock: CaveRock in _all(CaveRock):
			_add_rock(rock)
	if build_exterior and face():
		if face().ground > 0.0:
			grounds.append(_add(face().build_ground(spacing), "Ground", outside))
		_add(face().build_wall(skin.rim if skin else PackedVector3Array(), spacing), "Wall", outside)
		grounds.append(_add(face().build_bluff(spacing), "Bluff", outside))
	add_child(_made, false, INTERNAL_MODE_BACK)
	built.emit()


func _hollow() -> CaveShape:
	var made := CaveShape.new()
	made.blend = maxf(blend, 0.001)
	# Beside climbs and ledges the rock is kept back.
	var calm := PackedVector3Array()
	var calm_far := PackedFloat32Array()
	var exact := PackedVector3Array()
	for tunnel in tunnels():
		for drop: CaveDrop in tunnel.drops():
			var at := drop.top_edge().middle
			exact.append(at)
			var wide: float = tunnel.size_at(tunnel.curve.get_closest_offset(drop.position)).x
			for k in ceili(drop.height / 4.0) + 1:
				calm.append(at + Vector3.UP * (2.0 - minf(k * 4.0, drop.height)))
				calm_far.append(wide * 0.5 + 2.5)
	for ledge: CaveLedge in _ledges():
		exact.append(ledge.on_map().origin)
		calm.append(ledge.on_map().origin + Vector3.UP * 1.5)
		calm_far.append(ledge.width * 0.5)
	for room: CaveRoom in _all(CaveRoom):
		for brink in room.brinks():
			for p in brink._corners():
				exact.append(p)
	for one in tunnels() + _all(CaveRoom):
		if one is CaveRoom:
			one.exact = exact
		made.hollows.append(one.hollow())
		if one.niches > 0.0:
			made.hollows.append(one.niche_hollow())
	for one in made.hollows:
		one.calm = calm
		one.calm_far = calm_far
	var opening := face().opening() if face() else null
	if opening and opening.line().size() > 2:
		made.mouth = opening.line()
		made.funnel = maxf(opening.funnel, 0.1)
		made.into_mouth = face().transform.orthonormalized().affine_inverse()
	return made


func _ledges() -> Array:
	var found := _all(CaveLedge)
	for tunnel in tunnels():
		found += tunnel.ledges()
	return found


## All triangles of the floors that lie so far.
func _ground_faces() -> PackedVector3Array:
	var found := PackedVector3Array()
	for body in grounds:
		for part in body.get_children():
			if part is CollisionShape3D:
				found.append_array((part.shape as ConcavePolygonShape3D).get_faces())
	return found


func _add_floors() -> void:
	var rooms := _all(CaveRoom).filter(func(one: CaveRoom) -> bool: return one.kind == CaveRoom.Kind.FLOOR)
	var doors := {}
	for room: CaveRoom in rooms:
		doors[room] = []
	for tunnel: CaveTunnel in tunnels():
		if not tunnel.floored:
			continue
		var starts: CaveFloor.Edge = null
		if not shape.mouth.is_empty():
			# The tunnel that begins at the wall.
			var first := shape.into_mouth * tunnel.at(0.0)
			if absf(first.z) < 3.0 and shape._from_mouth(Vector2(first.x, first.y)) < 0.0:
				starts = face().edge()
		for drop in tunnel.drops():
			drop.room_floor = INF
			for room: CaveRoom in rooms:
				var at := drop.top_edge().middle
				if at.y > room.low() and room.covers(Vector3(at.x, room.position.y, at.z)):
					drop.room_floor = room.low()
		var laid := CaveFloor.new(tunnel, shape, spacing)
		grounds.append(_add(laid.build(starts, rooms), "%s floor" % tunnel.name, _made))
		for landing in laid.landings:
			grounds.append(_add(landing, "%s landing" % tunnel.name, _made))
		for room: CaveRoom in laid.doors:
			doors[room].append_array(laid.doors[room])
		tunnel.trouble = laid.trouble
		floors.append(laid)
		if tunnel.rubble > 0.0:
			var stones := Rubble.new(shape, tunnel.chance)
			stones.along_tunnel(laid, tunnel.rubble)
			_add_stones(stones, tunnel.name)
		for drop in tunnel.drops():
			var body := _add(drop.build(shape, spacing), String(drop.name), _made)
			if drop.climbable:
				climbs.append(body)
				solids.erase(body)
			var edge := drop.top_edge()
			var close := shape.near(edge.middle, CaveFloor.MOST)
			_rope([edge.middle - edge.side * close.into_rock(edge.middle, -edge.side, 0.0, CaveFloor.MOST),
					edge.middle + edge.side * close.into_rock(edge.middle, edge.side, 0.0, CaveFloor.MOST)],
					MapHeights.CLIMB if drop.climbable else MapHeights.category(drop.deep()))
		for ledge in tunnel.ledges():
			_add_ledge(ledge)
	for room: CaveRoom in rooms:
		for brink in room.brinks():
			brink.lay(shape, spacing)
			_add(brink.build(shape, spacing), "%s %s" % [room.name, brink.name], _made)
			_rope_brink(brink.row)
		grounds.append(_add(CaveFloor.room_floor(room, doors[room], shape, spacing), "%s floor" % room.name, _made))
		if room.rubble > 0.0:
			var stones := Rubble.new(shape, room.chance)
			stones.round_room(room, doors[room], _all(CaveRock))
			_add_stones(stones, room.name)


func _add_stones(stones: Rubble, title: String) -> void:
	if not stones.solid.corners.is_empty():
		_add(stones.solid, "%s rocks" % title, _made)
	if not stones.loose.corners.is_empty():
		_add(stones.loose, "%s stones" % title, _made, false)


## In the colour of how far down it is: to a rock that stands below it, or into the pit.
func _rope_brink(row: PackedVector3Array) -> void:
	var kinds := PackedInt32Array()
	for i in range(1, row.size()):
		var out := (row[i] - row[i - 1]).cross(Vector3.UP).normalized() * 1.5
		var kind := MapHeights.CLIFF
		for rock: CaveRock in _all(CaveRock):
			var deep := row[i].y - rock.position.y
			if deep > 0.3 and not rock.hangs and (rock.covers(row[i] + out) and rock.covers(row[i] - out)):
				kind = mini(kind, MapHeights.category(deep))
		kinds.append(kind)
	var from := 0
	for i in range(1, kinds.size() + 1):
		if i == kinds.size() or kinds[i] != kinds[from]:
			_rope(row.slice(from, i + 1), kinds[from])
			from = i


func _add_rock(rock: CaveRock) -> void:
	var body := _add(rock.build(shape, spacing), String(rock.name), _made)
	if rock.hangs:
		return
	grounds.append(body)
	if rock.roped:
		var line := rock.outline(spacing)
		line.append(line[0])
		_rope(line, MapHeights.CLIFF)


func _add_ledge(ledge: CaveLedge) -> void:
	grounds.append(_add(ledge.build(shape, spacing), String(ledge.name), _made))
	_rope(ledge.brink(spacing), MapHeights.CLIFF)


func _rope(line: PackedVector3Array, kind: int) -> void:
	var color := ShaderMaterial.new()
	color.shader = preload("res://map_tools/rope.gdshader")
	color.set_shader_parameter(&"color", MapHeights.RANGES[kind].get("rope", Color.WHITE))
	color.set_shader_parameter(&"half_width", ROPE)
	ropes.add_child(LedgeRopes.rope(line, color, ROPE))


func _add(part: CavePart, title: String, under: Node3D, solid_too := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title.validate_node_name()
	var seen := MeshInstance3D.new()
	seen.mesh = part.mesh()
	seen.material_override = paint
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seen.set_meta(&"no_look", true)
	body.add_child(seen)
	if solid_too and not part.corners.is_empty():
		var hull := ConcavePolygonShape3D.new()
		hull.set_faces(part.corners)
		var solid := CollisionShape3D.new()
		solid.shape = hull
		body.add_child(solid)
	under.add_child(body)
	solids.append(body)
	return body
