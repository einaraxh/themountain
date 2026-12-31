class_name RiverWater
extends RefCounted
## Plain water for a river (RiverBed): flat planes a little below the banks, and a straight sheet
## wherever it falls over an edge. It is only seen, and nothing stops at it.
##
## In stage 3 it has the moving water of the tileset instead: it runs, bends out over the edges, and
## foams where it falls and where anything stands in it.

## How far below the banks it is, as a share of the depth.
const BELOW := 0.4
## Strips beside each other.
const STRIPS := 10
## Metres it goes on into the banks, so that no gap is left.
const INTO := 0.15
## Metres between two rows of points.
const ROW := 0.8
## An edge is found by looking this often.
const LOOK := 0.25
## A drop of more than this in one look is an edge.
const EDGE := 0.3
## Metres in front of an edge where the water falls, and how far it goes on in under it.
const FRONT := 0.35
const UNDER := 3.0
const FLAT := Color(0.24, 0.47, 0.66)
const FALL := Color(0.42, 0.66, 0.8)
## How the shader of the tileset is told how fast it runs, and how much it foams (0 to 1).
const RUNS := 0.35
const FOAM := 0.1
const FOAM_AT_FOOT := 0.42
## The white burst where a fall comes down: how much of it, how far it goes as a share of half the
## width of the fall, and from what drop it is that large.
const BURST := 0.75
const BURST_REACH := Vector2(0.35, 1.3)
const BURST_FROM := 6.0
## Rows of a fall, how far out it ends, and from what drop it goes all that way.
const FALL_ROWS := 9
const BULGE := 1.1
const BULGE_FROM := 8.0
## It draws together where it goes over.
const NARROW := 0.86
const NARROWS := 2.0

## Where it would have to run uphill, or INF.
var uphill := Vector2.INF

var _map: PlatformMap
var _bed: RiverBed
var _corners := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _moves := false
var _wide := 6.0
## Half the width of a fall.
var _foot := 3.0
## Metres of water so far, for the pattern on it.
var _went := 0.0
## The stretch of the river that has ground under it. The line can go on outside the map.
var _start := INF
var _end := 0.0


func _init(map: PlatformMap, bed: RiverBed) -> void:
	_map = map
	_bed = bed
	_moves = map.is_finished()
	var wide := bed.half - (bed.half - bed.flat) * BELOW + INTO
	_wide = wide * 2.0
	_foot = wide * NARROW
	var middle := _edges(0.0)
	bed.falls = middle
	# For each line of points the places where it falls. An edge can be nearer on one side.
	var offs := PackedFloat32Array()
	var falls: Array[PackedFloat32Array] = []
	for n in STRIPS + 1:
		var off := lerpf(-wide, wide, float(n) / STRIPS)
		var its := _edges(off)
		offs.append(off)
		falls.append(its if its.size() == middle.size() else middle)
	if _bed.long - _end < LOOK * 1.5 and _map.river_ground(_bed.beside(_bed.long - 0.01, 0.0)) > -INF:
		_end = _bed.long
	for k in middle.size() + 1 if _end > _start else 0:
		_lay_stretch(k, offs, falls, middle)


## Every place where the ground drops off along the river, so far to its side.
func _edges(off: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	var before := NAN
	for i in floori(_bed.long / LOOK) + 1:
		var level := _map.river_ground(_bed.beside(i * LOOK, off))
		if not is_nan(before) and level > -INF:
			if before - level > EDGE:
				# An edge can lie between two looks and come down in both.
				if found.is_empty() or i * LOOK - found[-1] > LOOK * 1.5:
					found.append((i - 0.5) * LOOK)
			elif level - before > 0.02 and off == 0.0 and uphill == Vector2.INF:
				uphill = _bed.beside(i * LOOK, 0.0)
		if level > -INF:
			before = level
			if off == 0.0:
				_start = minf(_start, i * LOOK)
				_end = i * LOOK
	return found


## The water from one fall to the next, and the sheet at its end.
func _lay_stretch(k: int, offs: PackedFloat32Array, falls: Array[PackedFloat32Array], middle: PackedFloat32Array) -> void:
	var last := k == middle.size()
	var from := _start if k == 0 else middle[k - 1]
	var to := _end if last else middle[k]
	var many := maxi(roundi((to - from) / ROW), 1)
	var falls_in := 0.0 if k == 0 else clampf((_height(from - LOOK) - _height(from + LOOK)) / BURST_FROM, 0.35, 1.0)
	# How far along and to the side each point is, for the foam.
	var places: Array[PackedVector2Array] = []
	var rows: Array[PackedVector3Array] = []
	for i in many + 1:
		var share := float(i) / many
		# The same height from side to side, which is that in the middle.
		var height := _height(clampf(lerpf(from, to, share), from + (LOOK if k > 0 else 0.0), to - (0.0 if last else LOOK)))
		var row := PackedVector3Array()
		var its := PackedVector2Array()
		for n in offs.size():
			var start := _start if k == 0 else falls[n][k - 1] + FRONT
			var end := _end if last else falls[n][k] + FRONT
			var along := lerpf(start, end, share)
			var off := _off_at(offs[n], along)
			if _moves and not last:
				off *= lerpf(NARROW, 1.0, smoothstep(0.0, NARROWS, end - along))
			var p := _bed.beside(along, off)
			row.append(Vector3(p.x, height, p.y))
			its.append(Vector2(along - start, off))
		if i == 0 and k > 0:
			var under := PackedVector3Array()
			for n in offs.size():
				var p := _bed.beside(falls[n][k - 1] - UNDER, offs[n])
				under.append(Vector3(p.x, height, p.y))
			rows.append(under)
			places.append(its)
		rows.append(row)
		places.append(its)
	for i in range(1, rows.size()):
		_join(rows[i - 1], rows[i], FLAT, _foams(places[i - 1], falls_in), _foams(places[i], falls_in), places[i - 1], places[i])
	if not last and _moves:
		_fall(rows[-1], _height(minf(to + LOOK, _end)), _bed.beside(to + 0.5, 0.0) - _bed.beside(to - 0.5, 0.0))
	elif not last:
		var foot := rows[-1].duplicate()
		var height := _height(minf(to + LOOK, _end))
		for n in foot.size():
			foot[n].y = height
		_join(rows[-1], foot, FALL)


func _height(along: float) -> float:
	return _map.river_ground(_bed.beside(minf(along, _bed.long - 0.01), 0.0)) + _bed.swell_at(along) - _bed.depth * BELOW


## Out to the banks, and on in under them, so that the shore is where the ground comes up through it.
func _off_at(off: float, along: float) -> float:
	var wide := _wide / 2.0
	var side := signf(off)
	return off * lerpf(1.0, (_bed.half_at(along, side) + INTO) / wide, _bed.freedom(along)) if side else 0.0


## A half circle of white where a fall comes down, thinner towards its rim.
func _foams(places: PackedVector2Array, falls_in: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	for at in places:
		var far := Vector2(at.x * 0.8 / lerpf(0.5, 1.0, falls_in), at.y).length() / _foot
		found.append(FOAM + BURST * sqrt(falls_in) * (1.0 - smoothstep(BURST_REACH.x, BURST_REACH.y, far)) if falls_in > 0.0 else FOAM)
	return found


## Over the edge in a bend, and whiter the further down it comes.
func _fall(brink: PackedVector3Array, foot: float, way: Vector2) -> void:
	var drop := brink[0].y - foot
	var out := Vector3(way.x, 0.0, way.y).normalized() * BULGE * minf(drop / BULGE_FROM, 1.0)
	var before := brink
	var foam := FOAM
	for i in FALL_ROWS:
		var share := (i + 1.0) / FALL_ROWS
		var row := PackedVector3Array()
		for n in brink.size():
			# Rounded in front.
			var side := absf(n * 2.0 / STRIPS - 1.0)
			row.append(brink[n] + out * sqrt(share) * (1.0 - 0.25 * side * side) + Vector3.DOWN * drop * share)
		var next := lerpf(0.2, FOAM_AT_FOOT, share * share)
		_join(before, row, FALL, _all(foam), _all(next), PackedVector2Array(), PackedVector2Array(), true)
		before = row
		foam = next


static func _all(foam: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	found.resize(STRIPS + 1)
	found.fill(foam)
	return found


## `places` says how far to the side each point is, or nothing if they are even.
func _join(one: PackedVector3Array, other: PackedVector3Array, color: Color, foam := PackedFloat32Array(), next_foam := PackedFloat32Array(), places := PackedVector2Array(), next_places := PackedVector2Array(), falls := false) -> void:
	var long := one[STRIPS / 2].distance_to(other[STRIPS / 2])
	for n in one.size() - 1:
		_corners.append_array([one[n], one[n + 1], other[n + 1], one[n], other[n + 1], other[n]])
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var side := float(n + corner.x) / STRIPS - 0.5
			var its := next_places if corner.y else places
			_uvs.append(Vector2(its[n + corner.x].y if its else side * _wide, _went + long * corner.y))
			if _moves:
				_colors.append(Color(0.45, 1.0 if falls else RUNS, (foam if corner.y == 0 else next_foam)[n + corner.x] + (side * side * 0.3 if falls else 0.0)))
			else:
				_colors.append(color)
	_went += long


func mesh() -> ArrayMesh:
	if _corners.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in _corners.size():
		tool.set_color(_colors[i])
		tool.set_uv(_uvs[i])
		tool.add_vertex(_corners[i])
	tool.generate_normals()
	var made := tool.commit()
	if _moves:
		var painted := TilePaint.water()
		painted.set_shader_parameter(&"own_light", 1.0)
		made.surface_set_material(0, painted)
		return made
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.surface_set_material(0, paint)
	return made
