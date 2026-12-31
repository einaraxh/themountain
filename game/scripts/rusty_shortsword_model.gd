@tool
extends FacetFigure
## The grip is centred on the hand. Both edges run along Y, facing +/-Z.

const IRON := Color("45424a")
const BRONZE := Color("ba803d")
const HIDE := Color("482a24")
const STEEL := Color("83868a")
const EDGE := Color("c4c6bf")
const RUST := Color("a34724")
const SCALE := Color("713421")

# Height, half width at each edge. Short steps cut nicks out of the grind.
const SECTIONS := [
	[0.13, 0.086, 0.086], [0.21, 0.086, 0.086], [0.26, 0.073, 0.073],
	[0.33, 0.072, 0.072], [0.35, 0.054, 0.072], [0.36, 0.072, 0.072],
	[0.46, 0.070, 0.070], [0.54, 0.069, 0.069], [0.55, 0.069, 0.055],
	[0.57, 0.068, 0.068], [0.65, 0.065, 0.065], [0.72, 0.059, 0.059],
	[0.81, 0.0, 0.0]]


func _ready() -> void:
	_clear()
	_joint = self
	var wrap := []
	for i in 13:
		wrap.append([Vector3.UP * (-0.12 + i * 0.019), 0.039 if i % 2 else 0.033])
	_tube(HIDE, 8, wrap)
	for y: float in [-0.12, 0.091]:
		_tube(BRONZE, 8, [[Vector3.UP * y, 0.047], [Vector3.UP * (y + 0.02), 0.047]])
	_stack(IRON, 8, [[Vector3.DOWN * 0.203, 0.032, 0.04], [Vector3.DOWN * 0.17, 0.054, 0.067],
			[Vector3.DOWN * 0.144, 0.054, 0.067], [Vector3.DOWN * 0.117, 0.032, 0.04]])
	# Drooping guard with brass caps and a diamond boss.
	for side: float in [-1.0, 1.0]:
		_tube(IRON, 6, [[Vector3.UP * 0.135, 0.052], [Vector3(0, 0.14, side * 0.105), 0.036],
				[Vector3(0, 0.10, side * 0.198), 0.028]])
		_tube(BRONZE, 6, [[Vector3(0, 0.106, side * 0.185), 0.039], [Vector3(0, 0.09, side * 0.216), 0.034]])
		_tube(BRONZE, 6, [[Vector3(side * 0.045, -0.157, 0), 0.027], [Vector3(side * 0.059, -0.157, 0), 0.018]])
	_stack(BRONZE, 4, [[Vector3.UP * 0.075, 0.04, 0.018], [Vector3.UP * 0.134, 0.085, 0.105],
			[Vector3.UP * 0.211, 0.047, 0.015]])
	_blade()


func _blade() -> void:
	var parts := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 192
	for face: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var last: Array[Vector3] = []
			for section in SECTIONS:
				var y: float = section[0]
				var width: float = section[1 if side < 0 else 2]
				var taper := minf(width / 0.06, 1.0)
				var row: Array[Vector3] = [
					Vector3(face * 0.025 * taper, y, 0),
					Vector3(face * 0.020 * taper, y, side * 0.024 * taper),
					Vector3(face * 0.014 * taper, y, side * 0.048 * taper),
					Vector3(0, y, side * width)]
				if last:
					for strip in 3:
						# Corrosion gathers at the guard and around the chipped edges.
						var chance := 0.82 if y <= 0.26 else 0.42 if strip == 1 else 0.18
						for half in 2:
							var paint := EDGE if strip == 2 else STEEL
							if rng.randf() < chance:
								paint = RUST if rng.randf() < 0.6 else SCALE
							if not parts.has(paint):
								parts[paint] = FacetBuilder.new(1)
							var corner := row[strip] if half else last[strip + 1]
							parts[paint].tri(last[strip], corner, row[strip + 1], Vector3.RIGHT * face)
				last = row
	for paint: Color in parts:
		_add(paint, parts[paint])
