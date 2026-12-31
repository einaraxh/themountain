@tool
class_name MapSlopes
extends Node3D
## Makes wide, even slopes of the platforms marked To Be Smoothed. Put one in a map, beside its
## platforms. It only reads them, and switched off the layers are back as they were.
##
## Each marked platform gives one piece of ground (MapSlope), built from line to line: from the
## foot out on the layer below, up to the ledge line of the layer above, and exactly along the
## walls at its sides. One that can't be made well is left as the plain layer it was, and named
## behind the yellow warning sign.

const CORNERS: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2.ZERO]
## Not steeper than this, or the layer stays. Up to COMFORTABLE is no trouble at all.
const STEEPEST := 33.0
const COMFORTABLE := 28.0

## How far out on the layer below a slope begins.
@export_range(2.0, 30.0, 0.5) var foot_width := 11.0:
	set(value):
		foot_width = value
		if is_node_ready() and _map.is_node_ready():
			forget()
			_map.dress()
			_map.changed.emit()
## Start with the guide steps in Stage 1 and smooth them when baking.
@export var follow_stage := false
## Off shows the layers as they are.
@export var smoothed := true:
	set(value):
		smoothed = value
		if _built and is_node_ready() and _map.is_node_ready():
			_switch()
			_map.switched.emit()

## What anyone stands on, while playing.
var body: StaticBody3D
var slopes: Array[MapSlope] = []
## Three corners to a triangle: the ground that is there when the slopes are not.
var flat := PackedVector3Array()
## Marked platforms that stay layers, and why.
var left_out := {}

var _map: PlatformMap
var _built := false
var _land := MeshInstance3D.new()
var _shape := CollisionShape3D.new()
## The ground the slopes take the place of, for when the layers are shown.
var _flat := MeshInstance3D.new()
var _flat_shape := CollisionShape3D.new()
var heights := MapHeightField.new()


func _ready() -> void:
	_land.set_meta(&"no_look", true)
	add_child(_land, false, INTERNAL_MODE_BACK)
	_flat.set_meta(&"no_look", true)
	add_child(_flat, false, INTERNAL_MODE_BACK)
	if not Engine.is_editor_hint():
		body = StaticBody3D.new()
		body.add_child(_shape)
		body.add_child(_flat_shape)
		add_child(body, false, INTERNAL_MODE_BACK)
	_map = get_parent() as PlatformMap
	_map.changed.connect(build)
	# The platforms have to be carved first.
	_map.ready.connect(build)


## Something changed: it is worked out again when next asked for.
func forget() -> void:
	_built = false


func build() -> void:
	if _built:
		return
	if follow_stage:
		smoothed = _map.stage >= 2
	_built = true
	slopes.clear()
	left_out.clear()
	# A new one: others may still hold on to the old one.
	heights = MapHeightField.new()
	var ground := MapGround.new(_map, false, true)
	var taken: Array[PackedVector2Array] = []
	for area in _map.areas():
		if area.is_filled():
			taken.append(area.made.region)
	for one in _map.platforms():
		if not one.to_be_smoothed or not one.solid:
			continue
		var slope := MapSlope.new(_map, ground, one, foot_width, taken)
		if slope.trouble.is_empty() and slope.steepest > STEEPEST:
			slope.trouble = "%d degrees at X %d, Z %d" % [roundi(slope.steepest), roundi(slope.steepest_at.x), roundi(slope.steepest_at.y)]
		if slope.trouble.is_empty():
			slopes.append(slope)
			taken.append(slope.region)
		else:
			left_out[one] = slope.trouble
	_lay()
	_switch()
	_map.paint_stream()
	update_configuration_warnings()


func _lay() -> void:
	var made := ArrayMesh.new()
	var faces := PackedVector3Array()
	var tools := {}
	for slope in slopes:
		var kind := slope.platform.kind
		if not tools.has(kind):
			tools[kind] = SurfaceTool.new()
			tools[kind].begin(Mesh.PRIMITIVE_TRIANGLES)
		var tool: SurfaceTool = tools[kind]
		var its_faces := _map.lifted(slope.faces)
		var its_walls := _map.lifted(slope.walls)
		var its_hidden := _map.lifted(slope.hidden)
		# Rounded over the ground, sharp on the walls of half ledges. In a fine map every
		# triangle is flat, and UV tells the shader how far it is to its sides.
		tool.set_smooth_group(-1 if _map.spacing > 0.0 else 0)
		for i in slope.faces.size():
			tool.set_uv(CORNERS[i % 3])
			tool.add_vertex(its_faces[i])
		tool.set_smooth_group(-1)
		for i in slope.walls.size():
			tool.set_uv(CORNERS[i % 3])
			tool.add_vertex(its_walls[i])
		faces.append_array(its_faces)
		faces.append_array(its_walls)
		for i in slope.hidden.size():
			tool.set_uv(CORNERS[i % 3])
			tool.add_vertex(its_hidden[i])
		faces.append_array(its_hidden)
		for i in range(0, slope.faces.size(), 3):
			heights.add(slope.faces[i], slope.faces[i + 1], slope.faces[i + 2])
	for kind: int in tools:
		var tool: SurfaceTool = tools[kind]
		tool.generate_normals()
		tool.commit(made)
		made.surface_set_material(made.get_surface_count() - 1, MapPlatform.matte(MapPlatform.TOPS[kind], MapPlatform.WALLS[kind]))
	_land.mesh = made
	if body and not faces.is_empty():
		var hull := ConcavePolygonShape3D.new()
		hull.set_faces(faces)
		_shape.shape = hull
	_lay_flat()


## In a fine map there is a hole in the ground under every slope. This fills it.
func _lay_flat() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	flat = PackedVector3Array()
	for slope in slopes:
		if slope.seam.is_empty():
			continue
		var above := slope.faces + slope.hidden
		for i in above.size():
			var p := above[i]
			flat.append(Vector3(p.x, slope.seam_height, p.z))
	_flat.mesh = null
	_flat_shape.shape = null
	if flat.is_empty():
		return
	var shown := _map.lifted(flat)
	for i in shown.size():
		tool.set_uv(CORNERS[i % 3])
		tool.add_vertex(shown[i])
	tool.generate_normals()
	_flat.mesh = tool.commit()
	_flat.mesh.surface_set_material(0, MapPlatform.matte(MapPlatform.TOPS[slopes[0].platform.kind], MapPlatform.WALLS[slopes[0].platform.kind]))
	if body:
		var hull := ConcavePolygonShape3D.new()
		hull.set_faces(shown)
		_flat_shape.shape = hull


## Shows either the slopes or the layers.
func _switch() -> void:
	_land.visible = smoothed
	_shape.disabled = not smoothed
	_flat.visible = not smoothed
	_flat_shape.disabled = smoothed
	for one in _map.platforms():
		if one.to_be_smoothed:
			one.gone = smoothed and replaces(one)


## MapFinish shows it in its own way.
func show_land(shown: bool) -> void:
	_land.visible = shown and smoothed
	_flat.visible = shown and not smoothed


func replaces(one: MapPlatform) -> bool:
	return slopes.any(func(slope: MapSlope) -> bool: return slope.platform == one)


func paints() -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	if _land.mesh:
		for n in _land.mesh.get_surface_count():
			found.append(_land.mesh.surface_get_material(n))
	if _flat.mesh:
		found.append(_flat.mesh.surface_get_material(0))
	return found


## The height of the slope at a place, or -INF where there is none.
func height_at(x: float, z: float) -> float:
	return heights.at(x, z) if smoothed else -INF


## --- the lines, with the slopes in place --------------------------------------------------------

## The ledges as they are now. Walls beside a slope drop to the slope, and what is a brow is no
## ledge any more.
func ledges() -> Array[MapLedge]:
	build()
	var found: Array[MapLedge] = []
	for ledge in _map.ledges():
		if replaces(ledge.platform):
			continue
		for line in _outside(ledge.points):
			var piece := MapLedge.new(ledge.platform, line[0], ledge.category)
			piece.points = line
			piece.drop = ledge.drop
			piece.least = ledge.least
			found.append(piece)
	for slope in slopes:
		for line in slope.wall_lines:
			var last: MapLedge
			for i in range(1, line.size()):
				var a: Vector4 = line[i - 1]
				var b: Vector4 = line[i]
				var drop := (a.w - a.y + b.w - b.y) / 2.0
				var kind := MapHeights.category(drop)
				var middle := Vector2(a.x + b.x, a.z + b.z) / 2.0
				if kind == MapHeights.WALK:
					last = null
					continue
				var whose := _wall_of(middle, a.w)
				if whose == null:
					last = null
					continue
				if kind == MapHeights.CLIFF and whose.can_be_climbed(middle):
					kind = MapHeights.CLIMB
				if last == null or last.category != kind or last.platform != whose:
					last = MapLedge.new(whose, Vector3(a.x, a.w, a.z), kind)
					found.append(last)
				last.points.append(Vector3(b.x, b.w, b.z))
				last.drop = maxf(last.drop, drop)
				last.least = minf(last.least, drop)
		found.append_array(slope.half_ledges)
	return found


## What is left of a line outside all slopes.
func _outside(points: PackedVector3Array) -> Array[PackedVector3Array]:
	var left: Array[PackedVector3Array] = [points]
	for slope in slopes:
		var next: Array[PackedVector3Array] = []
		for line in left:
			var flat := PackedVector2Array()
			for p in line:
				flat.append(Vector2(p.x, p.z))
			if Geometry2D.intersect_polyline_with_polygon(flat, slope.around).is_empty():
				next.append(line)
				continue
			for piece in Geometry2D.clip_polyline_with_polygon(flat, slope.around):
				var made := PackedVector3Array()
				for p in piece:
					made.append(Vector3(p.x, _height_on(line, p), p.y))
				if made.size() > 1:
					next.append(made)
		left = next
	return left


static func _height_on(line: PackedVector3Array, p: Vector2) -> float:
	var best := INF
	var height := line[0].y
	for i in range(1, line.size()):
		var a := Vector2(line[i - 1].x, line[i - 1].z)
		var b := Vector2(line[i].x, line[i].z)
		var on := Geometry2D.get_closest_point_to_segment(p, a, b)
		if on.distance_squared_to(p) < best:
			best = on.distance_squared_to(p)
			height = lerpf(line[i - 1].y, line[i].y, a.distance_to(on) / maxf(a.distance_to(b), 0.001))
	return height


func _wall_of(p: Vector2, top: float) -> MapPlatform:
	for one in _map.platforms():
		if one.solid and is_equal_approx(one.top, top) and not Geometry2D.intersect_polygons(one.outline(), PackedVector2Array([p + Vector2(-0.1, -0.1), p + Vector2(0.1, -0.1), p + Vector2(0.1, 0.1), p + Vector2(-0.1, 0.1)])).is_empty():
			return one
	return null


func _get_configuration_warnings() -> PackedStringArray:
	var found := PackedStringArray()
	for one: MapPlatform in left_out:
		found.append("%s stays a plain layer: %s." % [one.name, left_out[one]])
	for slope in slopes:
		if slope.steepest > COMFORTABLE:
			found.append("The slope at %s is %d degrees at X %d, Z %d. Up to %d is comfortable: give it more room." % [slope.platform.name, roundi(slope.steepest), roundi(slope.steepest_at.x), roundi(slope.steepest_at.y), roundi(COMFORTABLE)])
	return found
