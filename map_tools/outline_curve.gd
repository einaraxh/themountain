class_name OutlineCurve
extends RefCounted
## Makes the fine outline of a platform out of the few points it is drawn with: a curve that
## bends at each point, divided into even stretches. It never goes outside the lines drawn, and
## each bend depends only on the two lines that meet there, so moving one point changes no more
## than what is beside it.

## A bend begins at most this far from its point.
const LONGEST_BEND := 18.0
const BEND_PIECES := 12
## Outlines this close, side by side, become one, so that no thin shelf is left between two walls.
const TOGETHER := 1.0
## At least this many points in a row, or they only cross.
const SHORTEST := 5
## How alike their ways have to be: 1 is quite the same, 0 straight across.
const SIDE_BY_SIDE := 0.5
## This many points lead up to where they meet.
const LEAD := 6


## `roundness` 0 keeps the lines as they are, 1 bends all the way from the middle of one to the
## middle of the next. Points numbered in `sharp` stay corners.
static func fine(points: PackedVector2Array, roundness: float, spacing: float, sharp: PackedInt32Array) -> PackedVector2Array:
	var many := points.size()
	var bent := PackedVector2Array()
	var breaks := PackedInt32Array()
	for i in many:
		var p := points[i]
		if roundness <= 0.0 or sharp.has(i):
			breaks.append(bent.size())
			bent.append(p)
			continue
		var before := points[posmod(i - 1, many)]
		var after := points[(i + 1) % many]
		var from := p.move_toward(before, minf(p.distance_to(before) / 2.0 * roundness, LONGEST_BEND))
		var to := p.move_toward(after, minf(p.distance_to(after) / 2.0 * roundness, LONGEST_BEND))
		for k in BEND_PIECES + 1:
			var t := float(k) / BEND_PIECES
			bent.append(from.lerp(p, t).lerp(p.lerp(to, t), t))
	if breaks.is_empty():
		breaks.append(0)
	var found := PackedVector2Array()
	for n in breaks.size():
		var last := breaks[(n + 1) % breaks.size()]
		var section := PackedVector2Array([bent[breaks[n]]])
		var at := breaks[n]
		while true:
			at = (at + 1) % bent.size()
			if section[-1].distance_to(bent[at]) > 0.001:
				section.append(bent[at])
			if at == last:
				break
		_divide(section, spacing, found)
	return found


## Adds the points of a line, evenly spaced, all but the last.
static func _divide(line: PackedVector2Array, spacing: float, found: PackedVector2Array) -> void:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i - 1].distance_to(line[i])
	if long < 0.001:
		return
	var step := long / maxi(roundi(long / spacing), 1)
	var next := 0.0
	var gone := 0.0
	for i in range(1, line.size()):
		var piece := line[i - 1].distance_to(line[i])
		while next <= gone + piece and next < long - step * 0.5:
			found.append(line[i - 1].move_toward(line[i], next - gone))
			next += step
		gone += piece


## Lays the stretches of a line that run beside another exactly on it, point for point, and leads
## the rest of the line softly up to them.
static func join(line: PackedVector2Array, other: PackedVector2Array) -> PackedVector2Array:
	var many := line.size()
	var near := _beside(line, other)
	if near.is_empty():
		return line
	# How much each point is moved by the end of a stretch near it.
	var moved := line.duplicate()
	for i in many:
		if near[i] >= 0:
			continue
		var sum := Vector2.ZERO
		for way: int in [-1, 1]:
			for k in range(1, LEAD):
				var at := posmod(i + way * k, many)
				if near[at] >= 0:
					sum += (other[near[at]] - line[at]) * smoothstep(0.0, 1.0, 1.0 - float(k) / LEAD)
					break
		moved[i] = line[i] + sum
	var found := PackedVector2Array()
	for i in many:
		if near[i] < 0:
			found.append(moved[i])
			continue
		var before := near[posmod(i - 1, many)]
		if before >= 0:
			# The points of the other one between them come along.
			var ahead := posmod(near[i] - before, other.size())
			var way := 1 if ahead <= other.size() / 2 else -1
			var steps := ahead if way > 0 else other.size() - ahead
			if steps <= 4:
				for k in range(1, steps):
					found.append(other[posmod(before + way * k, other.size())])
		if found.is_empty() or not found[-1].is_equal_approx(other[near[i]]):
			found.append(other[near[i]])
	if found.size() > 1 and found[0].is_equal_approx(found[-1]):
		found.remove_at(found.size() - 1)
	# No going there and back again.
	var i := 0
	while i < found.size() and found.size() > 4:
		var after := (i + 1) % found.size()
		if found[posmod(i - 1, found.size())].distance_to(found[after]) < 0.01:
			found.remove_at(maxi(i, after))
			found.remove_at(mini(i, after))
			i = 0
		else:
			i += 1
	return found


## For each point the nearest one of the other line, or -1 where they don't run side by side.
## Empty if they never do.
static func _beside(line: PackedVector2Array, other: PackedVector2Array) -> PackedInt32Array:
	var many := line.size()
	var box := Rect2(other[0], Vector2.ZERO)
	for p in other:
		box = box.expand(p)
	box = box.grow(TOGETHER)
	var near := PackedInt32Array()
	var some := 0
	for p in line:
		var which := -1
		var way := (line[(near.size() + 1) % many] - line[posmod(near.size() - 1, many)]).normalized()
		if box.has_point(p):
			var best := INF
			for k in other.size():
				var far := p.distance_squared_to(other[k])
				if far < best:
					best = far
					which = k
			var least := INF
			for next: int in [posmod(which - 1, other.size()), (which + 1) % other.size()]:
				# Not round a corner of the other one, where only that one turns off.
				if absf(way.dot((other[next] - other[which]).normalized())) < SIDE_BY_SIDE:
					continue
				least = minf(least, p.distance_to(Geometry2D.get_closest_point_to_segment(p, other[which], other[next])))
			if least > TOGETHER:
				which = -1
			else:
				some += 1
		near.append(which)
	if some < SHORTEST:
		return PackedInt32Array()
	# Lines that only cross are left alone.
	var kept := near.duplicate()
	var any := false
	for i in many:
		if near[i] >= 0:
			var run := 1
			for way: int in [-1, 1]:
				var k := i + way
				while run < SHORTEST and near[posmod(k, many)] >= 0:
					run += 1
					k += way
			if run < SHORTEST:
				kept[i] = -1
			else:
				any = true
	return kept if any else PackedInt32Array()
