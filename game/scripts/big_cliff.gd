class_name BigCliff
extends Node3D
## The large cliff of the showroom, 110 metres wide and up to 50 high, on a field of its own. It
## is made in steps from the largest to the smallest, and one of them at a time can be seen.

const TITLES: Array[String] = ["Step 1 as it was", "Step 1, the bold base", "The same cliff, built from boulders"]
const LAST := 1
const BOULDERS := 2
## Where its first corner is. It runs to the left from there, and looks towards -Z.
const CORNER := Vector2(64, 100)
const LONG := 112.0

## Height of the brink, by metres along.
const BRINK: Array[Vector2] = [Vector2(0, 21), Vector2(5, 25), Vector2(9, 35), Vector2(15, 39), Vector2(24, 40.5), Vector2(28, 36), Vector2(32, 34.5), Vector2(34, 29), Vector2(38, 27), Vector2(41, 31), Vector2(43, 44.5), Vector2(55, 49.5), Vector2(64, 47), Vector2(67, 38), Vector2(78, 35.5), Vector2(90, 37), Vector2(94, 31), Vector2(97, 33.5), Vector2(102, 32), Vector2(104, 25), Vector2(110, 20)]
const SHOULDER := 20.0

## How high the ground comes up against the rock, by metres along. Low at the way up.
const BANK: Array[Vector2] = [Vector2(-25, 9), Vector2(3, 8), Vector2(15, 4.5), Vector2(27, 2.5), Vector2(37, 5), Vector2(47, 2.5), Vector2(57, 4.5), Vector2(67, 5), Vector2(74, 2), Vector2(81, 1.5), Vector2(90, 4.5), Vector2(103, 8), Vector2(130, 10)]
## Rocks that stand by themselves: where, which way, size, lean and fall, see CragKit.outcrop().
const OUTCROPS: Array[Array] = [
	[Vector2(54, 64), 2.8, Vector3(7, 9.5, 4), 0.32, 0.35],
	[Vector2(48.5, 60), 3.3, Vector3(5, 4, 3.4), 0.2, -0.3],
	[Vector2(8, 71), 3.45, Vector3(6, 5, 3.6), 0.3, 0.4],
	[Vector2(-31, 65), 2.8, Vector3(9, 7.5, 4.8), 0.34, -0.35],
	[Vector2(-39, 60), 3.3, Vector3(4.4, 3.6, 3), 0.15, 0.3]]
## Spruces on the ground in front of the new base.
const LOW_TREES: Array[Vector3] = [Vector3(61, 71, 1.0), Vector3(66, 74, 0.7), Vector3(35, 80, 0.75), Vector3(3, 82, 0.9), Vector3(-44, 76, 1.1), Vector3(-49, 72, 0.75), Vector3(-41, 80, 0.6), Vector3(-34, 40, 0.8), Vector3(56, 40, 0.9)]

var stage := LAST
var _stages := {}
var _rocks: Boulders


func _ready() -> void:
	_show()


func _exit_tree() -> void:
	for k: int in _stages:
		if k != stage:
			_stages[k].queue_free()


## The next stage. Gives what to call it.
func step(player: Node3D) -> String:
	remove_child(_stages[stage])
	stage = (stage + 1) % TITLES.size()
	_show()
	_set_down(player)
	return "Cliff: " + TITLES[stage]


func _show() -> void:
	if not _stages.has(stage):
		_stages[stage] = _build(stage)
	add_child(_stages[stage])


## The rock and the ground are not where they were: he must not stand inside them, or in the air.
func _set_down(player: Node3D) -> void:
	var here := player.global_position
	if here.z < 20.0 or absf(here.x - 8.0) > 90.0:
		return
	var rock := crag(stage)
	var s := CORNER.x - 1.0 - here.x
	var p := Vector2(here.x, here.z)
	var ground := _land(p, stage)
	var moved := here.y > ground + 3.0 or here.y < ground + 0.4
	for i in 200:
		ground = _land(p, stage)
		var clear := s < -1.0 or s > rock.long + 1.0 or p.y > CORNER.y + 30.0
		if not clear:
			clear = p.y < CORNER.y - rock.at(s, ground + 0.5).x - TileKit.LEAN * (_brink(s) - ground) - 1.3
		if stage == BOULDERS:
			clear = clear and _rocks.depth(Vector3(p.x, ground + 1.0, p.y)) < -1.3
		elif stage:
			for one in OUTCROPS:
				clear = clear and p.distance_to(one[0]) > one[2].x * 0.5 + 2.5
		if clear:
			break
		moved = true
		p.y -= 0.5
	if moved:
		player.global_position = Vector3(p.x, ground + 0.9, p.y)


static func crag(which: int) -> Crag:
	var it := Crag.new(LONG - 2.0)
	# The rock behind it all, parted by a deep cleft that leans.
	it.mass(17, 0, 0.03, 0, Vector3(-5, 9, 0), Vector3(32, 5, 0.05))
	it.mass(75, 0, 0.03, 0, Vector3(41, 5, -0.05), Vector3(115, 9, 0))
	it.mass(36, -9, 0.08, 0, Vector3(-20, 1, 0), Vector3(140, 1, 0))
	# What has come down out of it.
	it.mass(36, 3, 1.25, 0.55, Vector3(20, 9, 0), Vector3(50, 9, 0)).cut(36, 0, 3, -0.6, -1.25)
	# A prow on the left: two broad faces that meet in a slanting edge, and the top broken off.
	it.mass(14, 13, 0.1, 0.55, Vector3(2, 3, 0.09), Vector3(32, 2.6, -0.1)).cut(14, 0, 15, -0.42, -0.16).cut(24, 24, 7.5, -0.95, -0.7).cut(8, 27, 6.5, 0.5, -0.8)
	# The tall slab, leaning out over the cleft, with a corner gone at the foot and one at the top.
	it.mass(53, 7, -0.1, -0.1, Vector3(42.5, 6, -0.09), Vector3(68, 2.2, -0.13)).cut(47, 7, 6, 0.75, 0.55).cut(61, 26, 7.5, -0.7, -0.32)
	# A shoulder with room for trees, and the way up to it.
	it.mass(80, 13, 0.06, -0.16, Vector3(68, 2.4, 0.08), Vector3(93, 3, -0.08), SHOULDER).cut(87, 8, 9.5, -1.1, -0.25)
	it.climb = {"at": 78.0, "wide": 4.4, "mass": 6, "top": SHOULDER}
	# A thin pillar that ends it.
	it.mass(98, 9, 0.05, 0.3, Vector3(94, 5, 0.04), Vector3(105, 4, -0.07)).cut(99, 0, 9.3, -0.6, -0.1)
	if which == 0:
		return it
	# Lower ones that crowd round their feet, some leaning out.
	it.mass(8, 20, 0.12, 0.35, Vector3(1.5, 4, 0.1), Vector3(16, 3, -0.1), 14.0, 1.6).cut(12, 6, 19.5, -0.8, -0.3)
	it.mass(25, 15.5, -0.12, -0.35, Vector3(20, 4, -0.05), Vector3(31, 3, -0.12), 9.5, 2.6)
	it.mass(47.5, 16.5, -0.14, 0.25, Vector3(43, 4, 0.05), Vector3(53, 3, -0.1), 12.5, 1.8).cut(51, 5, 16, -0.9, -0.2)
	it.mass(60, 13.5, 0.1, -0.3, Vector3(54.5, 3, 0.1), Vector3(66, 4, 0.0), 8.5, 3.0)
	it.mass(89, 20.5, -0.08, 0.3, Vector3(83.5, 5, 0.04), Vector3(95, 3, -0.1), 12.0, 2.2).cut(93, 6, 19.5, -0.8, -0.25)
	it.mass(102, 16, 0.1, -0.4, Vector3(97, 4, 0.08), Vector3(108, 4, -0.1), 15.5, 1.5)
	return it


static func _brink(s: float) -> float:
	return _along(BRINK, s)


static func _along(line: Array[Vector2], s: float) -> float:
	for i in range(1, line.size()):
		if s < line[i].x:
			return lerpf(line[i - 1].y, line[i].y, inverse_lerp(line[i - 1].x, line[i].x, maxf(s, line[0].x)))
	return line[-1].y


## The ground in front: hills that roll towards the rock and come up against it.
static func _land(p: Vector2, which: int) -> float:
	if which == 0:
		return 0.0
	if which == BOULDERS and p.y > 96.0:
		# The hill the boulders stand against.
		var high := _brink(CORNER.x - 1.0 - p.x) - 7.0
		if absf(p.x + 16.0) < 9.0:
			high = SHOULDER
		return lerpf(_land(Vector2(p.x, 96.0), LAST), high + (p.y - 96.0) * 0.12, smoothstep(98.0, 110.0, p.y) * smoothstep(-64.0, -46.0, p.x) * smoothstep(80.0, 62.0, p.x))
	var s := CORNER.x - 1.0 - p.x
	var bank := 0.0
	for k in range(-2, 3):
		bank += _along(BANK, s + k * 3.0) / 5.0
	var roll := 2.4 + 2.1 * sin(p.x * 0.075 + 0.6) + 1.6 * sin(p.y * 0.11 + p.x * 0.04) + 1.0 * sin(p.x * 0.14 - p.y * 0.07 + 2.0)
	return roll * smoothstep(22.0, 46.0, p.y) * (1.0 - 0.7 * smoothstep(66.0, 88.0, p.y)) + bank * smoothstep(58.0, 92.0, p.y)


## The land on top goes on upwards behind the edge.
static func top_at(p: Vector2) -> float:
	var back := maxf(p.y - CORNER.y - 13.0, 0.0)
	return _brink(CORNER.x - 1.0 - p.x) + back * (0.22 + 0.12 * sin(p.x * 0.11 + 1.0))


## The same, but never higher than the brink near by.
static func land_at(p: Vector2) -> float:
	var least := INF
	for k in range(-6, 7):
		least = minf(least, top_at(p + Vector2(k * 0.6, 0)))
	return least


func _build(which: int) -> Node3D:
	var into := Node3D.new()
	var field := TileBuilder.new(31)
	_field(field, which)
	field.commit(into)
	var kit := CragKit.new()
	if which == BOULDERS:
		_stack(kit, into)
		kit.commit(into)
		return into
	kit.spread = 3.0
	kit.strews = false
	kit.crag = crag(which)
	kit.exact = which > 0
	kit.land_at = land_at
	# Bare where it is steep.
	var kinds := func(p: Vector2) -> int: return TilePaint.STONE if absf(_brink(CORNER.x - p.x) - _brink(CORNER.x - 2.0 - p.x)) > 2.2 else TilePaint.GRASS
	var a := CORNER / TileKit.CELL
	var c := a + Vector2(-LONG / TileKit.CELL, 0)
	var path: Array[Vector2] = [a, c, c + Vector2(0, 7), a + Vector2(0, 7)]
	kit.cliff(path, 0.0, top_at, kinds)
	if which:
		for one in OUTCROPS:
			kit.outcrop(Vector3(one[0].x, _land(one[0], which) - 0.6, one[0].y), one[1], one[2], one[3], one[4])
	_plant(kit, which)
	kit.commit(into)
	return into


## The bold base once more, from six boulders. They all lean the same way, like the layers of one
## mountain, and are sunk deep into each other.
func _stack(kit: CragKit, into: Node3D) -> void:
	var rocks := Boulders.new(kit)
	_rocks = rocks
	# The prow.
	rocks.put(Boulders.PROW, Vector3(47, 13, 101), Vector3(36, 58, 34), 0.1, 0.0, 0.08)
	rocks.put(Boulders.BLADE, Vector3(61, 7, 98), Vector3(22, 40, 26), -0.2, 0.05, 0.14)
	rocks.put(Boulders.STAIR, Vector3(35, 9, 101), Vector3(16, 46, 28), 0.15, 0.0, 0.1)
	rocks.put(Boulders.LOAF, Vector3(54, 3, 85), Vector3(22, 20, 18), 0.3, 0.0, 0.1)
	rocks.put(Boulders.ANVIL, Vector3(38, 5, 86), Vector3(11, 17, 12), -0.3, 0.05, 0.08)
	# The bottom of the cleft.
	rocks.put(Boulders.SPLIT, Vector3(26, 10, 110), Vector3(22, 46, 18), 0.0, 0.0, 0.1)
	# The tall slab, and what leans against it.
	rocks.put(Boulders.BLADE, Vector3(9, 17, 104), Vector3(36, 70, 34), 0.06, 0.1, 0.07)
	rocks.put(Boulders.STAIR, Vector3(-5, 9, 103), Vector3(20, 60, 28), 0.1, 0.0, 0.1)
	rocks.put(Boulders.PROW, Vector3(18, 5, 88), Vector3(15, 26, 18), 0.4, 0.12, 0.05)
	rocks.put(Boulders.LOAF, Vector3(1, 3, 86), Vector3(20, 15, 16), -0.2, 0.0, 0.12)
	# Round the shoulder with the way up.
	rocks.put(Boulders.SPLIT, Vector3(-28, 7, 95), Vector3(17, 36, 26), 0.05, 0.0, 0.1)
	rocks.put(Boulders.LOAF, Vector3(-16, 21, 112), Vector3(48, 40, 24), 0.1, 0.0, 0.08)
	# The pillar, and the far end.
	rocks.put(Boulders.BLADE, Vector3(-38, 11, 101), Vector3(22, 54, 26), -0.15, 0.04, 0.09)
	rocks.put(Boulders.PROW, Vector3(-50, 6, 101), Vector3(28, 42, 30), -0.25, 0.0, 0.1)
	rocks.put(Boulders.ANVIL, Vector3(-41, 5, 86), Vector3(15, 17, 14), 0.2, 0.0, 0.1)
	# By themselves.
	rocks.put(Boulders.ANVIL, Vector3(54, 4, 63), Vector3(9, 12, 7), 0.3, 0.1, 0.1)
	rocks.put(Boulders.LOAF, Vector3(47, 3, 59), Vector3(7, 6, 5), -0.5)
	rocks.put(Boulders.SPLIT, Vector3(-32, 4, 64), Vector3(11, 11, 7), 0.35, 0.05, 0.1)
	rocks.build(_land.bind(BOULDERS))
	kit.large = true
	for tree in LOW_TREES:
		# One of them would stand inside a boulder.
		if tree.x != 3.0:
			kit.spruce(Vector3(tree.x, _land(Vector2(tree.x, tree.y), BOULDERS) - 0.2, tree.y), tree.z)
	for tree: Vector3 in [Vector3(-11.5, 95, 0.75), Vector3(-20.5, 97, 1.0), Vector3(-24, 99, 0.7)]:
		kit.spruce(Vector3(tree.x, SHOULDER + 0.6, tree.y), tree.z)
	# The way up is the shoulder of the bold base: the rope needs an even wall. Its ends are
	# inside the boulders.
	var wall := CragKit.new()
	wall.spread = 3.0
	wall.strews = false
	wall.crag = Crag.new(24.0)
	wall.crag.mass(12, 0, 0.03, 0, Vector3(-20, 1, 0), Vector3(50, 1, 0))
	wall.crag.mass(12, 13, 0.06, -0.16, Vector3(-1, 2.4, 0.08), Vector3(26, 3, -0.08), SHOULDER).cut(19, 8, 9.5, -1.1, -0.25)
	wall.crag.climb = {"at": 10.4, "wide": 4.4, "mass": 1, "top": SHOULDER}
	var from := Vector2(-4, CORNER.y) / TileKit.CELL
	var to := from + Vector2(-26, 0) / TileKit.CELL
	var deep := Vector2(0, 12) / TileKit.CELL
	var path: Array[Vector2] = [from, to, to + deep, from + deep]
	wall.cliff(path, 0.0, func(_p: Vector2) -> float: return SHOULDER + 1.0, func(_p: Vector2) -> int: return TilePaint.GRASS)
	wall.commit(into)


## In groups, with open ground between them.
func _plant(kit: CragKit, which: int) -> void:
	for tree: Array in [[12, 5, 1.1], [16, 8, 1.35], [20, 6, 0.8], [47, 6, 1.0], [50, 9, 1.4], [72, 8, 1.2], [76, 5, 0.85], [87, 7, 1.3], [100, 6, 0.9]]:
		var p := Vector2(CORNER.x - 1.0 - tree[0], CORNER.y + tree[1])
		kit.spruce(Vector3(p.x, land_at(p) - 0.2, p.y), tree[2])
	if which:
		for tree in LOW_TREES:
			kit.spruce(Vector3(tree.x, _land(Vector2(tree.x, tree.y), which) - 0.2, tree.y), tree.z)
	for tree: Array in [[74.4, 3.2, 0.7], [85.5, 2.6, 1.0], [88, 4.0, 0.75]]:
		var out: float = kit.crag.at(tree[0], SHOULDER + 1.3).x
		kit.spruce(Vector3(CORNER.x - 1.0 - tree[0], SHOULDER + 1.0, CORNER.y - out + 0.3), tree[2])


## A field to step back on. It begins as the plain floor of the showroom.
func _field(b: TileBuilder, which: int) -> void:
	const STEP := 2.0
	b.use(TilePaint.GRASS)
	var from := Vector2(-60, 20) if which == 0 else Vector2(-84, 20)
	var many := Vector2i(72, 56) if which == 0 else Vector2i(96, 56)
	var kind := func(p: Vector2) -> int:
		var edge := CORNER.y - 27.0 if which == 0 else 34.0
		return TilePaint.GRASS if p.y > edge + 4.0 * sin(p.x * 0.13) + 2.0 * sin(p.x * 0.37) else TilePaint.PLAIN
	var corners := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)]
	for j in many.y:
		for i in many.x:
			var p := from + Vector2(i, j) * STEP
			var four := [p, p + Vector2(STEP, 0), p + Vector2(STEP, STEP), p + Vector2(0, STEP)]
			for t: Array in [[0, 1, 2], [0, 2, 3]] if (i + j) % 2 else [[0, 1, 3], [1, 2, 3]]:
				var at := t.map(func(c: int) -> Vector3: return Vector3(four[c].x, _land(four[c], which), four[c].y))
				var uv := t.map(func(c: int) -> Vector2: return four[c] / TilePaint.METRES)
				b.put(at, Vector3.UP, TileBuilder.Face.GROUND, corners, 1.0, Vector3(kind.call(four[t[0]]), kind.call(four[t[1]]), kind.call(four[t[2]])), uv)
