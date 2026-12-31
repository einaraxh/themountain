class_name Cargo
extends RigidBody3D
## Something heavy: a block of stone, a lump of iron ore or a barrel. Tumbles about by
## itself, and is carried overhead, one at a time.

enum Kind { STONE, IRON, BARREL, TONGUE }

const NAMES: Array[String] = ["stone", "iron ore", "barrel", "horn tongue"]
const COLORS: Array[Color] = [Color(0.46, 0.50, 0.60), Color(0.95, 0.55, 0.15), Color(0.62, 0.38, 0.19), Color(0.86, 0.62, 0.27)]
const SIZE := 0.72
## The bronze reed that makes a great horn sound: long, and heavy at one end.
const TONGUE := Vector3(0.62, 0.34, 1.7)
## Radius at the belly, and height.
const BARREL := Vector2(0.38, 0.86)
## The layer of cargo that lies about, apart from things that can carry the dwarf.
const LOOSE := 16
const SOLID := 4 # Like timber: solid for the dwarf, but the camera passes.

## Metres per second it may be knocked about at, unless it was thrown harder.
const CALM := 5.0

@export var kind := Kind.STONE

var _fastest := CALM

static var _materials: Array[StandardMaterial3D] = []


static func create(what: Kind) -> Cargo:
	var cargo := Cargo.new()
	cargo.kind = what
	return cargo


func _ready() -> void:
	mass = 60.0
	linear_damp = 0.3
	angular_damp = 2.5
	var shape := CollisionShape3D.new()
	if kind == Kind.BARREL:
		_build_barrel()
		angular_damp = 1.0 # Rolls, given half a chance.
		var drum := CylinderShape3D.new()
		drum.radius = BARREL.x * 0.95
		drum.height = BARREL.y
		shape.shape = drum
	elif kind == Kind.TONGUE:
		_build_tongue()
		var bar := BoxShape3D.new()
		bar.size = TONGUE
		shape.shape = bar
	else:
		var body := MeshInstance3D.new()
		body.mesh = lump(randi() % 1000, Vector3.ONE * SIZE)
		body.material_override = material(kind)
		add_child(body)
		var box := BoxShape3D.new()
		box.size = Vector3.ONE * SIZE * 0.82
		shape.shape = box
	add_child(shape)
	add_to_group(&"usable")
	add_to_group(&"figures")
	if not freeze:
		_be_loose()


static func material(what: Kind) -> StandardMaterial3D:
	if _materials.is_empty():
		for color in COLORS:
			var m := StandardMaterial3D.new()
			m.albedo_color = color
			m.roughness = 1.0
			_materials.append(m)
		_materials[Kind.IRON].emission_enabled = true
		_materials[Kind.IRON].emission = COLORS[Kind.IRON]
		_materials[Kind.IRON].emission_energy_multiplier = 0.25
	return _materials[what]


## A rough block with flat facets.
static func lump(random_seed: int, size: Vector3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var ball := SphereMesh.new()
	ball.radial_segments = 6
	ball.rings = 2
	var corners := ball.get_mesh_arrays()
	var points: PackedVector3Array = corners[Mesh.ARRAY_VERTEX]
	var moved := {}
	for index: int in corners[Mesh.ARRAY_INDEX]:
		var spot := points[index].snappedf(0.001)
		if not moved.has(spot):
			moved[spot] = spot * size * rng.randf_range(0.95, 1.3)
		tool.add_vertex(moved[spot])
	tool.generate_normals()
	return tool.commit()


## Staves that bulge in the middle, and four iron hoops.
func _build_barrel() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Drawbridge.IRON
	var half := BARREL.y / 2.0
	set_meta(&"light_height", 0.9) # Above its neighbours, which would shade it.
	_ring([Vector2(0.0, -half + 0.04), Vector2(0.27, -half + 0.04), Vector2(0.29, -half), Vector2(0.36, -0.2), Vector2(BARREL.x, 0),
			Vector2(0.36, 0.2), Vector2(0.29, half), Vector2(0.26, half), Vector2(0.26, half - 0.05), Vector2(0.0, half - 0.05)], material(kind))
	for y: float in [-0.36, -0.17, 0.17, 0.36]:
		var r := 0.33 if absf(y) > 0.3 else 0.385
		_ring([Vector2(r - 0.04, y - 0.035), Vector2(r, y - 0.035), Vector2(r, y + 0.035), Vector2(r - 0.04, y + 0.035)], iron)


## Turns an outline (distance from the middle, height) around the upright axis.
func _ring(outline: Array[Vector2], with: Material) -> void:
	const SIDES := 10
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in outline.size() - 1:
		for k in SIDES:
			var corners: Array[Vector3] = []
			for pair: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var p := outline[pair[0]]
				corners.append(Vector3(p.x, p.y, 0).rotated(Vector3.UP, TAU * pair[1] / SIDES))
			for c: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(corners[c])
	tool.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = with
	add_child(part)


func _build_tongue() -> void:
	set_meta(&"light_height", 0.9)
	var reed := ProfileMesh.new()
	reed.profile = PackedVector2Array([Vector2(-0.85, -0.17), Vector2(-0.3, -0.17), Vector2(0.3, -0.10), Vector2(0.85, 0.06), Vector2(0.85, 0.11),
			Vector2(0.3, 0.02), Vector2(-0.3, 0.05), Vector2(-0.45, 0.17), Vector2(-0.85, 0.17)])
	reed.thickness = TONGUE.x
	reed.material_override = material(kind)
	add_child(reed)
	for x: float in [-0.24, 0.0, 0.24]: # Runes, worn smooth.
		var mark := MeshInstance3D.new()
		mark.mesh = BoxMesh.new()
		(mark.mesh as BoxMesh).size = Vector3(0.07, 0.03, 0.22)
		mark.position = Vector3(x, 0.17, 0.65)
		mark.rotation.y = x * 2.0
		mark.material_override = CargoLift._plain(Color(0.35, 0.24, 0.12))
		add_child(mark)


func is_loose() -> bool:
	return not freeze


## Stops being a thing of its own and becomes part of whatever holds it. A barrel is
## set upright, or on its side if it is `lying`.
func settle_in(holder: Node3D, at: Vector3, lying := false) -> void:
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reparent(holder)
	create_tween().tween_property(self, "position", at, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if kind == Kind.BARREL:
		var turn := Quaternion(Vector3.BACK, PI / 2.0) if lying else Quaternion.IDENTITY
		create_tween().tween_property(self, "quaternion", turn, 0.18)
	elif kind == Kind.TONGUE:
		# Across his head, or along the keel.
		create_tween().tween_property(self, "quaternion", Quaternion(Vector3.UP, PI / 2.0) if lying else Quaternion.IDENTITY, 0.18)


func break_loose(stage: Node3D, at: Vector3, speed: Vector3) -> void:
	reparent(stage)
	global_position = at
	reset_physics_interpolation()
	freeze = false
	_be_loose()
	linear_velocity = speed
	_fastest = maxf(speed.length(), CALM)
	angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	if (kind == Kind.BARREL or kind == Kind.TONGUE) and speed == Vector3.ZERO:
		global_basis = Basis.IDENTITY # Put down with care, on its end.
		angular_velocity = Vector3.ZERO


func _be_loose() -> void:
	collision_layer = LOOSE
	collision_mask = 1 | SOLID | 8 | LOOSE


## The dwarf cannot be budged, so a barrel squeezed between him and something else would
## shoot off like a cannonball. Only falling may be faster than this.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var v := state.linear_velocity
	var flat := Vector2(v.x, v.z).limit_length(_fastest)
	state.linear_velocity = Vector3(flat.x, minf(v.y, _fastest), flat.y)


func _physics_process(_delta: float) -> void:
	if not freeze and global_position.y < -40.0:
		queue_free()


## Whether it can be let go of here without sitting inside something else.
func has_room(at: Vector3, upright: bool) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, SIZE, SIZE)
	if kind == Kind.BARREL:
		box.size = Vector3(BARREL.x * 2.0, BARREL.y, BARREL.x * 2.0) if upright else Vector3.ONE * BARREL.y
	elif kind == Kind.TONGUE:
		box.size = Vector3(1.2, TONGUE.y, 1.2)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform.origin = at
	query.collision_mask = 1 | SOLID | LOOSE
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# --- For Hands --------------------------------------------------------------------

func offer(hands: Hands) -> String:
	return "" if freeze or hands.cargo else "E: pick up the %s" % NAMES[kind]


func use(hands: Hands) -> void:
	hands.pick_up(self)


func spot() -> Vector3:
	return global_position
