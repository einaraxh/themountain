@tool
class_name MapPlatform
extends CSGPolygon3D
## One layer of the cake: a flat platform with straight walls, seen from above as an outline.
## Select it in the editor and drag the orange points; click a line to add a point, right-click
## one to remove it. The numbers in Polygon are metres on the map, X and Z.
##
## For a new layer, duplicate one (Ctrl+D) and give it an outline, a height and a kind. It is
## seen and stood on at once, without a line of code. Its edges belong to it: walls come by
## themselves, and PlatformMap finds the ledges. A way up is a MapRamp or a MapClimb under it.

enum Kind { GRASS, ROCK, SAND, WATER }

const TOPS: Array[Color] = [Color(0.40, 0.49, 0.29), Color(0.50, 0.49, 0.47), Color(0.76, 0.68, 0.51), Color(0.29, 0.43, 0.49)]
const RAMP := Color(0.60, 0.49, 0.36)
const WALLS: Array[Color] = [Color(0.43, 0.43, 0.44), Color(0.43, 0.43, 0.44), Color(0.62, 0.54, 0.40), Color(0.22, 0.34, 0.40)]

@export var kind := Kind.GRASS:
	set(value):
		kind = value
		_paint()
## The level of its top, in metres above the ground.
@export var top := 0.0:
	set(value):
		top = value
		_fit()
## Where its walls begin. Lower than what it stands on, so that no gap can show.
@export var foot := -4.0:
	set(value):
		foot = value
		_fit()
## Off for water, and for thin patches of colour on another platform.
@export var solid := true

## Exempts only the top grade from walkability checks. Its walls still need clearance.
@export var out_of_bounds_top := false

## Gives way when someone stands on it for a moment, and comes back later. What that looks like is up
## to the game (scripts/layer_loose_slab.gd).
@export var loose := false

## For a half layer, 2 m: it is only here to become a wide slope between the layers below and
## above it. MapSlopes makes that slope, and the ropes of these edges have a colour of their own.
@export var to_be_smoothed := false

## How round its bends are: 0 keeps every corner, 1 is one long curve. Below 0 it is as round as
## the map says. Only in a map with a Spacing (PlatformMap).
@export_range(-1.0, 1.0, 0.05) var roundness := -1.0

## Long soft curves in the outline of a high wall that goes on for a long way: metres in or out at most,
## and metres from one to the next. Where it bends already there are fewer, and none by the river, ramps,
## climbs and bridges (map_calm.gd). For curves in its height, see Roll in map_land.gd.
@export_range(0.0, 20.0, 0.5) var sway := 0.0
@export_range(20.0, 200.0, 5.0) var sway_length := 70.0

## The outline as it really is, bent and finely divided. PlatformMap makes it out of Polygon,
## and without a Spacing the two are the same. Everything else goes by this one.
var line := PackedVector2Array()

## What anyone stands on, while playing.
var body: StaticBody3D

## The finished surface, in a map with a Spacing, and what it was made from.
var skin: MeshInstance3D
var skin_key := 0
## Its triangles on the map, the first `plain` corners of them level ground with nothing near.
var faces := PackedVector3Array()
var top_corners := 0
var exterior_corners := 0
var plain := 0
## The colour of each corner, and what else the last stage (MapFinish) has to know: how bright some
## triangles are, and which belong to each climb, by their first corners.
var paints := PackedColorArray()
var tones := {}
var climb_faces := {}

## Where a MapArea has cut it away, on the map.
var open: Array[PackedVector2Array] = []

## What its top follows, where it isn't level (map_rise.gd or map_land.gd under it), or null.
var rise: RefCounted

## Its walls, where they are rock (stage 2).
var rocks: Array[RockWall] = []

var _parts: Array[Node] = []
## Nothing of the platform is outside this. Only to save time.
var _box := Rect2()


func _init() -> void:
	mode = CSGPolygon3D.MODE_DEPTH
	# Lying down: the outline's Y is the map's Z, and its thickness goes up.
	rotation = Vector3(PI / 2.0, 0, 0)


func _ready() -> void:
	_take_rise()
	_fit()
	_paint()
	if line.is_empty():
		line = polygon
	carve()
	if solid and not Engine.is_editor_hint():
		_make_body()


## How high its top is at a place on the map, wherever its outline is.
func level(p: Vector2) -> float:
	return rise.at(p) if rise else top


func _find_rise() -> RefCounted:
	for one in get_children():
		# map_rise.gd or map_land.gd.
		if one.has_method(&"heights") and one.visible:
			return one.heights()
	return null


func _take_rise() -> void:
	rise = _find_rise()
	if rise and not is_equal_approx(top, rise.top):
		top = rise.top


## Whatever about it changes the map.
func state() -> Array:
	var its := _find_rise()
	return its.state() if its else []


## The outline on the map, X and Z.
func outline() -> PackedVector2Array:
	return Transform2D(0.0, _at()) * line


## How far OutlineJag has moved the points of the outline, by where they are on the map now.
var shifts := {}


static func place_key(p: Vector2) -> Vector2i:
	return Vector2i((p * 100.0).round())


## How far a point of the outline has been moved.
static func shift_of(all: Dictionary, p: Vector2) -> Vector2:
	if all.is_empty():
		return Vector2.ZERO
	# It may lie between two keys.
	for off: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var key := place_key(p + off * 0.0005)
		if all.has(key):
			return all[key]
	return Vector2.ZERO


## The outline before that, point for point.
func smooth_outline() -> PackedVector2Array:
	var found := outline()
	for i in found.size():
		found[i] -= shift_of(shifts, found[i])
	return found


## What it covers on the map, ramps included.
func bounds() -> Rect2:
	return Rect2(_box.position + _at(), _box.size)


## Whether it stands in a map with a Spacing.
func is_fine() -> bool:
	return get_parent() is PlatformMap and get_parent().spacing > 0.0


func _at() -> Vector2:
	return Vector2(position.x, position.z)


func ramps() -> Array[MapRamp]:
	var found: Array[MapRamp] = []
	for one in get_children():
		if one is MapRamp and one.visible and one.has_node(^"Lower") and one.has_node(^"Upper"):
			found.append(one)
	return found


func climbs() -> Array[MapClimb]:
	var found: Array[MapClimb] = []
	for one in get_children():
		if one is MapClimb and one.visible:
			found.append(one)
	return found


func half_ledges() -> Array[MapHalfLedge]:
	var found: Array[MapHalfLedge] = []
	for one in get_children():
		if one is MapHalfLedge and one.visible:
			found.append(one)
	return found


## Cuts the ramps out of the rock and puts the skin on the climbs.
func carve() -> void:
	if not Engine.is_editor_hint():
		# A copy of the map (MapPicture) begins again with what was drawn.
		if not has_meta(&"drawn"):
			set_meta(&"drawn", polygon)
		polygon = line
	for old in _parts:
		remove_child(old)
		old.queue_free()
	_parts.clear()
	for ramp in ramps():
		ramp.plan(line, _ground_beside(ramp.lower_place(line)), top, is_fine())
		_add_part(ramp.rock(foot, top), OPERATION_UNION, material)
		_add_part(ramp.air(foot, top), OPERATION_SUBTRACTION, matte(RAMP, WALLS[kind]))
		ramp.update_configuration_warnings()
	_box = Rect2(line[0], Vector2.ZERO)
	for p in line:
		_box = _box.expand(p)
	for ramp in ramps():
		for cut in ramp.cuts:
			_box = _box.expand(cut.outer)
	for climb in climbs():
		climb.build(line, _ground_beside(climb.place()), level(climb.place() + _at()), foot, MapSkin.row_step(top, foot, get_parent().spacing) if is_fine() else 0.0)
		climb.update_configuration_warnings()


func _add_part(mesh: ArrayMesh, does: Operation, paint: Material) -> void:
	if mesh == null:
		return
	var part := CSGMesh3D.new()
	part.mesh = mesh
	part.operation = does
	part.material = paint
	# Not saved with the scene.
	add_child(part, false, INTERNAL_MODE_BACK)
	_parts.append(part)


## The highest of what it stands on, just outside its edge.
func _ground_beside(place: Vector2) -> float:
	var map := get_parent() as PlatformMap
	if map == null:
		return foot
	var walk := OutlineWalk.new(line)
	var s := walk.nearest(place)
	var out := walk.at(s) + walk.outwards(s, 0.1) * 0.3 + _at()
	return maxf(map.surface(out.x, out.y, self), foot)


func _make_body() -> void:
	body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	# A fine one gets the shape of its finished surface.
	if not is_fine():
		shape.shape = bake_collision_shape()
	body.add_child(shape)
	add_child(body, false, INTERNAL_MODE_BACK)


## Puts on a finished surface: what is seen, and what is stood on.
func wear(made: MapSkin, paint: Material, shape: MapShape = null) -> void:
	if skin == null:
		skin = MeshInstance3D.new()
		skin.set_meta(&"no_look", true)
		add_child(skin, false, INTERNAL_MODE_BACK)
	rocks = made.rocks
	var corners := shape.lifted(made.corners, self) if shape else made.corners
	skin.mesh = made.mesh(corners)
	var kept: PackedVector3Array = made.without_climbs(corners)
	skin.material_override = paint
	faces = made.corners
	top_corners = made.top_corners
	exterior_corners = made.exterior_corners
	plain = made.plain
	paints = made.colors
	tones = made.tones
	climb_faces = made.climb_faces
	# It is made in the map's own places.
	skin.transform = transform.affine_inverse()
	if body:
		var hull := ConcavePolygonShape3D.new()
		hull.set_faces(kept)
		(body.get_child(0) as CollisionShape3D).shape = hull
		body.transform = skin.transform
	var all := climbs()
	for n: int in made.climb_faces:
		var its := PackedVector3Array()
		for i: int in made.climb_faces[n]:
			its.append_array(corners.slice(i, i + 3))
		all[n].cover(its, skin.transform)


## Shows the finished surface, or else the plain layer.
func show_skin(shown: bool) -> void:
	shown = shown and skin != null
	if skin:
		skin.visible = shown and not gone
	# Not through `visible`, which would be saved with the map.
	RenderingServer.instance_set_visible(get_instance(), is_visible_in_tree() and not shown and not gone)


## Whether a slope is there instead.
var gone := false:
	set(value):
		gone = value
		if body:
			(body.get_child(0) as CollisionShape3D).disabled = gone
		show_skin(is_fine())


## Dragged up or down in the editor, all of it goes along.
func follow() -> void:
	var by := position.y - foot
	if not is_zero_approx(by):
		top += by
		foot += by


## How high it is at a place on the map, ramps included, or -INF beside it.
func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z) - _at()
	if _box.has_area() and not _box.grow(0.01).has_point(p):
		return -INF
	if is_open(Vector2(x, z)):
		return -INF
	var on_ramp := -INF
	for ramp in ramps():
		on_ramp = maxf(on_ramp, ramp.height_at(p))
	if on_ramp > -INF:
		return on_ramp
	return level(p + _at()) if Geometry2D.is_point_in_polygon(p, line) else -INF


func is_open(p: Vector2) -> bool:
	return not open.is_empty() and open.any(func(piece: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, piece))


## Whether a MapClimb goes up to its edge here.
func can_be_climbed(place: Vector2) -> bool:
	return climbs().any(func(climb: MapClimb) -> bool: return climb.reaches(place - _at()))


## Every line where it may drop off: round what is left of its top, and the outside of ramps.
## The round ones end where they begin.
func edges() -> Array[PackedVector3Array]:
	var tops: Array[PackedVector2Array] = [line]
	for ramp in ramps():
		var left: Array[PackedVector2Array] = []
		for one in tops:
			left.append_array(Geometry2D.clip_polygons(one, ramp.footprint()))
		tops = left
	var found: Array[PackedVector3Array] = []
	for one in tops:
		var line := PackedVector3Array()
		for i in one.size() + 1:
			line.append(_on_map(one[i % one.size()], level(one[i % one.size()] + _at())))
		found.append(line)
	for ramp in ramps():
		var side := PackedVector3Array()
		for cut in ramp.cuts:
			if cut.t >= 0.0:
				side.append(_on_map(cut.outer, cut.height))
		found.append(side)
	return found


func _on_map(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x + position.x, height, p.y + position.z)


func _fit() -> void:
	depth = maxf(top - foot, 0.01)
	position.y = foot


func _paint() -> void:
	material = matte(TOPS[kind], WALLS[kind])


static func matte(tops: Color, walls: Color) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://map_tools/platform.gdshader")
	paint.set_shader_parameter(&"top_color", tops)
	paint.set_shader_parameter(&"wall_color", walls)
	return paint


## Heights he can neither walk up, jump, grab nor take for a wall. Found by PlatformMap.
var unclear := PackedFloat32Array():
	set(value):
		if unclear != value:
			unclear = value
			update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var found := PackedStringArray()
	for height in unclear:
		found.append("An edge is %.2f m high. Below %d m, use exactly %.1f (walk up), %d (jump) or %d (grab)."
				% [height, roundi(MapHeights.LOOKS_LOW), MapHeights.RANGES[0].build, roundi(MapHeights.RANGES[1].build), roundi(MapHeights.RANGES[2].build)])
	return found
