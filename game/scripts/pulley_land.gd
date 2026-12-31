class_name PulleyLand
extends Node3D
## A gorge for trying out the winch: three obstacles after each other, from the start (towards
## -Z) to the end. Pale rock can be climbed. Everything is told as T, how far in, which is -Z.

const FAR := 60.0
const NEAR := -10.0
const RIM := 27.0
const BOTTOM := -2.5
## Flat ground: from T, to T, and the height.
const FLOORS: Array[Vector3] = [Vector3(NEAR, 6, 0), Vector3(6, 19, 6), Vector3(25.4, 40, 5), Vector3(40, FAR, 18)]
## Where the gorge is narrower: from T, to T, and the height of the ground there.
const GAPS: Array[Vector3] = [Vector3(19, 25.4, -1)]
const WIDE := 8.0
const NARROW := 5.0
## Ledges, solid all the way down so that their fronts can be climbed: X, height and T of the
## two corners.
const LEDGES: Array[Array] = [
	[Vector3(-4.0, 4.0, 36.4), Vector3(1.4, 11.0, 40.5)], # Halfway: the rope is long enough twice.
	[Vector3(3.4, 4.0, 37.0), Vector3(9.0, 14.5, 40.5)], # Too high for the rope.
]
const PALE := Color(0.76, 0.74, 0.67)
const DARK := Color(0.40, 0.40, 0.39)
const STONE := Color(0.55, 0.55, 0.52)

var _noise := FastNoiseLite.new()


static func at(x: float, y: float, t: float) -> Vector3:
	return Vector3(x, y, -t)


func build() -> void:
	_noise.seed = 5
	_noise.frequency = 0.09
	var pale := FacetBuilder.new(3)
	var dark := FacetBuilder.new(4)
	pale.side_color = PALE
	pale.top_color = STONE
	dark.side_color = DARK
	dark.top_color = STONE
	for side: float in [-1.0, 1.0]:
		_wall(pale, dark, side)
	for one in FLOORS:
		# Its top belongs to the ground, its front can be climbed.
		_slab(pale, Vector3(-WIDE - 2.0, BOTTOM - 1.0, one.x), Vector3(WIDE + 2.0, one.z, one.y))
	for gap in GAPS:
		_slab(dark, Vector3(-WIDE, BOTTOM - 1.0, gap.x), Vector3(WIDE, gap.z, gap.y))
	for one in LEDGES:
		_slab(pale, one[0], one[1])
	for t: float in [NEAR, FAR]:
		_slab(dark, Vector3(-WIDE - 2.0, -1.0, t - 1.0), Vector3(WIDE + 2.0, 9.0 if t == NEAR else RIM, t + 1.0))
	pale.commit(_part("Pale"))
	dark.commit(_part("Dark"))
	get_node(^"Dark").add_to_group(&"no_climb")
	get_node(^"Pale").add_to_group(&"climbable")


func _part(title: String) -> Node3D:
	var part := Node3D.new()
	part.name = title
	add_child(part)
	return part


## How far from the middle a wall stands.
func half(t: float) -> float:
	var share := 0.0
	for gap in GAPS:
		share = maxf(share, smoothstep(gap.x - 3.0, gap.x, t) * (1.0 - smoothstep(gap.y, gap.y + 3.0, t)))
	return lerpf(WIDE, NARROW, share)


func _wall(pale: FacetBuilder, dark: FacetBuilder, side: float) -> void:
	var along := 52
	var up := 20
	var point := func(i: int, k: int) -> Vector3:
		var t := lerpf(NEAR, FAR, float(i) / along)
		var y := lerpf(BOTTOM - 0.5, RIM, float(k) / up)
		return at(side * (half(t) + _noise.get_noise_2d(t + side * 100.0, y) * 0.9), y, t)
	for i in along:
		for k in up:
			var a: Vector3 = point.call(i, k)
			var b: Vector3 = point.call(i + 1, k)
			var c: Vector3 = point.call(i + 1, k + 1)
			var d: Vector3 = point.call(i, k + 1)
			pale.quad(a, b, c, d, Vector3(-side, 0, 0))
		var from: Vector3 = point.call(i, up)
		var to: Vector3 = point.call(i + 1, up)
		dark.quad(from, to, to + Vector3(side * 14.0, 0, 0), from + Vector3(side * 14.0, 0, 0), Vector3.UP)


## A block between two corners as X, height and T, in pieces, so that it looks like rock.
func _slab(rock: FacetBuilder, from: Vector3, to: Vector3) -> void:
	var a := Vector3(from.x, from.y, -to.z)
	var size := Vector3(to.x - from.x, to.y - from.y, to.z - from.z)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var nu := maxi(roundi(size[u] / 1.7), 1)
		var nv := maxi(roundi(size[v] / 1.7), 1)
		for end: float in [0.0, 1.0]:
			if axis == 1 and end == 0.0:
				continue
			var out := Vector3.ZERO
			out[axis] = end * 2.0 - 1.0
			for i in nu:
				for j in nv:
					var corners: Array[Vector3] = []
					for c: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
						var p := a
						p[axis] += size[axis] * end
						p[u] += size[u] * c.x / nu
						p[v] += size[v] * c.y / nv
						corners.append(p)
					rock.quad(corners[0], corners[1], corners[2], corners[3], out)
