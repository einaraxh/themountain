@tool
class_name PlatformMap
extends Node3D
## A map made of platforms (MapPlatform) stacked on each other. This is the root of a map's
## scene, in maps/, which holds platforms and nothing of the game. A platform owns its edges:
## where one drops off, that stretch is a ledge, and it is found here, so it follows every change.

## Some platform was moved, reshaped or added, and lies still again. Only in the editor.
signal changed
## The slopes were put in place of the layers, or the other way round.
signal switched

## Lower than this is only unevenness, or the edge of a lake.
const UNEVEN := 0.25
## Seconds without a change before everything is worked out again.
const CALM := 0.3
## Points closer than this many spacings are too close, and moving an outline this many metres is nothing.
const TINY := 0.45
const FLAT := 0.12
## Sway: metres along an outline each way in which its bends count, less and less, and the degrees of them where
## it gets less and where nothing is left. And metres from the end of the map.
const AHEAD := 36.0
const BENT := Vector2(25.0, 75.0)
const BORDER := 20.0
const Calm := preload("res://map_tools/map_calm.gd")
## What has painted light is only on this layer, so that a sun can leave it out.
const PAINTED_LAYER := 1 << 15

## Metres between the points of the finished surface: on outlines, walls, tops, ramps and slopes.
## 0 shows the platforms as they are drawn, with corners and all.
@export_range(0.0, 4.0, 0.1) var spacing := 0.0
## How round the bends of all outlines are, 0 to 1. A platform can have its own.
@export_range(0.0, 1.0, 0.05) var roundness := 1.0

## 1 is flat layers with straight walls. 2 makes land of them, if there is a MapShape in the map. 3 is
## the same land with textures, turf, rubble and moving water (MapFinish).
@export_range(1, 3) var stage := 2

## Two pictures from straight above, plain and with notes, in map_pictures/ (MapPicture).
@export_tool_button("Save top view", "Camera3D") var _top_view: Callable = _save_top_view

## Whether every triangle of the finished surface has thin lines round it.
var lined := true:
	set(value):
		lined = value
		_show_lines()

## The bed of the river, if it is more than paint and this is stage 2.
var river: RiverBed
## The looks of stage 3, or null.
var finish: MapFinish
## The ground in all areas (MapArea), or null.
var filled: MapHeightField

## The paint of all finished surfaces.
var paint := MapPlatform.matte(Color.WHITE, Color.WHITE)
var _seen := 0
## The ledges as they were last found.
var _found: Array[MapLedge] = []
var _bases: Array[MapBase] = []
var _wait := 0.0


func _enter_tree() -> void:
	# Before any platform is carved.
	_bend()


func _ready() -> void:
	paint.set_shader_parameter(&"painted", true)
	dress()
	# After the slopes, that wait for the same.
	ready.connect(_show_lines)
	changed.connect(_show_lines)
	for moment: Signal in [ready, changed, switched]:
		moment.connect(_put_finish)


## Works out the fine outline of every platform, the lowest first: higher ones that run beside a
## lower one follow it.
func _bend() -> void:
	var all := platforms()
	for one in all:
		if one.has_meta(&"drawn"):
			one.polygon = one.get_meta(&"drawn")
		one._take_rise()
	if spacing <= 0.0:
		for one in all:
			one.line = one.polygon
		return
	river = RiverBed.of(self) if shape() else null
	for one in all:
		if not one.solid or one.has_method(&"lay_out"):
			one.line = one.polygon
	all = all.filter(func(one: MapPlatform) -> bool: return one.solid)
	var edge := Rect2(all[0].polygon[0] + all[0]._at(), Vector2.ZERO)
	for one in all:
		for p in one.polygon:
			edge = edge.expand(p + one._at())
	all.sort_custom(func(a: MapPlatform, b: MapPlatform) -> bool: return a.top < b.top)
	var jag := OutlineJag.of(self, edge)
	var calm: Calm = Calm.of(self) if all.any(func(one: MapPlatform) -> bool: return one.sway > 0.0) else null
	var done: Array[PackedVector2Array] = []
	for one in all:
		if one.has_method(&"lay_out"):
			continue
		var line := Transform2D(0.0, one._at()) * one.polygon
		var sharp := PackedInt32Array()
		for i in line.size():
			# The end of the map stays straight.
			if not edge.grow(-0.05).has_point(line[i]):
				sharp.append(i)
		line = OutlineCurve.fine(line, roundness if one.roundness < 0.0 else one.roundness, spacing, sharp)
		if one.sway > 0.0:
			line = _swayed(one, line, edge, calm)
		for other in done:
			line = OutlineCurve.join(line, other)
		done.append(line)
		one.shifts = {}
		if jag:
			line = jag.roughen(one, line)
		if river and not river.is_over(one):
			line = river.notch(line, edge)
		for climb in one.climbs() if shape() else []:
			line = climb.sink(line, one._at(), spacing)
		one.line = Transform2D(0.0, -one._at()) * line
	# Ramps (map_ramp_land.gd) are cut into the cliffs, and then all of them find their own outline.
	var ramps := areas().filter(func(one: MapArea) -> bool: return one.has_method(&"cut_cliffs"))
	for ramp in ramps:
		ramp.cut_cliffs(all, spacing)
	_mend_outlines(all)
	for ramp in ramps:
		ramp.lay_out(all, spacing)
	# Bridges (map_bridge.gd) go from edge to edge, when those are done.
	for one in all:
		if one.has_method(&"lay_out"):
			one.lay_out(all, spacing)


## Its outline with long curves where it is straight enough. They depend only on the place, so platforms
## that share an edge and a Sway still do, and moving a point changes nothing far off.
func _swayed(one: MapPlatform, line: PackedVector2Array, edge: Rect2, calm: Calm) -> PackedVector2Array:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 0.6 / one.sway_length
	var many := line.size()
	var turns := PackedFloat32Array()
	for i in many:
		turns.append(absf(rad_to_deg((line[i] - line[posmod(i - 1, many)]).angle_to(line[(i + 1) % many] - line[i]))))
	var found := line.duplicate()
	var reach := mini(roundi(AHEAD / spacing), many / 2 - 1)
	for i in many:
		var p := line[i]
		var bends := 0.0
		for k in range(-reach, reach + 1):
			bends += turns[posmod(i + k, many)] * (1.0 - absf(k) / (reach + 1.0))
		var off := minf(minf(p.x - edge.position.x, edge.end.x - p.x), minf(p.y - edge.position.y, edge.end.y - p.y))
		var by := (1.0 - smoothstep(BENT.x, BENT.y, bends)) * smoothstep(0.0, BORDER, off)
		if by > 0.0:
			by *= calm.share(p)
		var out := (line[(i + 1) % many] - line[posmod(i - 1, many)]).orthogonal().normalized()
		if Geometry2D.is_polygon_clockwise(line):
			out = -out
		found[i] = p + out * clampf(noise.get_noise_2d(p.x, p.y) * 1.4, -1.0, 1.0) * one.sway * by
	return OutlineCurve.fine(found, 0.0, spacing, PackedInt32Array()) if Geometry2D.triangulate_polygon(found).size() > 0 else line


## Takes away points that stand so close to the next one that they only make slivers, where the outline
## hardly changes by it. One that several outlines share goes from all of them, or stays.
func _mend_outlines(all: Array[MapPlatform]) -> void:
	# In land with rock and rivers other things hold on to the points.
	if shape():
		return
	var lines: Array[PackedVector2Array] = []
	var whose := {}
	for one in all:
		lines.append(PackedVector2Array() if one.has_method(&"lay_out") else one.outline())
		for p in lines[-1]:
			whose.get_or_add(MapPlatform.place_key(p), PackedInt32Array()).append(lines.size() - 1)
	var changed_ones := {}
	for n in lines.size():
		var i := 0
		while i < lines[n].size() and lines[n].size() > 4:
			var line := lines[n]
			var next := (i + 1) % line.size()
			if line[i].distance_to(line[next]) >= spacing * TINY:
				i += 1
				continue
			var gone := false
			# Of the two the one that means least.
			var both := [i, next]
			if _bulge(line, next) < _bulge(line, i):
				both.reverse()
			for k: int in both:
				var p := line[k]
				var key := MapPlatform.place_key(p)
				var its: PackedInt32Array = whose.get(key, PackedInt32Array())
				var fits := true
				for m in its:
					var at := _place_in(lines[m], p)
					fits = fits and (at < 0 or (lines[m].size() > 4 and _bulge(lines[m], at) < FLAT))
				if fits:
					for m in its:
						var at := _place_in(lines[m], p)
						if at >= 0:
							lines[m].remove_at(at)
							changed_ones[m] = true
					gone = its.has(n)
				if gone:
					break
			if gone:
				i = maxi(i - 1, 0)
			else:
				i += 1
	for n: int in changed_ones:
		all[n].line = Transform2D(0.0, -all[n]._at()) * lines[n]


static func _place_in(line: PackedVector2Array, p: Vector2) -> int:
	for i in line.size():
		if line[i].distance_squared_to(p) < 0.0004:
			return i
	return -1


## How far an outline would move if this point of it were gone.
static func _bulge(line: PackedVector2Array, i: int) -> float:
	var a := line[posmod(i - 1, line.size())]
	var b := line[(i + 1) % line.size()]
	return line[i].distance_to(Geometry2D.get_closest_point_to_segment(line[i], a, b))


## Gives every platform its finished surface. One that is as it was, with everything round it as
## it was, keeps the one it has.
func dress() -> void:
	if spacing <= 0.0:
		return
	var form := shape()
	if form:
		form.begin(self)
	_fill_areas()
	# The slopes first: the ground is cut out along them.
	if slopes():
		slopes().build()
	if form:
		form.plan(self)
	MapSkin.prepare(spacing)
	var all := MapSkin.gather(self)
	var keys := PackedInt64Array()
	for it in all:
		keys.append([it.line, it.top, it.foot, it.kind, it.ramps, it.marked, it.holes, it.rise.state() if it.rise else [], spacing, it.shape, it.chance, form.state() if form else [], streams() if form else [], river.edges if river else null, is_finished()].hash())
	var todo: Array[MapSkin] = []
	var whose: Array[MapPlatform] = []
	for n in all.size():
		var key := [keys[n]]
		for k in all.size():
			if k != n and all[k].box.grow(6.0).intersects(all[n].box):
				key.append([keys[k], k < n])
		if all[n].platform.skin_key != key.hash():
			all[n].platform.skin_key = key.hash()
			todo.append(MapSkin.new(all, n, spacing))
			whose.append(all[n].platform)
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: todo[i].make(), todo.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for n in todo.size():
		whose[n].wear(todo[n], paint, form)
	for one in platforms():
		one.show_skin(true)
	paint_stream()
	_show_lines()


## Fills every area with ground, and notes where that cuts the platforms open.
func _fill_areas() -> void:
	filled = null
	for one in platforms():
		one.open = []
	var all := areas()
	if all.is_empty():
		return
	var ground := MapGround.new(self, false, false, false)
	for area in all:
		area.build(self, ground)
	var field := MapHeightField.new()
	for area in all:
		if not area.is_filled():
			continue
		for one in area.cut:
			one.open.append(area.made.seam)
		for i in range(0, area.made.faces.size(), 3):
			field.add(area.made.faces[i], area.made.faces[i + 1], area.made.faces[i + 2])
	filled = field


## What makes land of the layers, or null while they are shown flat.
func shape() -> MapShape:
	if stage >= 2 and spacing > 0.0:
		for one in get_children():
			if one is MapShape and one.visible:
				return one
	return null


## Corners of triangles where they are on the finished map.
func lifted(corners: PackedVector3Array) -> PackedVector3Array:
	var form := shape()
	return form.lifted(corners) if form else corners


## The same for a line along the edge of a platform, or along anything if there is none.
func lifted_line(points: PackedVector3Array, of: MapPlatform = null) -> PackedVector3Array:
	var form := shape()
	if form == null:
		return points
	var found := form.lifted(points, of)
	for i in found.size() if of else 0:
		found[i].y += form.own(of, points[i].x, points[i].z)
	return found


## The highest there is at a place on the finished map, slopes and all, or -INF outside it.
func ground(x: float, z: float) -> float:
	var form := shape()
	var best := filled.at(x, z) if filled else -INF
	var soft := slopes() if is_smoothed() else null
	if soft:
		best = maxf(best, soft.height_at(x, z))
	var bridge := -INF
	for one in platforms():
		var its := one.height_at(x, z) if one.solid or river else -INF
		if its == -INF:
			continue
		if river and river.is_over(one):
			bridge = maxf(bridge, its + form.own(one, x, z) + form.lift(x, z, one))
		elif one.solid and not (soft and soft.replaces(one)):
			best = maxf(best, its + (form.own(one, x, z) if form else 0.0))
	return maxf(best + form.lift(x, z), bridge) if form else best


## The height of what the river runs on before anything is lifted: the flat layers with slopes and
## areas, but no bridges.
func river_ground(p: Vector2) -> float:
	var best := filled.at(p.x, p.y) if filled else -INF
	if is_smoothed():
		best = maxf(best, slopes().height_at(p.x, p.y))
	for one in platforms():
		if one.solid and not (is_smoothed() and slopes().replaces(one)) and not (river and river.is_over(one)):
			best = maxf(best, one.height_at(p.x, p.y))
	return best


## What the rivers that change the land are made of.
func streams() -> Array:
	var found := []
	for one in get_children():
		if one is MapStream and one.visible and one.depth > 0.0:
			found.append([one.depth, one.width, one.transform, one.curve.get_baked_points()])
	return found


## Puts on the looks of stage 3, or takes them off.
func _put_finish() -> void:
	if finish:
		remove_child(finish)
		finish.queue_free()
		finish = null
	if is_finished():
		finish = MapFinish.new(self)
		add_child(finish, false, INTERNAL_MODE_BACK)


func is_finished() -> bool:
	return stage >= 3 and shape() != null


func areas() -> Array[MapArea]:
	var found: Array[MapArea] = []
	for one in get_children():
		if one is MapArea and one.visible and one.from_stage <= (stage if shape() else 1):
			found.append(one)
	return found


func _save_top_view() -> void:
	for path in await MapPicture.save(self):
		print("Saved ", path)


func _show_lines() -> void:
	for area in areas():
		if area.paint():
			area.paint().set_shader_parameter(&"lined", lined)
	paint.set_shader_parameter(&"lined", lined)
	if slopes():
		for one in slopes().paints():
			one.set_shader_parameter(&"lined", lined and spacing > 0.0)
	for one in platforms():
		for climb in one.climbs():
			climb.paint.set_shader_parameter(&"lined", lined and spacing > 0.0)


func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		set_process(false)
		return
	var now := [spacing, roundness, stage, shape().state() if shape() else [], streams()]
	if slopes():
		now.append(slopes().follow_stage)
	if stage == 3:
		for path in find_children("*", "MapPath", false):
			now.append([path.line(), path.width, path.visible])
	var all := platforms()
	for one in all:
		one.follow()
		now.append([one.polygon, one.position, one.top, one.foot, one.solid, one.kind, one.out_of_bounds_top, one.to_be_smoothed, one.roundness, one.sway, one.sway_length, one.state()])
		for ramp in one.ramps():
			now.append([ramp.mark(^"Lower"), ramp.mark(^"Upper"), ramp.long_way])
		for climb in one.climbs():
			now.append([climb.position, climb.width, climb.loose])
		for ledge in one.half_ledges():
			now.append([ledge.position, ledge.length, ledge.fade])
	for area in areas():
		now.append(area.state())
	if now.hash() != _seen:
		_seen = now.hash()
		_bend()
		for one in all:
			# The plain layers, until it lies still.
			one.show_skin(false)
			one.carve()
		_wait = CALM
	elif _wait > 0.0:
		_wait -= delta
		if _wait > 0.0:
			return
		# New lists: others may hold on to the old ones.
		_found = []
		_bases = []
		if slopes():
			slopes().forget()
		dress()
		_check_heights()
		changed.emit()


func platforms() -> Array[MapPlatform]:
	var found: Array[MapPlatform] = []
	for one in find_children("*", "CSGPolygon3D", true, false):
		if one is MapPlatform and one.visible:
			found.append(one)
	return found


## The highest solid ground at a place, or -INF outside the map.
func surface(x: float, z: float, but: MapPlatform = null) -> float:
	var best := filled.at(x, z) if filled else -INF
	for one in platforms():
		if one.solid and one != but:
			best = maxf(best, one.height_at(x, z))
	return best


## Colours what lies under the stream, if the map has one.
func paint_stream() -> void:
	for one in get_children():
		if one is MapStream:
			for platform in platforms():
				if platform.solid:
					one.give_to(platform.material)
			one.give_to(paint)
			for area in areas():
				if area.paint():
					one.give_to(area.paint())
			if slopes():
				for paint in slopes().paints():
					one.give_to(paint)
			return


func slopes() -> MapSlopes:
	for one in get_children():
		if one is MapSlopes:
			return one
	return null


## Every line where a wall meets the ground.
func bases() -> Array[MapBase]:
	if _bases.is_empty():
		_bases = MapBase.find(self)
	return _bases


## Whether slopes are shown in place of the marked layers.
func is_smoothed() -> bool:
	return slopes() != null and slopes().smoothed


## Every stretch of edge that drops off, with its line and drop. A new one begins where the
## category changes. Where the map ends, or another platform stands against the edge, there is
## none. What he just walks up is no ledge, unless asked for.
func ledges(steps_too := false) -> Array[MapLedge]:
	if not steps_too and not _found.is_empty():
		return _found
	var all := platforms()
	var ground := MapGround.new(self, true)
	var bridges := all.filter(func(one: MapPlatform) -> bool: return one.has_method(&"joins_ledge"))
	var found: Array[MapLedge] = []
	for one in all:
		# What falls would leave its ropes behind.
		if not one.solid or one.loose:
			continue
		for line in one.edges():
			var stretches: Array[MapLedge] = []
			for i in line.size() - 1:
				var pieces := maxi(ceili(line[i].distance_to(line[i + 1])), 1)
				for k in pieces:
					var from := line[i].lerp(line[i + 1], float(k) / pieces)
					var to := line[i].lerp(line[i + 1], float(k + 1) / pieces)
					var side := Vector2(to.x - from.x, to.z - from.z).normalized().orthogonal() * 0.3
					# A piece may run in under a wall half way: it goes on exactly to there.
					var starts := _drop_at(one, ground, bridges, from.lerp(to, 0.02), side).x > -INF
					var ends := _drop_at(one, ground, bridges, from.lerp(to, 0.98), side).x > -INF
					if starts != ends:
						var yes := from if starts else to
						var no := to if starts else from
						for step in 7:
							var half := (yes + no) / 2.0
							if _drop_at(one, ground, bridges, half, side).x > -INF:
								yes = half
							else:
								no = half
						if starts:
							to = yes
						else:
							from = yes
						if from.distance_to(to) < 0.02:
							continue
					var middle := (from + to) / 2.0
					var here := Vector2(middle.x, middle.z)
					var found_here := _drop_at(one, ground, bridges, middle, side)
					if found_here.x == -INF:
						continue
					var drop := found_here.x
					var out := here + side * found_here.y
					var below := middle.y - drop
					var kind := MapHeights.category(drop)
					if kind == MapHeights.WALK and not steps_too:
						continue
					if kind <= MapHeights.GRAB and (one.to_be_smoothed or _is_slope_there(all, out, below)):
						kind = MapHeights.SMOOTH
					if kind == MapHeights.CLIFF and one.can_be_climbed(here):
						kind = MapHeights.CLIMB
					if stretches.is_empty() or stretches[-1].category != kind or not stretches[-1].points[-1].is_equal_approx(from):
						stretches.append(MapLedge.new(one, from, kind))
					var last := stretches[-1]
					if k > 0 and last.points.size() > 1:
						last.points[-1] = to
					else:
						last.points.append(to)
					last.drop = maxf(last.drop, drop)
					last.least = minf(last.least, drop)
			# A round line has no beginning, so the last stretch may run into the first.
			if stretches.size() > 1 and stretches[-1].category == stretches[0].category and stretches[-1].points[-1].is_equal_approx(stretches[0].points[0]):
				var first: MapLedge = stretches.pop_front()
				stretches[-1].points.append_array(first.points.slice(1))
				stretches[-1].drop = maxf(stretches[-1].drop, first.drop)
				stretches[-1].least = minf(stretches[-1].least, first.least)
			found.append_array(stretches)
	if not steps_too:
		_found = found
	return found


## How far it drops off at a place on an edge, or -INF where it doesn't, and to which side.
func _drop_at(one: MapPlatform, ground: MapGround, bridges: Array[MapPlatform], place: Vector3, side: Vector2) -> Vector2:
	var here := Vector2(place.x, place.z)
	if one.is_open(here) or bridges.any(func(bridge: MapPlatform) -> bool: return bridge.joins_ledge(one, here)):
		return Vector2(-INF, 1.0)
	if one.has_method(&"ledge_probe_distance"):
		side = side.normalized() * one.ledge_probe_distance(here, side.length())
	# Out is where the platform itself is lower, or gone.
	var way := 1.0 if one.height_at(here.x + side.x, here.y + side.y) < one.height_at(here.x - side.x, here.y - side.y) else -1.0
	# Not the roof of a cave, nor a bridge.
	var below: float = ground.height_under(here + side * way, place.y)
	# The end of the map is no ledge, and something may stand on the edge itself.
	if below == -INF or place.y - below < UNEVEN or ground.height_under(here, place.y) > place.y + 0.1:
		return Vector2(-INF, way)
	return Vector2(place.y - below, way)


## Whether what is met at this height is a half layer, or the stream on one.
func _is_slope_there(all: Array[MapPlatform], p: Vector2, height: float) -> bool:
	return all.any(func(one: MapPlatform) -> bool: return one.to_be_smoothed and height >= one.top - 0.01 and height - one.top < UNEVEN and one.height_at(p.x, p.y) == one.top)


## Tells each platform which of its edges have a height that says nothing. Not those along a
## ramp, where every height is passed on the way up.
func _check_heights() -> void:
	var odd := {}
	for ledge in ledges(true):
		if ledge.drop - ledge.least < MapHeights.EXACT and not MapHeights.is_clear(ledge.drop):
			odd.get_or_add(ledge.platform, PackedFloat32Array()).append(ledge.drop)
	for one in platforms():
		one.unclear = odd.get(one, PackedFloat32Array())
