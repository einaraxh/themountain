@tool
class_name MapArea
extends CSGPolygon3D
## An area of the map that is filled with soft ground. Draw its outline like that of a platform, by
## dragging the orange points, and put a MapSeam under it for every line that the ground has to
## meet. It cuts the area out of the platforms there and fills it. From above, all of it is covered.
##
## Along its outline:
## - where a seam is drawn, it meets the seam. One on the edge of a platform is where the area ends.
## - where the ground simply goes on outside, it meets that ground. No seam is needed.
## - where a platform higher than Highest stands, it goes on into the rock. So draw the area well
##   in under the walls beside it.
##
## Only in a map with a Spacing (PlatformMap).

const STEEPEST := 33.0
const CORNERS: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2.ZERO]
## A drawn seam this close to the outline is on it, in spacings.
const ON_IT := 0.6

@export var kind := MapPlatform.Kind.GRASS
## Platforms up to this height are cut away inside the area. Higher ones are walls and rocks, and
## stay. Below 0 it is as high as the highest seam, or as the lowest ground along the outline if
## that is higher.
@export var highest := -1.0
@export_range(0.0, 1.0, 0.05) var roundness := 1.0
## The first stage of the map it is there in (PlatformMap). With 2 the layers stay flat in stage 1, and
## the ground is only made when they become land: a beach that slopes out into the sea, for instance.
@export_range(1, 3) var from_stage := 1

## The ground that was made, with the reason if there is none.
var made: MapFill
## Every platform that is cut.
var cut: Array[MapPlatform] = []
var body: StaticBody3D
## The height of its highest seam, or of the ground it meets.
var highest_seam := 0.0

var _land := MeshInstance3D.new()
var _shape := CollisionShape3D.new()
var _notes := PackedStringArray()


func _init() -> void:
	mode = CSGPolygon3D.MODE_DEPTH
	depth = 0.05
	rotation = Vector3(PI / 2.0, 0, 0)


func _ready() -> void:
	# Only drawn to be dragged.
	if not Engine.is_editor_hint():
		RenderingServer.instance_set_visible(get_instance(), false)
	else:
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(1.0, 0.75, 0.3, 0.15)
		material = glass
	_land.set_meta(&"no_look", true)
	add_child(_land, false, INTERNAL_MODE_BACK)
	if not Engine.is_editor_hint():
		body = StaticBody3D.new()
		body.add_child(_shape)
		add_child(body, false, INTERNAL_MODE_BACK)


func seams() -> Array[MapSeam]:
	var found: Array[MapSeam] = []
	for one in get_children():
		if one is MapSeam and one.visible:
			found.append(one)
	return found


## All that it depends on besides the platforms.
func state() -> Array:
	var now := [polygon, position, highest, roundness, kind, visible]
	for one in seams():
		now.append([one.transform, one.on_edges, one.curve.get_baked_points() if one.curve else null])
	return now


## Works out the ground. `ground` is what is there without any area.
func build(map: PlatformMap, ground: MapGround) -> void:
	made = MapFill.new()
	cut.clear()
	_notes.clear()
	var at := Transform2D(0.0, Vector2(position.x, position.z))
	var line := OutlineCurve.fine(at * polygon, roundness, map.spacing, PackedInt32Array())
	if Geometry2D.is_polygon_clockwise(line):
		line.reverse()
	var lines: Array[PackedVector3Array] = []
	var edges: Array[PackedVector3Array] = []
	var owners: Array[MapPlatform] = []
	var top := highest
	for one in seams():
		var its := one.line(map)
		if its.is_empty():
			continue
		if one.platform:
			edges.append(its)
			if not owners.has(one.platform):
				owners.append(one.platform)
		else:
			lines.append(its)
		if highest < 0.0:
			for p in its:
				top = maxf(top, p.y)
	if highest < 0.0:
		var lowest := INF
		for p in line:
			var its := ground.height(p)
			if its > -INF:
				lowest = minf(lowest, its)
		if lowest < INF:
			top = maxf(top, lowest)
	# It ends at the edges of the platforms that a seam lies on.
	var region := line
	for one in owners:
		var left := MapFill._largest(Geometry2D.clip_polygons(region, one.outline()))
		if left.is_empty():
			made.trouble = "it lies inside %s" % one.name
			break
		region = MapSkin._with_points(MapFill._tidy(left, true), region + one.outline())
	if made.trouble.is_empty():
		for one in map.platforms():
			if one.solid and not owners.has(one) and one.top <= top + 0.05 and not Geometry2D.intersect_polygons(one.outline(), region).is_empty():
				cut.append(one)
				if one.ramps().any(func(ramp: MapRamp) -> bool: return not Geometry2D.intersect_polygons(at * Transform2D(0.0, one._at() - at.origin) * ramp.footprint(), region).is_empty()):
					_notes.append("A ramp of %s is in the way: keep the area off it." % one.name)
		_order(map, region, top, lines, edges, owners)
	_lay()
	update_configuration_warnings()


## Finds out what is along the outline, and has it filled.
func _order(map: PlatformMap, outline: PackedVector2Array, top: float, lines: Array[PackedVector3Array], edges: Array[PackedVector3Array], owners: Array[MapPlatform]) -> void:
	var region := _with_crossings(outline)
	var low := func(p: Vector2) -> float:
		var best := -INF
		for one in cut:
			best = maxf(best, one.height_at(p.x, p.y))
		return best
	var ground := MapGround.new(map, false, false, false)
	var many := region.size()
	var kinds := PackedInt32Array()
	var is_foot: Array[bool] = []
	var is_free: Array[bool] = []
	# For each edge the height at both its ends.
	var levels := PackedVector2Array()
	# And how high the ground outside is.
	var outside := PackedFloat32Array()
	for i in many:
		var a := region[i]
		var b := region[(i + 1) % many]
		var middle := (a + b) / 2.0
		var at_a := NAN
		var at_b := NAN
		var beside := NAN
		var on_edge := false
		if owners.any(func(one: MapPlatform) -> bool: return MapFill._to_line(middle, _closed(one.outline())) < 0.02):
			on_edge = true
			for line in edges:
				if _height_on(line, middle, 0.1) != INF:
					at_a = line[0].y
					at_b = at_a
		else:
			for line in lines:
				var reach := map.spacing * ON_IT
				if _height_on(line, middle, reach) != INF:
					at_a = _height_on(line, a, INF)
					at_b = _height_on(line, b, INF)
					beside = low.call(middle)
			if is_nan(at_a) and ground.height(middle) <= top + 0.05:
				at_a = low.call(middle)
				at_b = at_a
				beside = at_a
				if at_a == -INF:
					at_a = NAN
					at_b = NAN
		is_foot.append(not on_edge and not is_nan(at_a))
		is_free.append(not on_edge and is_nan(at_a))
		kinds.append(MapFill.Side.WALL if is_nan(at_a) else MapFill.Side.FOOT)
		levels.append(Vector2(at_a, at_b))
		outside.append(beside if ground.height(middle) <= top + 0.05 and beside > -INF else NAN)
	if map.shape():
		_go_on(region, kinds, levels, is_foot, is_free, low)
	var given := PackedFloat32Array()
	for i in many:
		var before := levels[posmod(i - 1, many)].y
		var after := levels[i].x
		given.append(after if is_nan(before) else before if is_nan(after) else minf(before, after))
	if map.shape():
		made.into_walls = MapFill.INTO_ROCK
		made.river = map.river
	made.fill(region, kinds, given, lines, map.spacing, ground)
	highest_seam = top
	if not made.trouble.is_empty():
		return
	# Where the ground outside is higher or lower, as at a step in it or along a seam that rises
	# beside it, a wall closes the edge.
	for i in many:
		var a := region[i]
		var b := region[(i + 1) % many]
		if is_nan(outside[i]):
			continue
		_close(Vector3(a.x, given[i], a.y), Vector3(b.x, given[(i + 1) % many], b.y), outside[i], Vector3(b.y - a.y, 0.0, a.x - b.x))


## Where the outline runs into rock it stays at the height of the ground outside for a while, since
## rock can go in under its edge.
func _go_on(region: PackedVector2Array, kinds: PackedInt32Array, levels: PackedVector2Array, is_foot: Array[bool], is_free: Array[bool], low: Callable) -> void:
	var many := region.size()
	for start in many:
		if is_foot[start]:
			for way: int in [1, -1]:
				var far := 0.0
				var i := posmod(start + way, many)
				while is_free[i] and far < MapFill.INTO_ROCK:
					var level: float = low.call((region[i] + region[(i + 1) % many]) / 2.0)
					if level == -INF:
						break
					is_free[i] = false
					kinds[i] = MapFill.Side.FOOT
					levels[i] = Vector2(level, level)
					far += region[i].distance_to(region[(i + 1) % many])
					i = posmod(i + way, many)


## The wall between an edge of the ground and the level beside it. It faces `out` where the ground
## is higher, and in where it is lower.
func _close(a: Vector3, b: Vector3, level: float, out: Vector3) -> void:
	if (a.y - level) * (b.y - level) < 0.0:
		var middle := a.lerp(b, (level - a.y) / (b.y - a.y))
		_close(a, middle, level, out)
		_close(middle, b, level, out)
		return
	var facing := out if a.y + b.y > level * 2.0 else -out
	var flat_a := Vector3(a.x, level, a.z)
	var flat_b := Vector3(b.x, level, b.z)
	for three: Array in [[a, flat_a, flat_b], [a, flat_b, b]]:
		var cross: Vector3 = (three[2] - three[0]).cross(three[1] - three[0])
		if cross.length() > 0.001:
			made.walls.append_array(three if cross.dot(facing) > 0.0 else [three[0], three[2], three[1]])


## The outline with a point wherever it crosses the edge of a platform that is cut.
func _with_crossings(line: PackedVector2Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		found.append(a)
		var on := []
		for one in cut:
			var other := one.outline()
			for k in other.size():
				var hit: Variant = Geometry2D.segment_intersects_segment(a, b, other[k], other[(k + 1) % other.size()])
				if hit != null and a.distance_to(hit) > 0.02 and b.distance_to(hit) > 0.02:
					on.append([a.distance_to(hit), hit])
		on.sort()
		for hit: Array in on:
			if found[-1].distance_to(hit[1]) > 0.02:
				found.append(hit[1])
	return found


static func _closed(line: PackedVector2Array) -> PackedVector2Array:
	return line + PackedVector2Array([line[0]])


## The height of a line at the place nearest to `p`, or INF if that is further than `reach`.
static func _height_on(line: PackedVector3Array, p: Vector2, reach: float) -> float:
	var best := reach
	var height := INF
	for i in range(1, line.size()):
		var a := Vector2(line[i - 1].x, line[i - 1].z)
		var b := Vector2(line[i].x, line[i].z)
		var on := Geometry2D.get_closest_point_to_segment(p, a, b)
		if on.distance_to(p) < best:
			best = on.distance_to(p)
			height = lerpf(line[i - 1].y, line[i].y, a.distance_to(on) / maxf(a.distance_to(b), 0.001))
	return height


func is_filled() -> bool:
	return made != null and made.trouble.is_empty()


func _lay() -> void:
	_land.mesh = null
	_shape.shape = null
	if not is_filled():
		cut.clear()
		return
	var all := made.faces + made.walls + made.hidden
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	all = (get_parent() as PlatformMap).lifted(all)
	for i in all.size():
		if i % 3 == 0:
			tool.set_color(_color_of(all.slice(i, i + 3)).srgb_to_linear())
		tool.set_uv(CORNERS[i % 3])
		tool.add_vertex(all[i])
	tool.generate_normals()
	_land.mesh = tool.commit()
	_land.mesh.surface_set_material(0, MapPlatform.matte(MapPlatform.TOPS[kind], MapPlatform.WALLS[kind]))
	paint().set_shader_parameter(&"painted", has_method(&"cut_cliffs"))
	# It is made in the map's own places.
	_land.transform = transform.affine_inverse()
	if body:
		var hull := ConcavePolygonShape3D.new()
		hull.set_faces(all + (get_parent() as PlatformMap).lifted(made.contact_strips()))
		_shape.shape = hull
		body.transform = _land.transform


## Only seen where an area has several, as a ramp (map_ramp_land.gd).
func _color_of(_three: PackedVector3Array) -> Color:
	return MapPlatform.TOPS[kind]


## MapFinish shows it in its own way.
func show_land(shown: bool) -> void:
	_land.visible = shown


func paint() -> ShaderMaterial:
	return _land.mesh.surface_get_material(0) if _land.mesh else null


func _get_configuration_warnings() -> PackedStringArray:
	var found := _notes.duplicate()
	if not get_parent() is PlatformMap or get_parent().spacing <= 0.0:
		found.append("It only works right under a map with a Spacing.")
	elif made and not made.trouble.is_empty():
		found.append("It is not filled: %s." % made.trouble)
	elif made and made.steepest > STEEPEST:
		found.append("%d degrees is steep, at X %d, Z %d. Give it more room there." % [roundi(made.steepest), roundi(made.steepest_at.x), roundi(made.steepest_at.y)])
	return found
