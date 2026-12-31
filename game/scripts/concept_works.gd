@tool
class_name ConceptWorks
extends RefCounted
## The structures of the act 1 concept. One function for each, told in its own measures:
## the foot at the origin and the front towards +Z. The dwarf is 1.3 m tall.
##
## Three hands have built in the basin, and it should show in every piece:
## - the clan: huge stones that lean inwards, a heavy lintel, few of them, never bricks;
## - the clan's workers: thick squared timber with braces and iron, made to be mended;
## - the goblins: thin crooked poles, hides, stolen planks, nothing straight.
## Red is for what can be used, amber for fire, and nothing else has those colours.

const STONE := Color(0.52, 0.51, 0.50)
const STONE_TOP := Color(0.61, 0.60, 0.56)
const MOSS := Color(0.38, 0.47, 0.24)
const TIMBER := Color(0.42, 0.29, 0.19)
const FRESH := Color(0.68, 0.51, 0.32)
const GRAY_WOOD := Color(0.50, 0.44, 0.37)
const BARK := Color(0.33, 0.24, 0.18)
const IRON := Color(0.25, 0.26, 0.30)
const STEEL := Color(0.55, 0.57, 0.60)
const RUST := Color(0.46, 0.27, 0.18)
const ROPE := Color(0.74, 0.62, 0.42)
const RED := Color(0.78, 0.20, 0.15)
const AMBER := Color(1.0, 0.68, 0.22)
const DARK := Color(0.07, 0.07, 0.09)
const EARTH := Color(0.34, 0.26, 0.19)
const HIDE := Color(0.55, 0.40, 0.27)
const POLE := Color(0.36, 0.27, 0.20)
const BONE := Color(0.86, 0.81, 0.68)
const EGG := Color(0.96, 0.84, 0.72)
const TOXIC := Color(0.68, 0.90, 0.18)
const WEB := Color(0.86, 0.88, 0.90)
const UP := Vector3.UP

var b: ConceptBuilder
## Things with a light of their own.
var glow: ConceptBuilder
var rng := RandomNumberGenerator.new()


func _init(for_shapes: ConceptBuilder, for_glow: ConceptBuilder) -> void:
	b = for_shapes
	glow = for_glow
	rng.seed = 11


func at(place: Vector3, turn := 0.0, size := 1.0) -> void:
	b.frame = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), place)
	glow.frame = b.frame


func done() -> void:
	b.frame = Transform3D.IDENTITY
	glow.frame = b.frame


# --- The clan's stone ----------------------------------------------------------------

## A standing stone, wider at the foot, leaning by `lean` (X) at its top.
func pillar(foot: Vector3, wide: float, deep: float, tall: float, lean := 0.0) -> void:
	var planes: Array[Plane] = []
	var c := foot + Vector3(lean * 0.5, tall * 0.5, 0)
	var tilt := lean / tall
	for side: float in [-1.0, 1.0]:
		planes.append(Plane(Vector3(side, 0.05 - side * tilt, 0).normalized(), c + Vector3(side * wide * 0.5, 0, 0)))
		planes.append(Plane(Vector3(0, 0.05, side).normalized(), c + Vector3(0, 0, side * deep * 0.5)))
		for other: float in [-1.0, 1.0]:
			planes.append(Plane(Vector3(side, 0.04 - side * tilt, other).normalized(), c + Vector3(side * wide * 0.41, 0, other * deep * 0.41)))
	planes.append(Plane(Vector3.UP, foot + Vector3.UP * tall))
	planes.append(Plane(Vector3.DOWN, foot - Vector3.UP * 0.5))
	b.solid(planes)


## A lintel: a slab whose ends are cut inwards, and which is higher in the middle.
func lintel(middle: Vector3, wide: float, tall: float, deep: float) -> void:
	var planes: Array[Plane] = [Plane(Vector3.DOWN, middle - Vector3.UP * tall * 0.5)]
	for side: float in [-1.0, 1.0]:
		planes.append(Plane(Vector3(side, -0.35, 0).normalized(), middle + Vector3(side * wide * 0.5, 0, 0)))
		planes.append(Plane(Vector3(side * 0.13, 1, 0).normalized(), middle + Vector3(0, tall * 0.5, 0)))
		planes.append(Plane(Vector3(0, -0.06, side).normalized(), middle + Vector3(0, 0, side * deep * 0.5)))
		planes.append(Plane(Vector3(0, 1, side).normalized(), middle + Vector3(0, tall * 0.36, side * deep * 0.42)))
	b.solid(planes)


## Broad low steps of cut stone, eight-sided.
func plinth(radius: float, tall: float, steps := 2) -> void:
	for k in steps:
		var r := radius * (1.0 - 0.13 * k)
		var planes: Array[Plane] = [Plane(Vector3.UP, tall * (k + 1) / steps), Plane(Vector3.DOWN, 0.8)]
		for i in 8:
			planes.append(Plane(Vector3(cos(TAU * i / 8), 0.08, sin(TAU * i / 8)).normalized(), r))
		b.solid(planes)


func lantern(hook: Vector3) -> void:
	b.paint(IRON)
	b.rope(hook, hook + Vector3.DOWN * 0.22, 0.025)
	b.turned([Vector2(-0.38, 0.17), Vector2(-0.22, 0.03)], 4, hook)
	b.turned([Vector2(-0.80, 0.16), Vector2(-0.74, 0.16), Vector2(-0.74, 0.0)], 4, hook)
	glow.paint(AMBER)
	glow.turned([Vector2(-0.74, 0.11), Vector2(-0.38, 0.12)], 4, hook)


## Two leaning stones and a lintel: the clan's door, wherever they went into the rock.
func doorway(tall := 3.2, lit := true) -> void:
	b.paint(STONE, STONE_TOP)
	pillar(Vector3(-1.75, 0, 0.3), 1.15, 1.7, tall, 0.35)
	pillar(Vector3(1.75, 0, 0.3), 1.15, 1.7, tall, -0.35)
	lintel(Vector3(0, tall + 0.55, 0.35), 5.2, 1.15, 2.2)
	b.paint(DARK)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, tall / 2, -0.2)), Vector3(3.0, tall, 0.6))
	b.paint(STONE.darkened(0.12), STONE_TOP)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 1.0)), Vector3(3.4, 0.24, 1.6))
	if lit:
		lantern(Vector3(1.55, tall + 0.05, 1.65))


## The lift of a whole people: a great wheel carried between two standing stones, so high
## that it shows against the sky. A winding gear at its foot and a deck in chains. The
## cable leaves along +X, `rise` per metre. Without its cog the gear shows an empty axle.
func lift(has_cog: bool, rise := 0.3, with_deck := true) -> Vector3:
	b.paint(STONE, STONE_TOP)
	plinth(4.7, 0.7, 2)
	var before := b.frame
	b.frame *= Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		b.paint(STONE, STONE_TOP)
		pillar(Vector3(side * 1.95, 0.6, 0), 1.25, 2.9, 5.5, -side * 0.75)
		# The stone that holds the axle, and the iron that holds the stone.
		b.solid(_block(Vector3(side * 1.2, 6.5, 0), Vector3(1.0, 1.0, 1.9)))
		b.paint(IRON)
		b.box(Transform3D(Basis.IDENTITY, Vector3(side * 1.2, 5.98, 0)), Vector3(1.25, 0.3, 2.35))
	b.frame = before
	# The great wheel, with the cable over it.
	b.paint(TIMBER)
	var hub := Vector3(0, 6.6, 0)
	b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), hub), 2.45, 0.5, 0.36, 14, 4)
	b.paint(IRON)
	b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), hub), 2.56, 0.2, 0.12, 14, 0)
	b.round_log(hub + Vector3(0, 0, -2.0), hub + Vector3(0, 0, 3.3), 0.4, 1.0, 6, IRON)
	b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), hub + Vector3(0, 0, 2.95)), 0.6, 0.3, 0.16, 10, 2)
	# Down to the winding gear on the side that faces the player.
	b.paint(TIMBER)
	for x: float in [-1.0, 1.0]:
		b.timber(Vector3(x, 0.6, 3.35), Vector3(x * 0.45, 3.0, 3.35), 0.34)
	b.timber(Vector3(-0.95, 2.75, 3.35), Vector3(0.95, 2.75, 3.35), 0.34)
	b.paint(IRON)
	b.round_log(Vector3(0, 2.0, 2.4), Vector3(0, 2.0, 4.0), 0.26, 1.0, 6, IRON)
	for x: float in [-0.2, 0.2]:
		b.rope(Vector3(x, 2.0, 2.95), hub + Vector3(x * 2.8, 0, 2.95), 0.05)
	if has_cog:
		b.paint(FRESH)
		b.cog(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 2.0, 3.8)), 0.85, 0.24)
	# The lever: red, so that you try it.
	b.paint(STONE, STONE_TOP)
	b.box(Transform3D(Basis.IDENTITY, Vector3(2.1, 0.85, 3.0)), Vector3(0.7, 0.5, 0.7))
	b.paint(IRON)
	b.timber(Vector3(2.1, 1.0, 3.0), Vector3(1.75, 2.15, 3.0), 0.12)
	b.paint(RED)
	b.timber(Vector3(1.8, 1.95, 3.0), Vector3(1.62, 2.5, 3.0), 0.2)
	if with_deck:
		b.frame *= Transform3D(Basis.IDENTITY, Vector3(4.9, 0.95, 0))
		lift_deck(7.9 + 4.9 * rise)
		b.frame = before
	b.paint(TIMBER)
	b.timber(Vector3(-2.6, 0.5, 3.2), Vector3(-2.6, 3.0, 3.2), 0.24)
	b.timber(Vector3(-2.75, 2.85, 3.2), Vector3(-1.85, 2.95, 3.2), 0.16)
	lantern(Vector3(-1.95, 2.88, 3.2))
	return hub + Vector3.UP * 2.5


## Hangs from the cable, `up` metres above it.
func lift_deck(up: float) -> void:
	b.paint(TIMBER)
	for z: float in [-1.4, 1.4]:
		b.timber(Vector3(-1.9, -0.2, z), Vector3(1.9, -0.2, z), 0.3)
	b.paint(GRAY_WOOD)
	b.deck(Vector3(-1.95, 0.05, 0), Vector3(1.95, 0.05, 0), 3.7)
	b.paint(TIMBER)
	for x: float in [-1.75, 1.75]:
		for z: float in [-1.65, 1.65]:
			b.timber(Vector3(x, -0.35, z), Vector3(x, 1.1, z), 0.24)
	for z: float in [-1.65, 1.65]:
		b.timber(Vector3(-1.75, 0.85, z), Vector3(1.75, 0.85, z), 0.14)
	b.paint(IRON)
	var yoke := Vector3(0, up - 1.3, 0)
	for x: float in [-1.75, 1.75]:
		for z: float in [-1.65, 1.65]:
			b.rope(Vector3(x, 1.05, z), yoke, 0.045)
	b.timber(yoke + Vector3(0, -0.1, 0), yoke + Vector3(0, 1.3, 0), 0.16)
	b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), yoke + Vector3(0, 1.35, 0)), 0.32, 0.16, 0.12, 8, 2)


## The last great door of the clan, shut. About ten dwarves high.
func great_gate() -> void:
	b.wobble = 0.03
	b.paint(STONE.darkened(0.08), STONE_TOP)
	for side: float in [-1.0, 1.0]:
		pillar(Vector3(side * 4.9, 0, 0.6), 2.7, 3.6, 11.4, -side * 0.9)
		pillar(Vector3(side * 6.9, 0, 0.2), 2.0, 2.6, 8.2, -side * 0.5)
	lintel(Vector3(0, 12.6, 0.8), 13.0, 2.6, 4.4)
	b.paint(STONE.darkened(0.42), STONE.darkened(0.3))
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 5.7, -0.5)), Vector3(8.4, 11.6, 1.2))
	# Two leaves, each one stone, with a helmet cut across both.
	for side: float in [-1.0, 1.0]:
		b.paint(STONE.darkened(0.26), STONE_TOP.darkened(0.2))
		b.box(Transform3D(Basis.IDENTITY, Vector3(side * 1.95, 5.3, 0.2)), Vector3(3.7, 11.0, 0.7))
		b.paint(STONE.darkened(0.02), STONE_TOP)
		var face := func(points: Array[Vector2]) -> void:
			var front := PackedVector3Array()
			for p in points:
				front.append(Vector3(p.x * side, p.y, 0.82))
			b.flat(front, Vector3.BACK)
			for i in front.size():
				var next := front[(i + 1) % front.size()]
				var out := (front[i] + next) / 2 - (front[0] + front[2]) / 2
				b.quad(front[i], next, next + Vector3(0, 0, -0.3), front[i] + Vector3(0, 0, -0.3), out)
		# The crown of the helmet, its brow, the cheek, and the beard below.
		face.call([Vector2(0.14, 9.6), Vector2(1.7, 8.9), Vector2(2.75, 7.3), Vector2(0.14, 7.3)] as Array[Vector2])
		face.call([Vector2(0.14, 7.0), Vector2(3.15, 7.0), Vector2(3.15, 6.3), Vector2(0.14, 6.3)] as Array[Vector2])
		face.call([Vector2(0.14, 6.0), Vector2(0.75, 6.0), Vector2(0.95, 4.4), Vector2(0.14, 4.1)] as Array[Vector2])
		face.call([Vector2(1.9, 6.0), Vector2(2.8, 6.0), Vector2(2.6, 3.4), Vector2(1.25, 3.9)] as Array[Vector2])
		face.call([Vector2(0.14, 3.75), Vector2(1.05, 3.6), Vector2(2.3, 3.0), Vector2(0.14, 0.7)] as Array[Vector2])
	b.paint(STONE.darkened(0.1), STONE_TOP)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 2.2)), Vector3(9.4, 0.5, 3.6))
	# A slope up to it, not a step: he gets stuck on steps as low as this.
	b.solid([Plane(Vector3(0, 0.95, 0.32).normalized(), Vector3(0, 0.29, 4.0)), Plane(Vector3.DOWN, 0.4), Plane(Vector3.FORWARD, Vector3(0, 0, 3.9)), Plane(Vector3.BACK, Vector3(0, 0, 5.6)),
			Plane(Vector3(1, 0, 0.3).normalized(), Vector3(5.2, 0, 4)), Plane(Vector3(-1, 0, 0.3).normalized(), Vector3(-5.2, 0, 4))])
	# Fire bowls that nobody has lit for forty-six years.
	for side: float in [-1.0, 1.0]:
		b.paint(IRON)
		b.turned([Vector2(0, 0.5), Vector2(0.9, 0.22), Vector2(1.2, 0.8), Vector2(1.6, 0.95), Vector2(1.45, 0.0)], 8, Vector3(side * 3.9, 0.2, 3.9))
	b.wobble = 0.05


## One bold span across the drop, as thin as they dared. From its left end to `to`.
func stone_bridge(to: Vector3, wide := 2.6, depth := 15.0) -> void:
	var long := to.x
	var pieces := 18
	var top := PackedVector3Array()
	var under := PackedVector3Array()
	var leg := 0.13
	for i in pieces + 1:
		var t := float(i) / pieces
		var y := to.y * t + 0.55 * sin(PI * t)
		top.append(Vector3(long * t, y, to.z * t))
		var u := clampf((t - leg) / (1.0 - 2.0 * leg), 0.0, 1.0) * 2.0 - 1.0
		var low := y - 0.8 - (depth - 0.8) * (1.0 - sqrt(maxf(1.0 - pow(absf(u), 2.6), 0.0)))
		if t <= leg or t >= 1.0 - leg:
			low = -depth
		under.append(Vector3(long * t, low, to.z * t))
	var side := Vector3(-to.z, 0, to.x).normalized() * wide / 2.0
	for i in pieces:
		b.paint(STONE, STONE_TOP)
		for s: float in [-1.0, 1.0]:
			# Wider towards the foot.
			var flare_a := side * s * (1.0 + 0.45 * (top[i].y - under[i].y) / depth)
			var flare_b := side * s * (1.0 + 0.45 * (top[i + 1].y - under[i + 1].y) / depth)
			b.quad(top[i] + side * s, top[i + 1] + side * s, under[i + 1] + flare_b, under[i] + flare_a, side * s)
			b.quad(under[i] + flare_a, under[i + 1] + flare_b, under[i + 1], under[i], Vector3.DOWN + Vector3((float(i) / pieces - 0.5) * -6.0, 0, 0))
		b.quad(top[i] - side, top[i + 1] - side, top[i + 1] + side, top[i] + side, Vector3.UP)
		# Low curbs, with some stones gone.
		for s: float in [-1.0, 1.0]:
			if rng.randf() < 0.8:
				var turned := Basis.looking_at(top[i + 1] - top[i])
				b.box(Transform3D(turned, (top[i] + top[i + 1]) / 2 + side * s * 0.88 + Vector3.UP * 0.2), Vector3(0.36, 0.55, top[i].distance_to(top[i + 1]) * 0.94))


## A stone that says somebody lived here: a ring and a few cuts, half sunk.
func waystone(tall := 2.4) -> void:
	b.paint(STONE.lightened(0.05), MOSS)
	pillar(Vector3(0, -0.2, 0), 1.0, 0.6, tall, 0.22)
	b.paint(STONE.darkened(0.45))
	for y: float in [0.55, 0.68, 0.81]:
		b.box(Transform3D(Basis(Vector3.BACK, -0.09), Vector3(0.02 + y * 0.09, tall * y, 0.30 - 0.02 * y * tall)), Vector3(0.5 - y * 0.25, 0.07, 0.06))
	b.box(Transform3D(Basis(Vector3.BACK, -0.09), Vector3(0.09, tall * 0.6, 0.27)), Vector3(0.07, tall * 0.34, 0.06))


# --- The workers' timber -------------------------------------------------------------

## The arm from the cliff: post, arm and one brace, a deck to stand on, a rope with a
## basket. `drop` is how far down it hangs.
func hoist(drop := 5.0) -> void:
	b.paint(TIMBER)
	b.timber(Vector3(-0.2, -0.5, 0), Vector3(-0.2, 3.3, 0), 0.32)
	b.timber(Vector3(-0.6, 3.05, 0), Vector3(2.9, 3.05, 0), 0.32)
	b.timber(Vector3(-0.1, 1.45, 0), Vector3(1.5, 2.95, 0), 0.24)
	for z: float in [-0.95, 0.95]:
		b.timber(Vector3(-1.2, -0.22, z), Vector3(2.1, -0.22, z), 0.26)
		b.timber(Vector3(-0.6, -1.9, z), Vector3(1.5, -0.3, z), 0.22)
	b.paint(GRAY_WOOD)
	b.deck(Vector3(-1.0, 0.0, 0), Vector3(2.0, 0.0, 0), 2.5, 0.5)
	b.paint(TIMBER)
	b.timber(Vector3(1.85, -0.3, -1.1), Vector3(1.85, 0.85, -1.1), 0.2)
	b.timber(Vector3(1.85, -0.3, 1.1), Vector3(1.85, 0.85, 1.1), 0.2)
	b.paint(IRON)
	b.box(Transform3D(Basis.IDENTITY, Vector3(-0.2, 3.05, 0)), Vector3(0.42, 0.42, 0.42))
	b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(2.65, 2.72, 0)), 0.3, 0.16, 0.12, 8, 2)
	b.paint(ROPE)
	b.rope(Vector3(2.95, 2.7, 0), Vector3(2.95, -drop + 1.35, 0), 0.05)
	b.rope(Vector3(2.35, 2.7, 0), Vector3(0.0, 0.9, 0), 0.05)
	b.frame *= Transform3D(Basis.IDENTITY, Vector3(2.95, -drop, 0))
	basket()


func basket() -> void:
	b.paint(HIDE.lightened(0.08))
	b.turned([Vector2(0, 0.0), Vector2(0, 0.55), Vector2(0.75, 0.78)], 8)
	b.paint(DARK.lightened(0.1))
	b.turned([Vector2(0.62, 0.72), Vector2(0.62, 0.0)], 8)
	b.paint(TIMBER)
	b.turned([Vector2(0.68, 0.8), Vector2(0.8, 0.86), Vector2(0.86, 0.78)], 8)
	b.turned([Vector2(0.28, 0.66), Vector2(0.38, 0.7)], 8)
	b.paint(ROPE)
	for i in 3:
		b.rope(Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3) * 0.78 + Vector3.UP * 0.8, Vector3.UP * 1.5, 0.035)


## Two long timbers, planks across, and posts with a slack rope. From the origin to `to`.
func timber_bridge(to: Vector3, wide := 2.4) -> void:
	var way := to.normalized()
	var side := way.cross(Vector3.UP).normalized() * wide / 2.0
	b.paint(BARK)
	for s: float in [-0.7, 0.7]:
		b.round_log(side * s - way * 0.8 + Vector3.DOWN * 0.42, to + side * s + way * 0.8 + Vector3.DOWN * 0.42, 0.6, 0.85)
	b.paint(GRAY_WOOD)
	# In one piece from bank to bank, trodden down into the ground at both ends.
	b.deck(-way * 1.9 + Vector3.DOWN * 0.45, -way * 0.4, wide, 0.46)
	b.deck(-way * 0.4, to + way * 0.4, wide, 0.46)
	b.deck(to + way * 0.4, to + way * 1.9 + Vector3.DOWN * 0.45, wide, 0.46)
	var posts := maxi(roundi(to.length() / 3.0), 1)
	for s: float in [-1.0, 1.0]:
		for i in posts + 1:
			var foot := to * (float(i) / posts) + side * s * 0.96
			b.paint(TIMBER)
			b.timber(foot + Vector3.DOWN * 0.5, foot + Vector3.UP * 0.95 + side * s * 0.08, 0.2)
			if i < posts:
				b.paint(ROPE)
				b.rope(foot + Vector3.UP * 0.8, to * (float(i + 1) / posts) + side * s * 0.98 + Vector3.UP * 0.8, 0.045, 0.16, 4)


## The heart of the mill: a blade taller than a troll in an open frame, no walls, no roof.
## The frame can be climbed: bench, carriage, beam, top.
func saw() -> void:
	b.paint(STONE, STONE_TOP)
	for x: float in [-3.6, 0.0, 3.6]:
		b.solid(_block(Vector3(x, 0.35, 0), Vector3(1.2, 1.1, 4.4)))
	b.paint(TIMBER)
	for z: float in [-1.35, 1.35]:
		b.timber(Vector3(-6.4, 1.05, z), Vector3(6.4, 1.05, z), 0.5, 0.42)
	b.paint(GRAY_WOOD)
	b.deck(Vector3(-6.2, 1.32, 1.0), Vector3(6.2, 1.32, 1.0), 1.3)
	b.deck(Vector3(-6.2, 1.32, -1.0), Vector3(6.2, 1.32, -1.0), 1.3)
	# The blade.
	var hub := Vector3(0.6, 1.5, 0)
	var turned := Transform3D(Basis(Vector3.UP, PI / 2), hub)
	b.paint(STEEL)
	var teeth := 20
	for i in teeth:
		var a := TAU * i / teeth
		var c := TAU * (i + 1) / teeth
		for face: float in [-0.06, 0.06]:
			var out := turned.basis * Vector3(signf(face), 0, 0)
			b.tri(turned * Vector3(face, 0, 0), turned * Vector3(face, sin(a) * 2.2, cos(a) * 2.2), turned * Vector3(face, sin(c) * 2.2, cos(c) * 2.2), out)
			b.tri(turned * Vector3(face, sin(a) * 2.2, cos(a) * 2.2), turned * Vector3(face, sin(a) * 2.55, cos(a) * 2.55), turned * Vector3(face, sin(c) * 2.2, cos(c) * 2.2), out)
	b.paint(RUST)
	b.box(turned, Vector3(0.24, 1.0, 1.0))
	b.box(turned * Transform3D(Basis(Vector3.RIGHT, PI / 4), Vector3.ZERO), Vector3(0.22, 1.0, 1.0))
	# A trunk half way through it.
	b.paint(BARK)
	b.round_log(Vector3(0.4, 2.15, 0), Vector3(-5.8, 2.15, 0), 1.45, 0.92, 8)
	b.paint(FRESH)
	for k in 3:
		b.plank(Vector3(1.6 + k * 0.2, 1.48 + k * 0.13, -0.85 + k * 0.3), Vector3(6.0 + k * 0.3, 1.48 + k * 0.13, -0.75 + k * 0.2), 0.75, 0.12)
	# The frame over it.
	b.paint(TIMBER)
	for x: float in [-1.7, 2.7]:
		for s: float in [-1.0, 1.0]:
			b.timber(Vector3(x, 0, s * 2.9), Vector3(x, 6.0, s * 1.7), 0.46)
		b.timber(Vector3(x, 5.8, -2.6), Vector3(x, 5.8, 2.6), 0.46)
		b.timber(Vector3(x, 3.5, 2.2), Vector3(x, 5.7, 0.4), 0.3)
		b.timber(Vector3(x, 3.5, -2.2), Vector3(x, 5.7, -0.4), 0.3)
	for z: float in [-1.75, 1.75]:
		b.timber(Vector3(-3.0, 6.2, z), Vector3(4.0, 6.2, z), 0.42)
	b.paint(GRAY_WOOD)
	b.deck(Vector3(-2.7, 6.45, 0), Vector3(1.5, 6.45, 0), 4.0, 0.5, 0.06)
	b.paint(IRON)
	for x: float in [-1.7, 2.7]:
		for z: float in [-1.75, 1.75]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(x, 5.95, z)), Vector3(0.55, 0.22, 0.55))
	b.rope(Vector3(1.6, 6.0, 0.9), Vector3(1.6, 3.4, 0.9), 0.045)
	b.turned([Vector2(3.0, 0.0), Vector2(3.1, 0.24), Vector2(3.4, 0.1)], 5, Vector3(1.6, 0, 0.9))


func _block(middle: Vector3, size: Vector3) -> Array[Plane]:
	var planes: Array[Plane] = []
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		planes.append(Plane((n + Vector3.UP * rng.randf_range(0.04, 0.12)).normalized(), middle + n * size / 2))
	for n: Vector3 in [Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(-1, 0, -1)]:
		planes.append(Plane(n.normalized(), middle + n * size / 2 * 0.9))
	planes.append(Plane(Vector3(rng.randf_range(-0.04, 0.04), 1, rng.randf_range(-0.04, 0.04)).normalized(), middle + Vector3.UP * size.y / 2))
	planes.append(Plane(Vector3.DOWN, middle + Vector3.DOWN * size.y / 2))
	return planes


## Turns round the X axis, with its foot in the water. The axle runs `axle` metres to +X.
func water_wheel(radius := 3.0, axle := 5.0) -> void:
	b.paint(TIMBER)
	for x: float in [-0.75, 0.75]:
		b.wheel(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), radius, 0.16, 0.34, 12, 4)
	b.paint(GRAY_WOOD)
	for i in 12:
		var turned := Transform3D(Basis(Vector3.RIGHT, TAU * i / 12), Vector3.ZERO)
		if i != 4: # One is missing.
			b.box(turned * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3.UP * (radius - 0.1)), Vector3(1.5, 0.95, 0.1))
	b.paint(BARK)
	b.round_log(Vector3(-1.6, 0, 0), Vector3(axle, 0, 0), 0.5, 1.0, 8)
	b.paint(TIMBER)
	b.cog(Transform3D(Basis.IDENTITY, Vector3(axle - 0.5, 0, 0)), 1.0, 0.26, 12)
	b.paint(STONE, MOSS)
	for x: float in [-1.55, 1.75]:
		b.solid(_block(Vector3(x, -1.7, 0), Vector3(0.9, 2.9, 1.7)))


## Trunks stacked against stakes, in steps a dwarf can climb.
func log_stack(rows := 5, long := 7.0, thick := 1.15) -> void:
	for row in rows:
		var count := rows + 1 - row
		for i in count:
			b.paint(BARK * rng.randf_range(0.85, 1.2))
			var x := (i - (count - 1) / 2.0) * thick * 1.02
			var y := thick * 0.5 + row * thick * 0.87
			# Each row lies a little further back, which makes the steps at the front.
			var front := long / 2 - row * 0.62 + rng.randf_range(-0.22, 0.22)
			b.round_log(Vector3(x, y, front), Vector3(x + rng.randf_range(-0.06, 0.06), y, -long / 2 + rng.randf_range(-0.3, 0.3)), thick * rng.randf_range(0.93, 1.03), 0.9, 8)
	b.paint(TIMBER)
	var edge := (rows + 1) * thick / 2 + 0.15
	for side: float in [-1.0, 1.0]:
		for z: float in [-long * 0.32, long * 0.26]:
			b.timber(Vector3(side * edge, -0.4, z), Vector3(side * (edge + 0.25), 2.9, z), 0.34)
	b.paint(ROPE)
	b.rope(Vector3(-edge - 0.15, 2.3, long * 0.26), Vector3(-1.6, 4.2, long * 0.2), 0.06)
	b.rope(Vector3(edge + 0.15, 2.3, long * 0.26), Vector3(1.6, 4.2, long * 0.2), 0.06)


## Trunks piled up as three steps, 3, 2 and 1 m high, with boards on top to stand on. The high
## end is at the origin, the steps go down towards +Z, and the trunks lie along X.
func log_steps(long := 6.0) -> void:
	const DEEP: Array[float] = [7.0, 5.0, 3.0]
	for row in 3:
		var count := roundi(DEEP[row] / 1.0)
		for i in count:
			var z := (i + 0.5) * DEEP[row] / count
			var way := 1.0 if rng.randf() < 0.5 else -1.0
			var out := long / 2.0 + rng.randf_range(-0.05, 0.22)
			b.paint(BARK * rng.randf_range(0.85, 1.2))
			b.round_log(Vector3(-out * way, row + 0.45, z), Vector3(out * way, row + 0.45, z), 0.98, 0.94, 8)
		var from: float = DEEP[row + 1] if row < 2 else 0.0
		b.paint(GRAY_WOOD)
		b.deck(Vector3(0, row + 1.0, from + 0.04), Vector3(0, row + 1.0, DEEP[row] - 0.1), long - 0.5, 0.5)
	b.paint(TIMBER)
	for side: float in [-1.0, 1.0]:
		b.timber(Vector3(side * long * 0.3, -0.4, 7.2), Vector3(side * long * 0.3, 0.8, 7.35), 0.3)


## The frame of the saw to measure: a floor of 8 x 6 m, 1 m high, and over its back edge (-Z) a
## gallery at 3 m. The origin is on the ground under the middle of the floor.
func saw_floor() -> void:
	b.paint(STONE, STONE_TOP)
	for x: float in [-3.4, 0.0, 3.4]:
		for z: float in [-2.4, 2.4]:
			b.solid(_block(Vector3(x, 0.2, z), Vector3(0.9, 1.0, 0.9)))
	b.paint(TIMBER)
	for z: float in [-2.6, 0.0, 2.6]:
		b.timber(Vector3(-4.1, 0.77, z), Vector3(4.1, 0.77, z), 0.3)
	b.paint(GRAY_WOOD)
	b.deck(Vector3(-4.0, 1.0, 0), Vector3(4.0, 1.0, 0), 6.0, 0.5)
	b.paint(TIMBER)
	for x: float in [-3.8, 0.0, 3.8]:
		for z: float in [-3.25, -0.95]:
			b.timber(Vector3(x, -0.3 if z < -3.0 else 0.95, z), Vector3(x, 2.7, z), 0.34)
		b.timber(Vector3(x, 2.72, -3.55), Vector3(x, 2.72, -0.6), 0.34)
		b.timber(Vector3(x, 1.75, -3.2), Vector3(x, 2.65, -2.3), 0.2)
	for z: float in [-3.0, -1.2]:
		b.timber(Vector3(-4.1, 2.8, z), Vector3(4.1, 2.8, z), 0.22)
	b.paint(GRAY_WOOD)
	b.deck(Vector3(-4.0, 3.0, -2.1), Vector3(4.0, 3.0, -2.1), 2.4, 0.5)
	b.paint(IRON)
	for x: float in [-3.8, 0.0, 3.8]:
		b.box(Transform3D(Basis.IDENTITY, Vector3(x, 2.4, -0.95)), Vector3(0.42, 0.16, 0.42))


## The bench with the great blade, 1 m high and 4.4 m long along X. For the floor above, or
## anywhere.
func saw_bench() -> void:
	b.paint(TIMBER)
	for x: float in [-1.9, 1.9]:
		for z: float in [-0.5, 0.5]:
			b.timber(Vector3(x, 0, z), Vector3(x, 0.8, z), 0.28)
	for z: float in [-0.5, 0.5]:
		b.timber(Vector3(-2.2, 0.8, z), Vector3(2.2, 0.8, z), 0.28)
	b.paint(GRAY_WOOD)
	b.plank(Vector3(-2.2, 1.0, 0.42), Vector3(2.2, 1.0, 0.42), 0.6, 0.08)
	b.plank(Vector3(-2.2, 1.0, -0.42), Vector3(2.2, 1.0, -0.42), 0.6, 0.08)
	_blade(Vector3(0.3, 1.0, 0), 1.0)
	b.paint(BARK)
	b.round_log(Vector3(0.1, 1.32, 0), Vector3(-2.7, 1.32, 0), 0.7, 0.94, 8)


## Round the Z axis, so that it cuts along X.
func _blade(hub: Vector3, radius: float) -> void:
	b.paint(STEEL)
	var teeth := 18
	for i in teeth:
		var a := TAU * i / teeth
		var c := TAU * (i + 1) / teeth
		for face: float in [-0.04, 0.04]:
			var p := hub + Vector3(cos(a) * radius * 0.87, sin(a) * radius * 0.87, face)
			var q := hub + Vector3(cos(c) * radius * 0.87, sin(c) * radius * 0.87, face)
			b.tri(hub + Vector3(0, 0, face), p, q, Vector3(0, 0, face))
			b.tri(p, hub + Vector3(cos(a) * radius, sin(a) * radius, face), q, Vector3(0, 0, face))
	b.paint(RUST)
	b.box(Transform3D(Basis.IDENTITY, hub), Vector3(0.3, 0.3, 0.2))


## Two sloping rails with a stop, for trunks that are to roll off towards +Z. Place the trunks,
## made with rack_log(), by rack_place().
func rack(long := 3.5) -> void:
	b.paint(TIMBER)
	for x: float in [-long * 0.3, long * 0.3]:
		b.timber(Vector3(x, 1.75, -2.0), Vector3(x, 0.95, 2.0), 0.24)
		b.timber(Vector3(x, -0.3, -1.8), Vector3(x, 1.7, -1.8), 0.28)
		b.timber(Vector3(x, -0.3, 1.5), Vector3(x, 1.0, 1.5), 0.28)
		b.timber(Vector3(x, 0.1, 1.4), Vector3(x, 1.35, -1.4), 0.16)
	b.timber(Vector3(-long * 0.45, 0.5, 1.5), Vector3(long * 0.45, 0.5, 1.5), 0.2)
	b.paint(RED)
	b.timber(Vector3(long * 0.3 + 0.24, 0.75, 1.85), Vector3(long * 0.3 + 0.24, 1.75, 1.85), 0.12)


## Where trunk `i` lies, 0 the first to go, up to 5.
static func rack_place(i: int) -> Vector3:
	return Vector3(0, 1.38 + i * 0.128, 1.35 - i * 0.64)


## One trunk along X, with its middle at the origin.
func rack_log(long := 3.5, thick := 0.6) -> void:
	b.paint(BARK * rng.randf_range(0.85, 1.2))
	b.round_log(Vector3(-long / 2, 0, 0), Vector3(long / 2, 0, 0), thick, 0.96, 9)


# --- The old cable lift: worn out, mended with whatever there was ------------------------
#
# Made in parts, for TileKit.piece(): each has its origin where it turns or hangs, and the cable
# runs along Z.

## How high the cable runs over the foot of a station, how far under it the platform's deck
## hangs, and the axle of the great wheel over the foot.
const CABLE := 8.6
const HANGS := 4.6
const BIG_AXLE := Vector3(0, 10.1, 0)
## The middle of the gear's pin over its foot. A cog goes on it, facing +Z.
const PIN := Vector3(0, 1.35, 0.55)


## 4.4 m wide and 4.6 m along the cable. The origin is in the middle of the deck's top.
func ski_platform() -> void:
	b.paint(TIMBER)
	for x: float in [-1.75, 0.1, 1.7]:
		b.timber(Vector3(x, -0.22, -2.25), Vector3(x, -0.22, 2.25), 0.26)
	# Boards of every kind.
	var z := -2.3
	while z < 2.25:
		var board: float = minf([0.36, 0.44, 0.52][rng.randi() % 3], 2.3 - z)
		b.paint([GRAY_WOOD, GRAY_WOOD, GRAY_WOOD.darkened(0.12), TIMBER, FRESH.darkened(0.12)][rng.randi() % 5])
		b.box(Transform3D(Basis(UP, rng.randf_range(-0.02, 0.02)), Vector3(rng.randf_range(-0.05, 0.05), -0.045, z + board / 2)), Vector3(4.4, 0.09, board * 0.93))
		z += board
	# Patches nailed over, thin enough to walk on.
	b.paint(FRESH.darkened(0.05))
	b.box(Transform3D(Basis(UP, 0.35), Vector3(-0.8, 0.012, 0.7)), Vector3(1.3, 0.035, 0.34))
	b.paint(RUST)
	b.box(Transform3D(Basis(UP, -0.2), Vector3(1.05, 0.012, -1.1)), Vector3(0.8, 0.03, 0.6))
	for side: float in [-1.0, 1.0]:
		b.paint(TIMBER)
		for end: float in [-1.0, 1.0]:
			b.timber(Vector3(side * 2.08, -0.4, end * 2.05), Vector3(side * 2.08, 1.55, end * 2.05), 0.2)
		b.timber(Vector3(side * 2.08, -0.3, 0.1), Vector3(side * (2.08 + 0.05), 1.2, 0.02), 0.16)
		b.paint(GRAY_WOOD if side < 0.0 else POLE)
		b.timber(Vector3(side * 2.1, 1.14, -2.2), Vector3(side * 2.1, 1.2, 2.2), 0.13)
	# One rail is whole, the other has broken and been tied.
	b.paint(GRAY_WOOD)
	b.timber(Vector3(-2.1, 0.62, -2.15), Vector3(-2.1, 0.58, 2.15), 0.11)
	b.timber(Vector3(2.1, 0.62, -2.15), Vector3(2.1, 0.5, 0.35), 0.11)
	b.timber(Vector3(2.0, 0.34, -0.1), Vector3(2.0, 0.66, 2.15), 0.11)
	b.paint(ROPE)
	for turn in 3:
		b.wheel(Transform3D(Basis(UP, PI / 2), Vector3(2.05, 0.48, 0.02 + turn * 0.09)), 0.19, 0.06, 0.05, 6, 0)
	# Up to the yoke: three chains, and a rope for the one that went.
	var yoke := Vector3(0, HANGS - 0.75, 0)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var tied := side > 0.0 and end > 0.0
			b.paint(ROPE if tied else IRON)
			b.rope(Vector3(side * 2.08, 1.45, end * 2.05), yoke + Vector3(side * 0.12, 0, end * 0.7), 0.065 if tied else 0.045, 0.05 if tied else 0.0, 4 if tied else 1)
	b.paint(RUST)
	b.timber(yoke + Vector3(0, 0, -0.95), yoke + Vector3(0, 0, 0.95), 0.2)
	b.timber(yoke, Vector3(0, HANGS - 0.3, 0), 0.14)
	# A bucket of bolts, for the next time.
	b.paint(IRON)
	b.turned([Vector2(0.0, 0.0), Vector2(0.0, 0.17), Vector2(0.36, 0.22), Vector2(0.36, 0.17), Vector2(0.2, 0.0)], 7, Vector3(-1.72, 0, -1.68))


## Two wheels that run on the cable. The origin is on the cable.
func ski_trolley() -> void:
	for end: float in [-1.0, 1.0]:
		var hub := Vector3(0, 0.34, end * 0.55)
		b.paint(IRON if end < 0.0 else TIMBER)
		b.wheel(Transform3D(Basis.IDENTITY, hub), 0.32, 0.16, 0.1, 10, 2)
		b.paint(RUST)
		b.round_log(hub - Vector3.RIGHT * 0.26, hub + Vector3.RIGHT * 0.26, 0.12, 1.0, 6)
	b.paint(RUST)
	for x: float in [-0.2, 0.2]:
		b.timber(Vector3(x, 0.34, -0.72), Vector3(x, 0.34, 0.72), 0.09, 0.2)
		b.timber(Vector3(x, 0.3, 0), Vector3(x * 0.4, -0.42, 0), 0.09, 0.16)


## Legs, beam, a patched roof and a ladder that leads nowhere any more. The platform passes
## between the legs, and x within 3.6 m is free up to the cable. `leaning` is the lower one,
## which has begun to go and is held up by props on its +X side.
func ski_station(leaning := false) -> void:
	var tilt := 0.75 if leaning else 0.12
	var before := b.wobble
	b.paint(STONE, STONE_TOP)
	var feet: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var foot := Vector3(side * 4.6 - (tilt if side > 0.0 else 0.0) * 0.5, 0, end * 1.5)
			feet.append(foot)
			b.solid(_block(foot + UP * 0.1, Vector3(1.0, 1.0, 1.0)))
	var tops: Array[Vector3] = []
	for i in 4:
		var side := -1.0 if i < 2 else 1.0
		var top := Vector3(side * 4.0 + tilt, 10.0 - (0.25 if leaning and side > 0.0 else 0.0), (-1.0 if i % 2 == 0 else 1.0) * 0.55)
		tops.append(top)
		b.paint(TIMBER if i != 1 else GRAY_WOOD)
		b.timber(feet[i] + UP * 0.4, top, 0.42, 0.0, 0.85)
	for i: int in [0, 2]:
		# Rungs and braces between the two legs of each side.
		b.paint(TIMBER)
		b.timber(feet[i].lerp(tops[i], 0.3), feet[i + 1].lerp(tops[i + 1], 0.55), 0.2)
		b.paint(GRAY_WOOD)
		b.timber(feet[i].lerp(tops[i], 0.62) , feet[i + 1].lerp(tops[i + 1], 0.62), 0.24)
		if i == 0:
			for k in 9:
				if k != 5:
					b.timber(feet[0].lerp(tops[0], 0.1 + k * 0.058) + Vector3(-0.1, 0, -0.1), feet[1].lerp(tops[1], 0.1 + k * 0.058) + Vector3(-0.1, rng.randf_range(-0.1, 0.1), 0.1), 0.09)
	# The beams that carry the wheel's axle, one of them split and strapped.
	for end in 2:
		var a := tops[end] + Vector3(-0.6, 0.1, 0)
		var c := tops[end + 2] + Vector3(0.6, 0.1, 0)
		b.paint(TIMBER)
		b.timber(a, c, 0.44)
		b.paint(RUST)
		for t: float in ([0.3, 0.36] if end == 0 else [0.62]):
			b.box(Transform3D(Basis.IDENTITY, a.lerp(c, t)), Vector3(0.12, 0.54, 0.54))
		b.paint(IRON)
		b.box(Transform3D(Basis.IDENTITY, Vector3(-0.42, 10.1, tops[end].z)), Vector3(0.24, 0.62, 0.6))
		b.box(Transform3D(Basis.IDENTITY, Vector3(0.42, 10.1, tops[end].z)), Vector3(0.24, 0.62, 0.6))
	for x: float in [-0.42, 0.42]:
		b.box(Transform3D(Basis.IDENTITY, Vector3(x, 10.1, 0)), Vector3(0.2, 0.34, 1.5))
	# What is left of a roof.
	var ridge := 12.6
	b.paint(POLE)
	for x: float in [-2.6 + tilt, 2.6 + tilt]:
		b.timber(Vector3(x, 10.2, -0.55), Vector3(x + tilt * 0.2, ridge, 0), 0.18)
		b.timber(Vector3(x, 10.2, 0.55), Vector3(x + tilt * 0.2, ridge - 0.05, 0), 0.18)
	b.timber(Vector3(-3.3 + tilt, ridge + 0.08, 0), Vector3(3.3 + tilt, ridge - 0.12, 0), 0.2)
	for way: float in [-1.0, 1.0]:
		for i in 13:
			if (way > 0.0 and i in [4, 5, 9]) or (way < 0.0 and i == 7):
				continue
			var x := -3.0 + i * 0.5 + tilt
			b.paint([GRAY_WOOD, GRAY_WOOD.darkened(0.1), TIMBER][rng.randi() % 3])
			b.plank(Vector3(x, ridge + 0.2, way * -0.05), Vector3(x + rng.randf_range(-0.12, 0.12), ridge - rng.randf_range(1.15, 1.45), way * 1.75), 0.44, 0.06)
	if leaning:
		b.paint(BARK)
		b.round_log(Vector3(8.4, -0.3, 1.4), tops[3].lerp(feet[3], 0.22) + Vector3(0.2, 0, 0), 0.36, 0.8, 7)
		b.round_log(Vector3(7.7, -0.3, -1.6), tops[2].lerp(feet[2], 0.38) + Vector3(0.2, 0, 0), 0.32, 0.8, 7)
		b.paint(ROPE)
		b.rope(tops[0] + Vector3(-0.3, 0, 0), Vector3(-8.6, 0.1, -1.0), 0.05, 0.12, 5)
		b.paint(TIMBER)
		b.timber(Vector3(-8.7, -0.5, -1.0), Vector3(-8.9, 0.7, -1.0), 0.22)
	lantern(tops[1].lerp(feet[1], 0.62) + Vector3(0.45, 0, 0.3))
	b.paint(TIMBER)
	b.timber(tops[1].lerp(feet[1], 0.62) + Vector3(-0.1, 0.05, 0.3), tops[1].lerp(feet[1], 0.62) + Vector3(0.55, 0.05, 0.3), 0.12)
	b.wobble = before


## The great wheel, 1.5 m in radius, with its axle through the origin along X. Two spokes are not
## the ones it was born with, and a piece of the rim is gone.
func ski_wheel() -> void:
	b.paint(TIMBER)
	var at := Transform3D.IDENTITY
	var pieces := 12
	for i in pieces:
		var t := Transform3D(Basis(Vector3.RIGHT, TAU * i / pieces), Vector3.ZERO)
		var half := 1.5 * sin(PI / pieces) * 1.02
		b.paint(GRAY_WOOD if i in [3, 4] else TIMBER)
		b.box(t * Transform3D(Basis.IDENTITY, UP * 1.33), Vector3(0.24, 0.2 if i != 7 else 0.12, half * 1.9))
		if i != 7:
			b.paint(RUST)
			b.box(t * Transform3D(Basis.IDENTITY, UP * 1.45), Vector3(0.34, 0.06, half * 2.0))
	for i in 3:
		b.paint([TIMBER, GRAY_WOOD, TIMBER][i])
		b.timber(at * Vector3(0, cos(PI * i / 3) * 1.27, sin(PI * i / 3) * 1.27), at * Vector3(0, -cos(PI * i / 3) * 1.27, -sin(PI * i / 3) * 1.27), 0.17)
	b.paint(IRON)
	b.round_log(Vector3(-0.62, 0, 0), Vector3(0.62, 0, 0), 0.2, 1.0, 8)
	b.box(Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3.ZERO), Vector3(0.3, 0.42, 0.42))
	b.paint(ROPE)
	b.wheel(Transform3D(Basis.IDENTITY, Vector3(0, cos(PI / 3) * 0.8, sin(PI / 3) * 0.8)), 0.17, 0.2, 0.05, 6, 0)


## A stand at chest height with a bare red pin along +Z, where the cog belongs. PIN is where the
## pin leaves the stand, and it sticks out 1.2 m from there.
func ski_gear() -> void:
	b.paint(STONE, STONE_TOP)
	b.solid(_block(Vector3(0, 0.05, 0), Vector3(1.7, 0.7, 1.1)))
	b.paint(TIMBER)
	for x: float in [-1.0, 1.0]:
		b.timber(Vector3(x * 0.62, 0.3, 0), Vector3(x * 0.3, 1.95, 0), 0.26)
	b.timber(Vector3(-0.62, 1.88, 0.02), Vector3(0.66, 1.94, 0.02), 0.24)
	b.paint(IRON)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, PIN.y, 0.1)), Vector3(0.62, 0.42, 0.72))
	b.paint(RED)
	b.round_log(PIN - Vector3(0, 0, 0.1), PIN + Vector3(0, 0, 1.2), 0.2, 0.92, 8)


## What is left of a tree, with its roots. About as wide as he is tall at size 1.
func stump(size := 1.0) -> void:
	var tall := 0.62 * size
	b.paint(BARK)
	b.round_log(Vector3(0, -0.2, 0), Vector3(rng.randf_range(-0.05, 0.05), tall, 0), 1.15 * size, 0.88, 8)
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5 + rng.randf_range(-0.25, 0.25))
		b.round_log(out * 0.3 * size + Vector3.UP * 0.32 * size, out * rng.randf_range(0.85, 1.1) * size - Vector3.UP * 0.1, 0.4 * size, 0.45, 5)


## A trunk on the ground along X, with the stubs of its boughs.
func fallen_log(long := 5.0, thick := 0.9) -> void:
	b.paint(BARK)
	b.round_log(Vector3(-long / 2, thick * 0.42, 0), Vector3(long / 2, thick * 0.36, 0.1), thick, 0.8, 8)
	for i in 3:
		var foot := Vector3(long * (i * 0.27 - 0.2), thick * 0.55, 0.04)
		b.round_log(foot, foot + Vector3(0.25, rng.randf_range(0.3, 0.65), [0.5, -0.6, 0.15][i]) * 1.1, 0.2, 0.7, 5)


## An old crane. The arm points to +X and reaches `arm` metres out. Gives the place of the
## hook, `load_down` under its tip. The load can be left out, and made by crane_load() as a
## piece of its own.
func crane(load_down := 5.0, arm := 6.6, loaded := true) -> Vector3:
	b.paint(STONE, STONE_TOP)
	plinth(1.9, 0.6, 1)
	b.paint(TIMBER)
	b.timber(Vector3(0, 0.3, 0), Vector3(0, 7.3, 0), 0.62, 0.0, 0.8)
	for turn in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 4 + PI / 4)
		b.timber(out * 1.35 + Vector3.UP * 0.5, Vector3.UP * 2.3, 0.28)
	var tip := Vector3(arm, 5.6 + arm * 0.3, 0)
	b.timber(Vector3(-2.7, 5.2, 0), tip, 0.46, 0.0, 0.75)
	b.timber(Vector3(0, 3.4, 0), Vector3(-2.7, 5.2, 0).lerp(tip, (2.7 + arm * 0.5) / (2.7 + arm)) - UP * 0.12, 0.32)
	b.paint(ROPE)
	b.rope(Vector3(0, 7.2, 0), tip + Vector3(-0.3, 0.26, 0), 0.05)
	b.rope(Vector3(0, 7.2, 0), Vector3(-2.5, 5.45, 0), 0.05)
	# A stone in a cradle for a weight.
	b.paint(STONE, STONE_TOP)
	b.solid(_block(Vector3(-2.45, 3.9, 0), Vector3(1.4, 1.3, 1.3)))
	b.paint(IRON)
	b.box(Transform3D(Basis.IDENTITY, Vector3(-2.45, 3.9, 0)), Vector3(0.26, 1.42, 1.42))
	b.rope(Vector3(-2.45, 5.25, 0), Vector3(-2.45, 4.5, 0), 0.06)
	b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), tip + Vector3(-0.1, -0.35, 0)), 0.34, 0.18, 0.14, 8, 2)
	b.paint(ROPE)
	var hook := tip + Vector3(0.24, -load_down, 0)
	b.rope(tip + Vector3(0.24, -0.35, 0), hook, 0.055)
	b.paint(IRON)
	b.box(Transform3D(Basis.IDENTITY, hook), Vector3(0.14, 0.3, 0.2))
	if loaded:
		crane_load(hook)
	return hook


## A trunk in two slings. The origin is the hook.
func crane_load(hook := Vector3.ZERO) -> void:
	b.paint(ROPE)
	for z: float in [-1.0, 1.0]:
		b.rope(hook, hook + Vector3(0, -1.15, z), 0.045)
		b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), hook + Vector3(0, -1.55, z)), 0.5, 0.1, 0.06, 8, 0)
	b.paint(BARK)
	b.round_log(hook + Vector3(0.15, -1.6, -2.4), hook + Vector3(-0.1, -1.45, 2.3), 0.85, 0.9, 8)


## Where his climbing gear hangs, and the workbench.
func tool_post() -> void:
	b.paint(TIMBER)
	b.timber(Vector3(0, -0.4, 0), Vector3(0.06, 2.1, 0), 0.3)
	b.timber(Vector3(-0.75, 1.75, 0.08), Vector3(0.85, 1.8, 0.08), 0.18)
	b.paint(ROPE)
	b.wheel(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.55, 1.3, 0.2)), 0.36, 0.22, 0.12, 9, 0)
	b.paint(FRESH)
	b.timber(Vector3(0.55, 1.75, 0.22), Vector3(0.6, 0.95, 0.24), 0.08)
	b.paint(IRON)
	b.timber(Vector3(0.3, 1.0, 0.24), Vector3(0.9, 0.96, 0.24), 0.2)
	for i in 3:
		b.timber(Vector3(0.12 + i * 0.1, 1.72, 0.22), Vector3(0.12 + i * 0.1, 1.38, 0.22), 0.045)
	lantern(Vector3(-0.72, 1.7, 0.1) + Vector3(-0.1, 0, 0.0))


func workbench() -> void:
	b.paint(STONE, STONE_TOP)
	b.solid(_block(Vector3(-0.95, 0.25, 0), Vector3(0.5, 1.0, 0.9)))
	b.solid(_block(Vector3(0.95, 0.25, 0), Vector3(0.5, 1.0, 0.9)))
	b.paint(FRESH.darkened(0.12))
	b.round_log(Vector3(-1.6, 0.86, 0), Vector3(1.6, 0.86, 0), 0.34, 1.0, 6)
	b.plank(Vector3(-1.55, 1.02, 0), Vector3(1.55, 1.02, 0), 1.0, 0.16)
	b.paint(IRON)
	b.timber(Vector3(0.5, 1.2, 0), Vector3(1.25, 1.2, 0), 0.3, 0.28, 0.7)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.75, 1.08, 0)), Vector3(0.3, 0.14, 0.24))


func campfire() -> void:
	b.paint(STONE.darkened(0.15), STONE_TOP)
	for i in 8:
		b.stone(Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8) * 0.75 + Vector3.UP * 0.1, Vector3(0.24, 0.2, 0.22), 6)
	b.paint(BARK.darkened(0.3))
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3 + 0.4)
		b.round_log(out * 0.62 + Vector3.UP * 0.08, -out * 0.1 + Vector3.UP * 0.5, 0.16, 0.8, 5)
	glow.paint(Color(1.0, 0.45, 0.12))
	glow.turned([Vector2(0.05, 0.3), Vector2(0.35, 0.26), Vector2(1.0, 0.0)], 5)
	glow.paint(AMBER)
	glow.turned([Vector2(0.05, 0.36), Vector2(0.2, 0.3), Vector2(0.6, 0.0)], 4, Vector3(0.12, 0, 0.1))
	b.paint(BARK)
	b.round_log(Vector3(-1.2, 0.26, 1.55), Vector3(1.0, 0.26, 1.75), 0.56, 0.95, 7)


func boat() -> void:
	var line: Array[Vector3] = [Vector3(0, 0.95, -2.5), Vector3(0.75, 0.72, -1.5), Vector3(1.0, 0.62, 0), Vector3(0.9, 0.66, 1.4), Vector3(0.62, 0.74, 2.2)]
	for side: float in [-1.0, 1.0]:
		for i in line.size() - 1:
			var a := line[i] * Vector3(side, 1, 1)
			var c := line[i + 1] * Vector3(side, 1, 1)
			var low_a := Vector3(a.x * 0.5, 0.1 if i > 0 else 0.25, a.z * 0.9)
			var low_c := Vector3(c.x * 0.5, 0.1, c.z * 0.9)
			b.paint(TIMBER)
			b.quad(a, c, low_c, low_a, Vector3(side, -0.3, 0))
			b.quad(low_a, low_c, low_c * Vector3(0, 1, 1), low_a * Vector3(0, 1, 1), Vector3.DOWN)
			b.paint(GRAY_WOOD.darkened(0.25))
			# The inside, a board's thickness away.
			var thin := Vector3(-side, 0.6, 0) * 0.05
			b.quad(a + thin, c + thin, low_c + thin, low_a + thin, Vector3(-side, 0.3, 0))
			b.quad(low_a + thin, low_c + thin, low_c * Vector3(0, 1, 1) + UP * 0.03, low_a * Vector3(0, 1, 1) + UP * 0.03, Vector3.UP)
			b.paint(GRAY_WOOD)
			b.timber(a, c, 0.14)
	b.paint(TIMBER)
	b.quad(Vector3(0.62, 0.74, 2.2), Vector3(-0.62, 0.74, 2.2), Vector3(-0.31, 0.1, 1.98), Vector3(0.31, 0.1, 1.98), Vector3.BACK)
	b.quad(Vector3(0.6, 0.74, 2.14), Vector3(-0.6, 0.74, 2.14), Vector3(-0.31, 0.12, 1.92), Vector3(0.31, 0.12, 1.92), Vector3.FORWARD)
	b.paint(GRAY_WOOD)
	for z: float in [-0.6, 1.0]:
		b.plank(Vector3(-0.9, 0.52, z), Vector3(0.9, 0.52, z), 0.36)
	b.timber(Vector3(0.75, 0.75, -1.0), Vector3(1.75, 0.15, 1.6), 0.08)
	b.plank(Vector3(1.62, 0.27, 1.25), Vector3(1.95, 0.06, 2.1), 0.3)


# --- Goblins -------------------------------------------------------------------------

func _crooked(foot: Vector3, top: Vector3, thick: float) -> void:
	var knee := foot.lerp(top, rng.randf_range(0.35, 0.65)) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * thick * 0.8
	b.paint(POLE * rng.randf_range(0.8, 1.2))
	b.round_log(foot, knee, thick, 0.85, 5, POLE.lightened(0.2))
	b.round_log(knee, top, thick * 0.85, 0.6, 5, POLE.lightened(0.2))


## Sharpened poles along X, `long` metres, with a hole to squeeze through at `gap`.
func palisade(long: float, gap := -1.0) -> void:
	var x := 0.0
	while x < long:
		if gap < 0.0 or absf(x - gap) > 0.95:
			var tall := rng.randf_range(2.3, 3.7)
			var thick := rng.randf_range(0.26, 0.4)
			var foot := Vector3(x, -0.6, rng.randf_range(-0.12, 0.12))
			var top := foot + Vector3(rng.randf_range(-0.35, 0.35), tall, rng.randf_range(-0.1, 0.45))
			_crooked(foot, top, thick)
			b.paint(FRESH.darkened(0.15))
			b.round_log(top - (top - foot).normalized() * 0.04, top + (top - foot).normalized() * 0.55, thick * 0.55, 0.05, 5)
		x += rng.randf_range(0.36, 0.55)
	for y: float in [0.8, 1.7]:
		if gap < 0.0:
			_crooked(Vector3(-0.2, y, 0.25), Vector3(long + 0.2, y + 0.3, 0.3), 0.18)
		else:
			_crooked(Vector3(-0.2, y, 0.25), Vector3(gap - 0.8, y + 0.2, 0.3), 0.18)
			_crooked(Vector3(gap + 0.8, y + 0.1, 0.25), Vector3(long + 0.2, y, 0.3), 0.18)
	if gap >= 0.0:
		_crooked(Vector3(gap - 1.05, -0.5, 0.1), Vector3(gap - 0.75, 3.6, 0.1), 0.42)
		_crooked(Vector3(gap + 1.05, -0.5, 0.1), Vector3(gap + 0.8, 3.9, 0.1), 0.42)
		_crooked(Vector3(gap - 1.5, 3.2, 0.1), Vector3(gap + 1.6, 3.4, 0.1), 0.3)
		skull(Vector3(gap, 3.45, 0.35), 1.5)


func skull(middle: Vector3, size := 1.0) -> void:
	b.paint(BONE)
	b.stone(middle, Vector3(0.24, 0.24, 0.28) * size, 8)
	b.box(Transform3D(Basis.IDENTITY, middle + Vector3(0, -0.2, 0.12) * size), Vector3(0.26, 0.16, 0.26) * size)
	b.paint(DARK)
	for x: float in [-0.1, 0.1]:
		b.box(Transform3D(Basis.IDENTITY, middle + Vector3(x, 0.0, 0.235) * size), Vector3(0.1, 0.11, 0.08) * size)
	b.paint(BONE.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		b.round_log(middle + Vector3(side * 0.2, 0.1, 0) * size, middle + Vector3(side * 0.55, 0.2, 0.05) * size, 0.12 * size, 0.7, 5)
		b.round_log(middle + Vector3(side * 0.55, 0.2, 0.05) * size, middle + Vector3(side * 0.66, 0.55, 0.15) * size, 0.085 * size, 0.1, 5)


## Hangs on a cliff: a floor on crooked props and a skin thrown over three poles. The
## rock is behind it, at -Z.
func perch() -> void:
	b.paint(GRAY_WOOD.darkened(0.12))
	b.deck(Vector3(-2.0, 0, 0), Vector3(2.0, -0.12, 0), 3.0, 0.4, 0.05)
	for x: float in [-1.7, 0.1, 1.6]:
		_crooked(Vector3(x * 0.8, -3.0, -1.6), Vector3(x, -0.1, 1.2), 0.24)
	_crooked(Vector3(-2.2, -0.15, 1.1), Vector3(2.3, -0.25, 1.2), 0.24)
	hut()


## The skin by itself, to stand on the ground. Open behind, so put it against something.
func hut() -> void:
	var peak := Vector3(0.25, 3.3, -0.5)
	var feet: Array[Vector3] = [Vector3(-1.75, 0, -1.3), Vector3(-1.45, 0, 0.95), Vector3(0.0, 0, 1.25), Vector3(1.35, 0, 0.95), Vector3(1.7, 0, -1.3)]
	for i in feet.size() - 1:
		var tops := [peak + (feet[i] - peak) * 0.08, peak + (feet[i + 1] - peak) * 0.08]
		b.paint(HIDE * [1.0, 0.82, 1.12, 0.92][i])
		if i == 1:
			# The way in: the skin is folded aside.
			b.quad(tops[0], tops[1], feet[i].lerp(peak, 0.5).lerp(feet[i + 1].lerp(peak, 0.5), 0.75), feet[i].lerp(peak, 0.55), Vector3(-0.5, 0.4, 1))
			b.paint(DARK)
			b.quad(feet[i], feet[i + 1], feet[i + 1].lerp(peak, 0.55), feet[i].lerp(peak, 0.55), Vector3(-0.3, 0.2, 1))
		else:
			b.quad(tops[0], tops[1], feet[i + 1] + Vector3(0, 0.15, 0.08), feet[i] + Vector3(0, 0.05, 0.08), feet[i] + feet[i + 1] - Vector3(0, 0, 1) + Vector3(0, 1.5, 0))
	for i in feet.size():
		_crooked(feet[i], peak + (peak - feet[i]).normalized() * rng.randf_range(0.4, 0.9), 0.13)
	b.paint(HIDE.darkened(0.3))
	b.box(Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0.95, 1.3, 0.72)), Vector3(0.6, 0.5, 0.12))
	skull(Vector3(-1.9, 0.5, 1.35), 0.8)


## A hole in the foot of a rock where they come out, framed with what they had. The rock is
## behind it, at -Z.
func burrow_mouth(wide := 2.0, tall := 1.7) -> void:
	b.paint(DARK)
	var edge := PackedVector3Array()
	for i in 9:
		var a := PI * i / 8.0
		edge.append(Vector3(cos(a) * wide * 0.5, -0.2 + sin(a) * (tall + 0.2), 0.35))
	b.flat(edge, Vector3.BACK)
	b.paint(EARTH, EARTH.lightened(0.05))
	for i in 9:
		var a := PI * i / 8.0
		var out := Vector3(cos(a) * (wide * 0.5 + 0.3), -0.1 + sin(a) * (tall + 0.4), 0.2)
		b.stone(out, Vector3(rng.randf_range(0.42, 0.6), rng.randf_range(0.36, 0.5), 0.75), 8)
	for side: float in [-1.0, 1.0]:
		_crooked(Vector3(side * wide * 0.52, -0.4, 0.85), Vector3(side * wide * 0.36, tall + 0.5, 0.75), 0.22)
	_crooked(Vector3(-wide * 0.72, tall + 0.1, 0.9), Vector3(wide * 0.75, tall + 0.32, 0.9), 0.24)
	skull(Vector3(wide * 0.12, tall + 0.42, 1.0), 0.75)


## Slack ropes with stolen planks, from the origin to `to`.
func gangway(to: Vector3) -> void:
	var side := to.cross(Vector3.UP).normalized() * 0.6
	var count := roundi(to.length() / 0.5)
	for i in count:
		var t := (i + 0.5) / count
		if rng.randf() < 0.17:
			continue
		var p := to * t + Vector3.DOWN * 3.0 * t * (1.0 - t)
		b.paint((GRAY_WOOD if rng.randf() < 0.7 else FRESH.darkened(0.2)) * rng.randf_range(0.8, 1.05))
		var tilt := Vector3.UP * rng.randf_range(-0.08, 0.08)
		b.plank(p - side * rng.randf_range(0.9, 1.25) + tilt, p + side * rng.randf_range(0.9, 1.25) - tilt, 0.36)
	b.paint(ROPE.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		b.rope(side * s, to + side * s, 0.05, 0.78, 8)
		b.rope(side * s * 1.2 + Vector3.UP, to + side * s * 1.2 + Vector3.UP, 0.04, 0.7, 8)


## What they have dragged home, with the cog in it.
func scrap_heap() -> void:
	b.paint(RUST.darkened(0.25))
	b.stone(Vector3(0, 0.2, 0), Vector3(2.3, 1.15, 1.8), 10)
	for i in 16:
		var out := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var foot := out * rng.randf_range(0.6, 2.0) + Vector3.UP * rng.randf_range(0.2, 0.9)
		b.paint([IRON, RUST, GRAY_WOOD.darkened(0.2), IRON.lightened(0.15)][i % 4])
		b.timber(foot, foot + Vector3(out.x + rng.randf_range(-0.6, 0.6), rng.randf_range(0.1, 1.2), out.z), rng.randf_range(0.1, 0.24), 0.09)
	b.paint(IRON.lightened(0.1))
	b.turned([Vector2(0, 0.42), Vector2(0.25, 0.36), Vector2(0.4, 0.0)], 7, Vector3(1.1, 0.85, 0.9))
	b.paint(FRESH)
	b.cog(Transform3D(Basis(Vector3.UP, 1.1) * Basis(Vector3.BACK, 0.35), Vector3(-0.35, 1.55, 0.5)), 0.9, 0.24)


## A crooked mark that tells you whose land it is.
func totem() -> void:
	_crooked(Vector3(0, -0.5, 0), Vector3(0.3, 4.2, 0), 0.32)
	_crooked(Vector3(-0.9, 3.0, 0.1), Vector3(1.4, 3.35, 0.1), 0.16)
	skull(Vector3(0.28, 3.95, 0.25), 1.3)
	for x: float in [-0.7, 1.1]:
		b.paint(ROPE.darkened(0.2))
		b.rope(Vector3(x, 3.1 + x * 0.15, 0.1), Vector3(x, 2.4, 0.1), 0.025)
		skull(Vector3(x, 2.25, 0.1), 0.6)
	b.paint(HIDE)
	b.quad(Vector3(-0.35, 3.05, 0.2), Vector3(0.75, 3.2, 0.2), Vector3(0.55, 1.7, 0.28), Vector3(-0.1, 1.45, 0.28), Vector3.BACK)
	b.quad(Vector3(-0.35, 3.05, 0.16), Vector3(0.75, 3.2, 0.16), Vector3(0.55, 1.7, 0.24), Vector3(-0.1, 1.45, 0.24), Vector3.FORWARD)


# --- Spiders -------------------------------------------------------------------------

## An egg as tall as the boy, held by threads. Toxic ones are swollen, spotted and leak.
func egg(toxic := false) -> void:
	var tall := rng.randf_range(0.95, 1.3) * (1.12 if toxic else 1.0)
	var fat := tall * (0.46 if toxic else 0.38)
	b.wobble = 0.03
	b.frame *= Transform3D(Basis(Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), rng.randf_range(0.0, 0.22)), Vector3.ZERO)
	b.paint(TOXIC if toxic else EGG)
	b.turned([Vector2(-0.1, fat * 0.6), Vector2(tall * 0.18, fat * 0.93), Vector2(tall * 0.42, fat), Vector2(tall * 0.72, fat * 0.72), Vector2(tall * 0.93, fat * 0.32), Vector2(tall, 0.0)], 8)
	if toxic:
		b.paint(Color(0.32, 0.42, 0.10))
		for i in 6:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6 + 0.3)
			b.stone(out * fat * 0.88 + Vector3.UP * tall * (0.25 + 0.22 * (i % 3)), Vector3(0.13, 0.13, 0.13), 6)
		glow.paint(Color(0.62, 0.86, 0.12))
		for i in 7:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7)
			var c := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 7)
			glow.tri(Vector3(0, 0.07, 0), a * (0.9 + 0.35 * sin(i * 2.4)) + Vector3.UP * 0.07, c * (0.9 + 0.35 * sin((i + 1) % 7 * 2.4)) + Vector3.UP * 0.07, Vector3.UP)
	b.paint(WEB)
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5 + rng.randf())
		b.rope(out * fat * 0.7 + Vector3.UP * tall * 0.5, out * (fat + rng.randf_range(0.5, 1.0)), 0.022)
	b.wobble = 0.05


## A hole that something large comes out of, until it is covered.
func burrow(radius := 1.9) -> void:
	b.paint(DARK)
	b.turned([Vector2(0.14, radius), Vector2(0.10, 0.0)], 9)
	b.paint(EARTH, EARTH.lightened(0.05))
	for i in 11:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 11)
		b.stone(out * (radius + 0.25) + Vector3.UP * 0.12, Vector3(0.75, rng.randf_range(0.35, 0.75), 0.6), 7)
	b.paint(WEB)
	for i in 7:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7 + rng.randf() * 0.4)
		b.rope(out * (radius + 0.6) + Vector3.UP * 0.6, out.rotated(Vector3.UP, 2.6) * (radius + 0.4) + Vector3.UP * 0.5, 0.022, 0.2, 3)


## Threads between two points, for corners where they have settled in.
func web(from: Vector3, to: Vector3, down: Vector3) -> void:
	b.paint(WEB)
	for i in 5:
		b.rope(from.lerp(to, i / 4.0), down, 0.02)
	for k in 3:
		var t := 0.2 + 0.24 * k
		b.rope(from.lerp(down, t), to.lerp(down, t), 0.018, 0.25, 4)
