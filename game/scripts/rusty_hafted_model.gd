extends FacetFigure

enum Kind { AXE, MACE }

const WOOD := Color("75523b")
const HIDE := Color("482a24")
const IRON := Color("45424a")
const EDGE := Color("a6a6a0")
const RUST := Color("a34724")

var _kind: Kind


func _init(kind: Kind) -> void:
	_kind = kind


func _ready() -> void:
	_joint = self
	_stack(WOOD, 8, [
		[Vector3.DOWN * 0.18, 0.034, 0.043],
		[Vector3.UP * 0.30, 0.026, 0.034],
		[Vector3.UP * 0.64, 0.032, 0.041],
	])
	var grip := []
	for i in 15:
		grip.append([Vector3.UP * (-0.15 + i * 0.02), 0.044 if i % 2 else 0.039])
	_tube(HIDE, 8, grip)
	if _kind == Kind.AXE:
		_axe_head()
	else:
		_mace_head()


func _axe_head() -> void:
	# The edge flares out along -Z. The bevel runs between the last two profiles.
	_skin_over(IRON, [
		_axe_profile(0.13, 0.49, 0.63, 0.038),
		_axe_profile(0.0, 0.45, 0.65, 0.053),
		_axe_profile(-0.15, 0.39, 0.70, 0.032),
		_axe_profile(-0.26, 0.35, 0.73, 0.021),
	])
	_skin_over(EDGE, [
		_axe_profile(-0.26, 0.35, 0.73, 0.021),
		_axe_profile(-0.31, 0.34, 0.72, 0.003),
	])
	_stack(RUST, 8, [
		[Vector3.UP * 0.48, 0.055, 0.065],
		[Vector3.UP * 0.65, 0.058, 0.063],
	])


func _axe_profile(z: float, bottom: float, top: float, half_width: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-half_width, bottom, z), Vector3(half_width, bottom, z),
		Vector3(half_width, top, z), Vector3(-half_width, top, z),
	])


func _mace_head() -> void:
	_stack(RUST, 8, [
		[Vector3.UP * 0.40, 0.048, 0.048],
		[Vector3.UP * 0.53, 0.072, 0.072],
	])
	_stack(IRON, 8, [
		[Vector3.UP * 0.49, 0.075, 0.075],
		[Vector3.UP * 0.55, 0.115, 0.115],
		[Vector3.UP * 0.72, 0.115, 0.115],
		[Vector3.UP * 0.77, 0.064, 0.064],
	])
	for i in 6:
		var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 6.0)
		_tube(RUST if i % 2 else IRON.lightened(0.17), 4, [
			[Vector3.UP * 0.54 + out * 0.081, 0.023],
			[Vector3.UP * 0.63 + out * 0.116, 0.053],
			[Vector3.UP * 0.72 + out * 0.081, 0.023],
		])
