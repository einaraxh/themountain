@tool
class_name AnchorPost
extends MeshInstance3D
## The iron at both ends of a rope line, with a big ring for the rope. There are two: a
## plate on a wall, and a clamp that grips the edge of a ledge, so that rope hangs straight
## down from it. The origin is in the middle of the ring, and the blue (Z) arrow points away
## from the rock.
##
## A place for one is a Dictionary: `at` (Transform3D) and `ledge` (bool).

## The ring of a wall plate hangs this high above the ground, in metres.
const HEIGHT := 1.0
## How far the middle of the ring is from the rock.
const FROM_ROCK := 0.17
## How far under the edge the ring of a clamp hangs.
const BELOW_EDGE := 0.34
const IRON := Color(0.30, 0.31, 0.35)

## The iron, the ring and the rag, for either kind. Each has a node of its own, since Look
## gives every node one material.
static var _shapes := {}

@export var ledge := false:
	set(value):
		ledge = value
		_show_shape()

var _ring := MeshInstance3D.new()
var _rag := MeshInstance3D.new()


func _init() -> void:
	material_override = RopeMesh.material(IRON)
	_ring.material_override = RopeMesh.material(Color(0.62, 0.64, 0.7))
	_rag.material_override = RopeMesh.material(Color(0.86, 0.24, 0.2))
	add_child(_ring)
	add_child(_rag)
	_show_shape()


## All of it in one material, for the outline.
func paint(paint_with: Material) -> void:
	for part: MeshInstance3D in [self, _ring, _rag]:
		part.material_override = paint_with
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _show_shape() -> void:
	if not _shapes.has(ledge):
		_shapes[ledge] = _build(ledge)
	mesh = _shapes[ledge][0]
	_ring.mesh = _shapes[ledge][1]
	_rag.mesh = _shapes[ledge][2]


static func _build(on_ledge: bool) -> Array[Mesh]:
	var iron := SurfaceTool.new()
	if on_ledge:
		# Over the top, down the front, and a tooth at the back.
		_box(iron, Vector3(0.34, 0.07, 0.78), Vector3(0, BELOW_EDGE + 0.03, -0.4))
		_box(iron, Vector3(0.34, 0.42, 0.07), Vector3(0, BELOW_EDGE - 0.15, -0.045))
		_box(iron, Vector3(0.24, 0.14, 0.08), Vector3(0, BELOW_EDGE + 0.09, -0.7))
		for side: float in [-0.1, 0.1]:
			_box(iron, Vector3(0.07, 0.06, 0.07), Vector3(side, BELOW_EDGE + 0.09, -0.3))
	else:
		_box(iron, Vector3(0.36, 0.46, 0.12), Vector3(0, 0.13, -FROM_ROCK + 0.01))
		for corner: Vector2 in [Vector2(-0.12, -0.04), Vector2(0.12, -0.04), Vector2(-0.12, 0.3), Vector2(0.12, 0.3)]:
			_box(iron, Vector3(0.07, 0.07, 0.05), Vector3(corner.x, corner.y, -FROM_ROCK + 0.09))
	# The eye that the ring hangs in.
	_box(iron, Vector3(0.08, 0.09, 0.2), Vector3(0, 0.17, -0.07))
	var torus := TorusMesh.new()
	torus.inner_radius = 0.12
	torus.outer_radius = 0.19
	torus.rings = 14
	torus.ring_segments = 5
	var ring := SurfaceTool.new()
	# Tilted, so that rope passes through whichever way it goes.
	ring.append_from(torus, 0, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 1.1), Vector3.ZERO))
	# To find it from afar.
	var rag := SurfaceTool.new()
	var top := Vector3(0.13, BELOW_EDGE + 0.09, -0.02) if on_ledge else Vector3(0.13, 0.33, -FROM_ROCK + 0.1)
	_box(rag, Vector3(0.12, 0.09, 0.09), top)
	rag.append_from(_cube(Vector3(0.1, 0.3, 0.02)), 0, Transform3D(Basis(Vector3.BACK, 0.2), top + Vector3(0.05, -0.16, 0.05)))
	return [iron.commit(), ring.commit(), rag.commit()]


static func _cube(size: Vector3) -> BoxMesh:
	var cube := BoxMesh.new()
	cube.size = size
	return cube


static func _box(to: SurfaceTool, size: Vector3, at: Vector3) -> void:
	to.append_from(_cube(size), 0, Transform3D(Basis.IDENTITY, at))


## Turned away from the rock, with its ring here.
static func place_at(ring: Vector3, out: Vector3, on_ledge: bool) -> Dictionary:
	return {"at": Transform3D(Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out), ring), "ledge": on_ledge}


## The part you look at: a clamp is seen from above, where its ring is out of sight.
static func handle_of(post: Dictionary) -> Vector3:
	return post.at.origin + Vector3.UP * (BELOW_EDGE if post.ledge else 0.0)
