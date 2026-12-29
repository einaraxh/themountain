class_name CaveShape
extends RefCounted
## The hollow of a cave as one volume: how far any place is from the rock. Negative in the open,
## positive inside the rock. Tunnels, rooms and the funnel at the mouth melt together here, so the
## skin round them (CaveSkin) has no seams.

## One tunnel or room. A tunnel is a row of pieces, each from one ellipsoid to the next.
class Hollow:
	var from := PackedVector3Array()
	var to := PackedVector3Array()
	var from_size := PackedVector3Array()
	var to_size := PackedVector3Array()
	## Only rooms are turned.
	var turn := Basis.IDENTITY
	## Only rooms: where the walls are upright, from and to, measured from the centre. Below it the size
	## is that of the bottom, and above it `roof` is the height.
	var upright := Vector2.ZERO
	var roof := 0.0
	## Only uneven rooms: how much of its size it has in each direction, all the way round. At most 1.
	var lobes := PackedFloat32Array()
	## In a pit it gets darker below this height on the map.
	var dark_from := -INF

	## Where its floor lies, from the middle and down, as a share of half its height.
	var floor_from := -INF

	## How far its rock bulges in and out, in metres. 0 is smooth.
	var rough := 0.0
	var swells: FastNoiseLite
	var slabs: FastNoiseLite
	## Places where it stays smooth, as climbs and ledges, and how far round each of them.
	var calm := PackedVector3Array()
	var calm_far := PackedFloat32Array()

	## `large` makes the swells and slabs that many times larger, for large rooms.
	func roughen(much: float, chance: int, large := 1.0) -> void:
		rough = much
		swells = FastNoiseLite.new()
		swells.seed = chance
		swells.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		swells.fractal_type = FastNoiseLite.FRACTAL_NONE
		swells.frequency = 1.0 / 8.0 / large
		slabs = FastNoiseLite.new()
		slabs.seed = chance + 1
		slabs.noise_type = FastNoiseLite.TYPE_CELLULAR
		slabs.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		slabs.fractal_type = FastNoiseLite.FRACTAL_NONE
		slabs.frequency = 1.0 / 4.2 / large

	## Positive makes it narrower here.
	func bulge(p: Vector3) -> float:
		var free := 1.0
		for i in calm.size():
			free = minf(free, smoothstep(calm_far[i], calm_far[i] + 4.0, p.distance_to(calm[i])))
		# The slabs lie down a little, as beds of rock do, and lean.
		var q := Vector3(p.x, p.y * 1.5 + p.x * 0.25 - p.z * 0.15, p.z)
		var out := rough * (swells.get_noise_3dv(p) * 0.9 - 0.25 + minf(slabs.get_noise_3dv(q) + 1.0, 0.75) * 0.9)
		return out * free

	## The share of its size that an uneven room has in this direction, seen from above and unturned.
	func share(x: float, z: float) -> float:
		var at := fposmod(atan2(z, x) / TAU, 1.0) * lobes.size()
		var i := int(at) % lobes.size()
		return lerpf(lobes[i], lobes[(i + 1) % lobes.size()], at - floorf(at))

	func add(a: Vector3, b: Vector3, a_size: Vector3, b_size: Vector3) -> void:
		from.append(a)
		to.append(b)
		from_size.append(a_size)
		to_size.append(b_size)

	## The farthest it reaches from its middle.
	func reach(i: int) -> float:
		var a := from_size[i]
		var b := to_size[i]
		return maxf(a[a.max_axis_index()], b[b.max_axis_index()])

	func distance(p: Vector3) -> float:
		var best := INF
		var height := 0.0
		for i in from.size():
			var a := from[i]
			var along := to[i] - a
			var size := from_size[i]
			var off := p - a
			if along != Vector3.ZERO:
				var middle := (size + to_size[i]) * 0.5
				var stretched := along / middle
				var t := clampf((off / middle).dot(stretched) / stretched.length_squared(), 0.0, 1.0)
				off -= along * t
				size = size.lerp(to_size[i], t)
			else:
				off = off * turn
				if not lobes.is_empty():
					var its := share(off.x, off.z)
					size.x *= its
					size.z *= its
				if roof > 0.0:
					var level := clampf(off.y, upright.x, upright.y)
					if off.y > upright.y:
						size.y = roof
					off.y -= level
			var q := off / size
			var k := q.length()
			var d := -minf(size.x, minf(size.y, size.z))
			if k > 0.05:
				d = maxf(k * (k - 1.0) / (q / size).length(), d)
			if d < best:
				best = d
				height = q.y
		# Farther off it makes no difference to the skin.
		if rough > 0.0 and absf(best) < 3.0 + rough * 2.0:
			var out := bulge(p)
			# Under its floor nothing sticks out, or it would come up through that.
			best += out * smoothstep(floor_from - 0.2, floor_from + 0.12, height) if out > 0.0 else out
		return best


## Metres outside the mouth's outline where the funnel stops counting.
const MOUTH_REACH := 6.0
## Metres down in a pit until nothing can be seen.
const DARK := 26.0

var hollows: Array[Hollow] = []
## How softly two of them melt together, in metres.
var blend := 3.0

var mouth := PackedVector2Array()
## From the map into the mouth: X and Y on the wall, Z out of it.
var into_mouth := Transform3D.IDENTITY
var funnel := 0.0


## The most that bulges can move the rock.
func roughness() -> float:
	var most := 0.0
	for one in hollows:
		most = maxf(most, one.rough)
	return most


func distance(p: Vector3) -> float:
	var d := INF
	for one in hollows:
		var its := one.distance(p)
		var h := maxf(blend - absf(d - its), 0.0) / blend if d < INF else 0.0
		d = minf(d, its) - h * h * blend * 0.25
	if not mouth.is_empty():
		var q := into_mouth * p
		if -q.z < funnel:
			var its := _from_mouth(Vector2(q.x, q.y))
			if its < MOUTH_REACH:
				d = lerpf(its, minf(d, 100.0), smoothstep(0.0, funnel, -q.z))
	return d


func _from_mouth(p: Vector2) -> float:
	var best := INF
	var inside := false
	var a := mouth[mouth.size() - 1]
	for b in mouth:
		var along := b - a
		var off := p - a
		var t := clampf(off.dot(along) / along.length_squared(), 0.0, 1.0)
		best = minf(best, (off - along * t).length_squared())
		if (a.y > p.y) != (b.y > p.y) and p.x < along.x * off.y / along.y + a.x:
			inside = not inside
		a = b
	return -sqrt(best) if inside else sqrt(best)


const CORNERS: Array[Vector3] = [Vector3(1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, -1), Vector3(1, 1, 1)]


## Out of the rock, into the open.
func normal(p: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	for way in CORNERS:
		sum -= way * distance(p + way * 0.04)
	return sum.normalized()


## The same hollow with only what counts within `reach` of a place, which is much faster to ask.
func near(place: Vector3, reach: float) -> CaveShape:
	var part := CaveShape.new()
	part.blend = blend
	for one in hollows:
		var its := Hollow.new()
		its.turn = one.turn
		its.upright = one.upright
		its.roof = one.roof
		its.dark_from = one.dark_from
		its.rough = one.rough
		its.swells = one.swells
		its.slabs = one.slabs
		its.lobes = one.lobes
		its.floor_from = one.floor_from
		for i in one.calm.size():
			if one.calm[i].distance_to(place) < one.calm_far[i] + 4.0 + reach:
				its.calm.append(one.calm[i])
				its.calm_far.append(one.calm_far[i])
		for i in one.from.size():
			var a := one.from[i]
			var b := one.to[i]
			var close := Geometry3D.get_closest_point_to_segment(place, a, b) if a != b else a
			if one.roof > 0.0:
				close.y += clampf(place.y - a.y, one.upright.x, one.upright.y)
			if close.distance_to(place) - maxf(one.reach(i), one.roof) < reach + blend + 2.0 + one.rough:
				its.add(a, b, one.from_size[i], one.to_size[i])
		if not its.from.is_empty():
			part.hollows.append(its)
	if not mouth.is_empty() and -(into_mouth * place).z < funnel + reach:
		part.mouth = mouth
		part.into_mouth = into_mouth
		part.funnel = funnel
	return part


const CELL := 8.0
var _cells := {}

## The part of it that counts round this place, kept for the next time. Not for threads.
func around(p: Vector3) -> CaveShape:
	var cell := Vector3i((p / CELL).floor())
	if not _cells.has(cell):
		_cells[cell] = near((Vector3(cell) + Vector3.ONE * 0.5) * CELL, CELL)
	return _cells[cell]


## Metres to the side, from an open place, until it is `margin` into the rock. At most `most`.
func into_rock(from: Vector3, way: Vector3, margin: float, most: float) -> float:
	const STEP := 0.25
	var gone := 0.0
	while gone < most and distance(from + way * gone) < margin:
		gone += STEP
	return minf(gone, most)


## How bright a place is: soft light from everywhere above, darker in nooks.
func light(p: Vector3, out: Vector3) -> float:
	const OPEN := 2.2
	var free := clampf(-distance(p + out * OPEN) / OPEN, 0.0, 1.0)
	var bright := lerpf(0.72, 1.0, free) * lerpf(0.84, 1.08, out.y * 0.5 + 0.5)
	var dark := 1.0
	# On rough rock what stands out catches the light, and what lies deep and hangs over does not.
	var most := 0.0
	for one in hollows:
		if one.rough > most and one.distance(p) < 1.0:
			most = one.rough
			# Hardly on floors, which have a shape of their own.
			var much := 0.32 * (1.0 - 0.8 * smoothstep(0.6, 0.9, out.y))
			bright = lerpf(0.72, 1.0, free) * lerpf(0.7, 1.12, smoothstep(-0.8, 0.8, out.y)) * (1.0 + clampf(one.bulge(p) / most, -0.6, 0.6) * much)
	for one in hollows:
		if p.y < one.dark_from and one.distance(p) < blend + 1.0:
			dark = minf(dark, pow(clampf(1.0 - (one.dark_from - p.y) / DARK, 0.0, 1.0), 1.6))
	return bright * dark
