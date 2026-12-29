@tool
class_name Drawbridge
extends Node3D
## A bridge on a hinge. It starts at this node and reaches along the blue arrow's back
## side (-Z). A Winch turns it, or a WeightBasket pulls it up.

const IRON := Color(0.26, 0.26, 0.30)

@export var length := 9.0
@export var width := 3.4
## How it hangs when open, in degrees: above 0 it stands up, below 0 it hangs down.
@export_range(-85.0, 85.0) var open_angle := 78.0
@export var post_height := 5.0
## For the mine cart.
@export var rails := true

## 0 is open and 1 is level.
var share := 0.0
## Kept level while the light is worked out, so its planks are painted for that.
var posing := false

var _leaf := Node3D.new()
var _links: Array[MeshInstance3D] = []


func _ready() -> void:
	_build_leaf()
	_build_frame()
	for i in 2:
		_links.append(link(self))
	set_share(0.0)


func set_share(value: float) -> void:
	share = clampf(value, 0.0, 1.0)
	_show(share)


func pose(on: bool) -> void:
	posing = on
	_show(1.0 if on else share)


func _show(value: float) -> void:
	_leaf.rotation.x = deg_to_rad(open_angle) * (1.0 - value)
	for i in 2:
		var side := (width / 2.0 + 0.1) * (i * 2 - 1)
		stretch(_links[i], to_global(Vector3(side, post_height, 0)), _leaf.to_global(Vector3(side * 0.96, 0, -length * 0.82)))


func is_level() -> bool:
	return share > 0.97


func stands_up() -> bool:
	return open_angle > 0.0


func tip_when_level() -> Vector3:
	return to_global(Vector3(0, 0, -length))


func top(hand: float) -> Vector3:
	return to_global(Vector3(hand * (width / 2.0 + 0.1), post_height, 0))


func _build_leaf() -> void:
	_leaf.name = "Leaf"
	add_child(_leaf, false, INTERNAL_MODE_BACK)
	var wood := _wood()
	var iron := FacetBuilder.new(3)
	iron.side_color = IRON
	iron.top_color = IRON.lightened(0.2)
	var planks := roundi(length / 0.5)
	for i in planks:
		var z := -(i + 0.5) * length / planks
		wood.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.06, z)), Vector3(width, 0.12, length / planks - 0.03))
	for x: float in [-1.0, 1.0]:
		wood.box(Transform3D(Basis.IDENTITY, Vector3(x * (width / 2.0 - 0.15), -0.24, -length / 2.0)), Vector3(0.26, 0.26, length))
		if rails:
			iron.box(Transform3D(Basis.IDENTITY, Vector3(x * Track.GAUGE / 2.0, 0.06, -length / 2.0)), Vector3(0.09, 0.12, length))
	var timber := Node3D.new()
	timber.name = "Timber"
	_leaf.add_child(timber)
	wood.commit(timber, 0)
	if rails:
		var pair := Node3D.new()
		_leaf.add_child(pair)
		pair.name = "Iron"
		iron.commit(pair, 0)

	var body := AnimatableBody3D.new()
	body.name = "Deck"
	body.sync_to_physics = false
	body.collision_layer = Cargo.SOLID
	body.add_to_group(&"no_climb")
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.36, length)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0, -0.18, -length / 2.0)
	body.add_child(shape)
	_leaf.add_child(body)


func _build_frame() -> void:
	var wood := _wood()
	var x := width / 2.0 + 0.1
	for side: float in [-x, x]:
		wood.box(Transform3D(Basis.IDENTITY, Vector3(side, post_height / 2.0 - 0.3, 0.3)), Vector3(0.42, post_height + 0.6, 0.42))
		wood.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(side, post_height * 0.4, 1.35)), Vector3(0.26, post_height * 0.95, 0.26))
	wood.box(Transform3D(Basis.IDENTITY, Vector3(0, post_height, 0.3)), Vector3(width + 1.4, 0.4, 0.46))
	var timber := Node3D.new()
	timber.name = "Timber"
	timber.add_to_group(&"no_climb")
	add_child(timber, false, INTERNAL_MODE_BACK)
	wood.commit(timber, Cargo.SOLID)


func _wood() -> FacetBuilder:
	var wood := FacetBuilder.new(4)
	wood.side_color = MineHall.WOOD
	wood.top_color = MineHall.WOOD_TOP
	return wood


# --- Chains, also for the winch and the basket ------------------------------------------

static func link(parent: Node3D) -> MeshInstance3D:
	var bar := BoxMesh.new()
	bar.size = Vector3(0.08, 0.08, 1.0)
	var chain := MeshInstance3D.new()
	chain.mesh = bar
	var dark := StandardMaterial3D.new()
	dark.albedo_color = IRON
	chain.material_override = dark
	parent.add_child(chain, false, INTERNAL_MODE_BACK)
	chain.top_level = true
	return chain


static func stretch(chain: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along := to - from
	var up := Vector3.RIGHT if absf(along.normalized().y) > 0.99 else Vector3.UP
	chain.global_transform = Transform3D(Basis.looking_at(along, up) * Basis.from_scale(Vector3(1, 1, along.length())), (from + to) / 2.0)


## The far end of the bridge, on its left or right edge, wherever that is now.
func leaf_point(hand: float) -> Vector3:
	return _leaf.to_global(Vector3(hand * width / 2.0, 0, -length * 0.95))
