@tool
extends ModelLand
## Puts a map made with map_tools/ into the game: what the dwarf and the model viewer
## (scripts/shore.gd) need to know about it. The map itself is the node Map, a scene in maps/. Other
## maps can stand beside it, and are walked on just the same.

const ROPES_KEY := KEY_K
## Between the layers and the slopes made of them.
const SLOPES_KEY := KEY_J
## The lines round every piece of the surface.
const LINES_KEY := KEY_H

@export_multiline var words := ""

@onready var map: PlatformMap = $Map
@onready var maps: Array[Node] = get_children().filter(func(one: Node) -> bool: return one is PlatformMap)
@onready var ropes: LedgeRopes = $Map/LedgeRopes


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_put_out_suns()
	for each: PlatformMap in maps:
		_prepare(each)
	# The maps keep their own matte colours in every graphics style.
	var parts := find_children("*", "GeometryInstance3D", true, false)
	for one in _marks():
		parts.append_array(one.get_children(true))
	for part in parts:
		part.set_meta(&"no_look", true)
	# The finished land is shown without them. K brings them back.
	for each: PlatformMap in maps:
		if each.is_finished():
			for one: Node3D in _marks_of(each):
				one.hide()


## Maps in layers have painted light, never a sun (the graphics standard in README.md). One that has
## come along with a copied scene is put out here.
func _put_out_suns() -> void:
	for sun: DirectionalLight3D in owner.find_children("*", "DirectionalLight3D", true, false):
		push_warning("%s has a sun. Take the node %s away: maps in layers have painted light only." % [owner.name, sun.name])
		sun.hide()


func _prepare(each: PlatformMap) -> void:
	for one in each.platforms():
		if one.solid:
			one.body.add_to_group(&"no_climb")
			one.body.add_to_group(&"walkable")
		if one.solid and one.loose and one.skin:
			add_child(LayerLooseSlab.new(one))
		for climb in one.climbs():
			climb.add_to_group(&"climbable")
			# On flat layers there is a wall right behind it, and it only looks cracked.
			if climb.loose and each.shape() and climb.body():
				loosen.call_deferred(each, climb)
	# Not in every map.
	if each.slopes():
		each.slopes().body.add_to_group(&"no_climb")
		each.slopes().body.add_to_group(&"walkable")
	for area in each.areas():
		area.body.add_to_group(&"no_climb")
		area.body.add_to_group(&"walkable")
	if each.finish and each.finish.body:
		each.finish.body.add_to_group(&"no_climb")
		each.finish.body.add_to_group(&"walkable")


## Makes a cracked climb give way.
func loosen(each: PlatformMap, climb: MapClimb) -> void:
	var ground := climb_foot(each, climb)
	if each.is_finished():
		_loosen_tiles(each, climb, ground)
	else:
		add_child(LayerLooseRock.new(climb.skin(), ground))


static func climb_foot(each: PlatformMap, climb: MapClimb) -> float:
	var faces := climb.skin().global_transform * climb.skin().mesh.get_faces()
	var ground := INF
	for i in range(0, faces.size(), 3):
		var out := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		out.y = 0.0
		var p := faces[i] + out.normalized() * 2.0 - each.global_position
		ground = minf(ground, each.ground(p.x, p.z) + each.global_position.y)
	return ground


## With textures it is the loose rock of the tileset.
func _loosen_tiles(each: PlatformMap, climb: MapClimb, ground: float) -> void:
	if not each.finish.is_shaded:
		await each.finish.shaded
	var rock := TileLooseRock.new()
	rock.wall = each.finish.faces_of(climb, ground)
	var middle := Vector3.ZERO
	var out := Vector3.ZERO
	for i in rock.wall._verts.size():
		middle += rock.wall._verts[i] / rock.wall._verts.size()
		out += rock.wall._normals[i]
	out = Vector3(out.x, 0.0, out.z).normalized()
	rock.wall._mesh = climb.skin()
	add_child(rock)
	rock.global_transform = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), middle)
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for p in rock.wall._verts:
		box = box.expand(rock.to_local(p))
	rock.size = Vector2(box.size.x, box.size.y)
	rock.fall_apart()
	for stone in rock.find_children("*", "GeometryInstance3D", true, false):
		stone.layers = PlatformMap.PAINTED_LAYER
		stone.set_meta(&"no_look", true)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.physical_keycode == ROPES_KEY:
		var shown := not ropes.visible
		for one: Node3D in _marks():
			one.visible = shown
		return
	for each: PlatformMap in maps:
		if event.physical_keycode == SLOPES_KEY and each.slopes():
			each.slopes().smoothed = not each.slopes().smoothed
		elif event.physical_keycode == LINES_KEY:
			each.lined = not each.lined


## The ropes on ledges and bases, and the red patches. Not every map has all of them.
func _marks() -> Array[Node]:
	var found: Array[Node] = []
	for each in maps:
		found.append_array(_marks_of(each))
	return found


func _marks_of(each: Node) -> Array[Node]:
	return each.get_children().filter(func(one: Node) -> bool: return one is LedgeRopes or one is BaseRopes or one is RuleMarks)


func surface(x: float, z: float) -> float:
	var best := -INF
	for each: PlatformMap in maps:
		best = maxf(best, each.ground(x - each.position.x, z - each.position.z) + each.position.y)
	return best


## Every marker under Names in the map, with the height of the ground where it stands. The names of
## Titles stand here as they are, higher up.
func places() -> Dictionary:
	var found := {}
	for mark: Node3D in map.get_node(^"Names").get_children():
		var at := map.position + mark.position
		var height := surface(at.x, at.z)
		found["%s, %d m" % [mark.name, roundi(height)]] = Vector3(at.x, height + 5.0, at.z)
	for mark: Node3D in get_node(^"Titles").get_children() if has_node(^"Titles") else []:
		found[String(mark.name)] = mark.position
	return found


func about() -> String:
	return words
