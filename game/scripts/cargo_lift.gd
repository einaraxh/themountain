class_name CargoLift
extends AnimatableBody3D
## A platform that hangs from a cable between two docks. It carries barrels and the
## dwarf, is slower uphill the more it carries, and leans towards the heavy side: too
## far, and a barrel slides off. Everybody aboard counts, the dwarf too.

## The one for smooth slopes, which the painted light looks straight through.
const RAIL_LAYER := 8

## Switched with F1.
static var tilting := true

@export var home_dock := Vector3(0, 0, 27.6)
@export var far_dock := Vector3(0, 5, -27.6)
## Where the cable is held, at either end.
@export var home_anchor: Marker3D
@export var far_anchor: Marker3D
@export_group("Platform")
@export_range(2, 12, 2) var capacity := 6
@export var deck := Vector2(4.4, 4.6)
## From the cable down to the deck.
@export var hang := 4.6
@export_group("Moving")
## Metres per second on the way up, when empty.
@export var speed := 7.0
@export var acceleration := 1.7
## Share of the speed lost going up with a full load.
@export_range(0.0, 0.9) var load_drag := 0.5
## How much faster it goes down than up.
@export var downhill := 1.3
## How far the cable gives in the middle, in metres, when empty and for each barrel.
@export var dip := 1.6
@export var dip_per_barrel := 0.28
@export_group("Leaning")
## Degrees for each barrel, a metre from the middle.
@export var lean := 2.4
## Barrels start to slide beyond this many degrees.
@export var slip_angle := 8.5
## How long a barrel creaks before it goes.
@export var slip_time := 1.3
## What the dwarf weighs, in barrels.
@export var dwarf_weight := 1.0

signal set_off(up: bool)
signal docked(far: bool)
signal slipping
signal dropped

## 0 at home and 1 at the far side.
var share := 0.0
## 0 or 1: where it is, or is going.
var goal := 0
var moving := false
## Turned by the cable, for wheels.
var travelled := 0.0
var slots: Array[LiftSlot] = []

var _velocity := 0.0
var _dip := 0.0
## Lean around X and Z, in radians, and how fast it changes.
var _lean := Vector2.ZERO
var _lean_speed := Vector2.ZERO
var _slip := 0.0
var _creak := 0.0
var _time := 0.0
var _rumble := 0.0
var _posing := false
var _rail := AnimatableBody3D.new()
var _flaps: Array[Node3D] = []
var _gates: Array[CollisionShape3D] = []
var _trolley := Node3D.new()
var _wheels: Array[Node3D] = []
var _cables: Array[MeshInstance3D] = []
var _hangers: Array[MeshInstance3D] = []


func _ready() -> void:
	sync_to_physics = false
	collision_layer = Cargo.SOLID
	collision_mask = 0
	add_to_group(&"no_climb")
	_dip = dip
	_build_deck()
	_build_trolley()
	for i in capacity:
		var slot := LiftSlot.new()
		slot.lift = self
		var rows := capacity / 2
		slot.position = Vector3(1.45 * (i % 2 * 2 - 1), 0, (deck.y - 1.6) * ((i / 2 + 0.5) / rows - 0.5) * rows / maxf(rows - 1, 1))
		add_child(slot)
		slots.append(slot)
	var lever := LiftLever.new()
	lever.lift = self
	lever.side = LiftLever.ABOARD
	add_child(lever)
	_place()
	reset_physics_interpolation()


## Out in the middle while the light is worked out, so no dock casts a shadow on it.
func pose(on: bool) -> void:
	_posing = on
	share = 0.5 if on else 0.0
	_place()
	reset_physics_interpolation()


func send(to: int) -> void:
	if to == goal:
		return
	goal = to
	if not moving:
		moving = true
		set_off.emit(goal == 1)
		Effects.play(get_parent(), global_position, Effects.twang(), 0.55)


func is_docked(at: int) -> bool:
	return not moving and goal == at


func loaded() -> int:
	return slots.filter(func(slot: LiftSlot) -> bool: return slot.cargo != null).size()


func _physics_process(delta: float) -> void:
	if _posing:
		return
	_time += delta
	if moving:
		_travel(delta)
	_dip = lerpf(_dip, dip + dip_per_barrel * loaded(), 1.0 - exp(-2.0 * delta))
	_balance(delta)
	_place()
	_catch_loose_ones(delta)


# --- Moving ----------------------------------------------------------------------

func _travel(delta: float) -> void:
	var length := home_dock.distance_to(far_dock)
	var way := 1.0 if goal == 1 else -1.0
	var left := absf(goal - share) * length
	var climbs := (far_dock.y - home_dock.y) * way > 0.0
	var top := speed * (1.0 - load_drag * loaded() / capacity if climbs else downhill)
	top = minf(top, sqrt(2.0 * acceleration * left) + 0.12)
	# Braking for the dock follows the curve exactly; speeding up takes its time.
	var forward := move_toward(_velocity * way, top, acceleration * (1.0 if _velocity * way < top else 2.0) * delta)
	_velocity = way * forward
	share = clampf(share + _velocity * delta / length, 0.0, 1.0)
	travelled += _velocity * delta
	_rumble += absf(_velocity) * delta
	if _rumble > 1.5:
		_rumble = 0.0
		Effects.play(get_parent(), _trolley.global_position, Effects.click(), 0.3 + absf(_velocity) * 0.03, -4.0)
	if absf(goal - share) * length < 0.01:
		share = goal
		_velocity = 0.0
		moving = false
		_slip = 0.0
		Effects.play(get_parent(), global_position, Effects.clang(), 0.5, -2.0)
		docked.emit(goal == 1)


## 0 at the docks and 1 well out from them.
func _free() -> float:
	return smoothstep(0.0, 0.12, minf(share, 1.0 - share))


func _deck_at(t: float) -> Vector3:
	return home_dock.lerp(far_dock, t) + Vector3.DOWN * _dip * 4.0 * t * (1.0 - t)


func _place() -> void:
	var free := _free()
	var gust := Vector3(sin(_time * 0.9) * 0.12, 0, 0) * free
	# Hooked on at a dock it only hints at which side is heavy.
	var tilt := Vector2(_lean.x * free, _lean.y * lerpf(0.25, 1.0, free) + sin(_time * 0.9 + 0.6) * 0.012 * free)
	var at := _deck_at(share)
	global_transform = get_parent_node_3d().global_transform * Transform3D(Basis.from_euler(Vector3(tilt.x, 0, tilt.y)), at + gust)
	_trolley.global_transform = get_parent_node_3d().global_transform * Transform3D(Basis.IDENTITY, at + Vector3.UP * hang)
	for wheel in _wheels:
		wheel.rotation.x = -travelled / 0.24
	var top := _trolley.global_position
	Drawbridge.stretch(_cables[0], home_anchor.global_position, top + Vector3.UP * 0.12)
	Drawbridge.stretch(_cables[1], top + Vector3.UP * 0.12, far_anchor.global_position)
	Drawbridge.stretch(_cables[2], home_anchor.global_position + Vector3.DOWN * 0.45, top + Vector3.DOWN * 0.3)
	Drawbridge.stretch(_cables[3], top + Vector3.DOWN * 0.3, far_anchor.global_position + Vector3.DOWN * 0.45)
	for i in 4:
		var corner := Vector3(deck.x / 2.0 * (i % 2 * 2 - 1), 0.95, (deck.y / 2.0 - 0.1) * (i / 2 * 2 - 1))
		Drawbridge.stretch(_hangers[i], top + Vector3(0, -0.45, 0), to_global(corner))
	# The flap on the side of the ledge lies down as a gangway; the rest stand up.
	for i in 2:
		var dock_share := 1.0 - share if i == 0 else share
		var down := 1.0 - smoothstep(0.0, 0.03, 1.0 - dock_share)
		_flaps[i].rotation.x = lerpf(0.0, 1.62, down) * (1.0 if i == 0 else -1.0)
		_gates[i].disabled = down > 0.5
	_rail.global_transform = global_transform


# --- Balance ---------------------------------------------------------------------

## Barrels times metres from the middle, along X and Z.
func moment() -> Vector2:
	var sum := Vector2.ZERO
	for slot in slots:
		if slot.cargo:
			sum += Vector2(slot.position.x, slot.position.z)
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		var at := to_local(player.global_position)
		if _is_over_deck(at, 2.2):
			sum += Vector2(at.x, at.z) * (dwarf_weight + (1.0 if player.hands.cargo else 0.0))
	return sum


func _balance(delta: float) -> void:
	var weight := moment() if tilting else Vector2.ZERO
	var wanted := Vector2(weight.y, -weight.x) * deg_to_rad(lean)
	wanted = wanted.limit_length(deg_to_rad(15.0))
	_lean_speed += ((wanted - _lean) * 7.0 - _lean_speed * 2.8) * delta
	_lean += _lean_speed * delta
	if not tilting or _free() < 0.9 or rad_to_deg(wanted.length()) < slip_angle or loaded() == 0:
		_slip = 0.0
		return
	if _slip == 0.0:
		slipping.emit()
	_slip += delta
	_creak -= delta
	var lowest := _lowest(weight)
	lowest.cargo.position.x = lowest.position.x + sin(_time * 45.0) * 0.02
	if _creak <= 0.0:
		_creak = 0.22
		Effects.play(get_parent(), global_position, Effects.click(), 0.45, 4.0)
	if _slip > slip_time:
		_slip = 0.001 # The next one creaks too, but nobody needs telling twice.
		_drop(lowest, weight)


func _lowest(weight: Vector2) -> LiftSlot:
	var best: LiftSlot = null
	for slot in slots:
		if slot.cargo and (best == null or weight.dot(Vector2(slot.position.x, slot.position.z)) > weight.dot(Vector2(best.position.x, best.position.z))):
			best = slot
	return best


func _drop(slot: LiftSlot, weight: Vector2) -> void:
	var thing := slot.take()
	var side := global_basis.x * signf(slot.position.x)
	var down := (global_basis.x * weight.x + global_basis.z * weight.y).normalized()
	var ride := (far_dock - home_dock).normalized() * _velocity
	thing.set_meta(&"slid", _time)
	thing.add_collision_exception_with(_rail)
	thing.break_loose(get_parent(), thing.global_position + Vector3.UP * 0.05, ride + side * 2.6 + down * 0.8 + Vector3.UP * 0.8)
	Effects.play(get_parent(), global_position, Effects.bonk(), 0.5, 2.0)
	dropped.emit()


# --- Loading ----------------------------------------------------------------------

func _is_over_deck(at: Vector3, height: float) -> bool:
	return absf(at.x) < deck.x / 2.0 and absf(at.z) < deck.y / 2.0 and at.y > 0.0 and at.y < height


## A barrel thrown or put down on the deck finds itself a place when it has calmed down.
func _catch_loose_ones(delta: float) -> void:
	for thing: Node3D in get_tree().get_nodes_in_group(&"usable"):
		var cargo := thing as Cargo
		if cargo == null or not cargo.is_loose() or not _is_over_deck(to_local(cargo.global_position), 1.0):
			continue
		if _time - float(cargo.get_meta(&"slid", -10.0)) < 3.0:
			continue
		var rest: float = cargo.get_meta(&"resting", 0.0) + delta
		cargo.set_meta(&"resting", rest)
		if rest < 0.25:
			continue
		cargo.set_meta(&"resting", 0.0)
		var free := slots.filter(func(slot: LiftSlot) -> bool: return slot.has_room())
		free.sort_custom(func(a: LiftSlot, b: LiftSlot) -> bool:
			return a.global_position.distance_to(cargo.global_position) < b.global_position.distance_to(cargo.global_position))
		if not free.is_empty():
			(free[0] as LiftSlot).put(cargo)


# --- Building it -------------------------------------------------------------------

func _build_deck() -> void:
	var wood := FacetBuilder.new(8)
	wood.side_color = MineHall.WOOD
	wood.top_color = MineHall.WOOD_TOP
	var planks := roundi(deck.y / 0.46)
	for i in planks:
		wood.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.07, (i + 0.5 - planks / 2.0) * deck.y / planks)), Vector3(deck.x, 0.14, deck.y / planks - 0.03))
	for x: float in [-1.0, 0.0, 1.0]:
		wood.box(Transform3D(Basis.IDENTITY, Vector3(x * (deck.x / 2.0 - 0.2), -0.28, 0)), Vector3(0.3, 0.28, deck.y + 0.1))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			wood.box(Transform3D(Basis.IDENTITY, Vector3(x * deck.x / 2.0, 0.35, z * (deck.y / 2.0 - 0.1))), Vector3(0.18, 1.3, 0.18))
		wood.box(Transform3D(Basis.IDENTITY, Vector3(x * deck.x / 2.0, 0.62, 0)), Vector3(0.1, 0.12, deck.y))
	var timber := Node3D.new()
	timber.name = "Timber"
	add_child(timber)
	wood.commit(timber, 0)
	_solid(self, Vector3(0, -0.2, 0), Vector3(deck.x, 0.4, deck.y + 0.16))
	# The rail stops the dwarf, but not a barrel that has made up its mind.
	_rail.sync_to_physics = false
	_rail.collision_layer = RAIL_LAYER
	_rail.collision_mask = 0
	_rail.top_level = true
	_rail.add_to_group(&"no_climb")
	add_child(_rail)
	for x: float in [-1.0, 1.0]:
		_solid(_rail, Vector3(x * (deck.x / 2.0 + 0.03), 0.6, 0), Vector3(0.14, 1.2, deck.y))
	# Flaps: 0 faces home (+Z) and 1 the far side.
	for i in 2:
		var way := 1.0 if i == 0 else -1.0
		var hinge := Node3D.new()
		hinge.position = Vector3(0, 0.0, way * deck.y / 2.0)
		add_child(hinge)
		_flaps.append(hinge)
		for k in 6:
			_part(hinge, Vector3((k - 2.5) * 0.52, 0.38, 0), Vector3(0.48, 0.76, 0.05), _plain(MineHall.WOOD_TOP))
		_part(hinge, Vector3(0, 0.62, way * -0.05), Vector3(3.1, 0.08, 0.06), _plain(Drawbridge.IRON))
		_gates.append(_solid(_rail, Vector3(0, 0.6, way * deck.y / 2.0), Vector3(deck.x, 1.2, 0.12)))
	# A lantern on each front corner post, only for show: it does not light the rock.
	var glass: Material = (preload("res://scenes/lantern.tscn").instantiate().get_node("Glass") as MeshInstance3D).material_override
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, -1)]:
		_part(self, Vector3(corner.x * deck.x / 2.0, 1.15, corner.y * (deck.y / 2.0 - 0.1)), Vector3(0.2, 0.28, 0.2), glass)
	set_meta(&"light_height", 1.6)
	add_to_group(&"figures")


func _build_trolley() -> void:
	_trolley.top_level = true
	add_child(_trolley)
	var iron := _plain(Drawbridge.IRON)
	for x: float in [-0.16, 0.16]:
		_part(_trolley, Vector3(x, -0.1, 0), Vector3(0.07, 0.5, 1.5), iron)
	_part(_trolley, Vector3(0, -0.42, 0), Vector3(0.4, 0.16, 0.4), iron)
	for z: float in [-0.5, 0.5]:
		var wheel := Node3D.new()
		wheel.position = Vector3(0, 0.0, z)
		_trolley.add_child(wheel)
		_part(wheel, Vector3.ZERO, Vector3(0.12, 0.44, 0.44), _plain(MineHall.WOOD))
		_part(wheel, Vector3.ZERO, Vector3(0.13, 0.62, 0.14), iron)
		_wheels.append(wheel)
	for i in 4:
		_cables.append(Drawbridge.link(self))
		_hangers.append(Drawbridge.link(self))
	for i in 2:
		(_cables[i].mesh as BoxMesh).size = Vector3(0.15, 0.15, 1.0)


static func _plain(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


static func _part(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = size
	part.position = at
	part.material_override = material
	parent.add_child(part)
	return part


static func _solid(parent: PhysicsBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position = at
	parent.add_child(shape)
	return shape
