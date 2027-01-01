class_name CloudBarge
extends AnimatableBody3D
## A barge that floats on clouds. Nobody has explained how, and nobody is asked. It lies at
## the height of the clouds, moors by itself when it comes slowly up to a berth, and
## follows them down along the quay when they fall.

@export var land: HarbourLand
@export var player: Player
@export_group("Sailing")
## Metres per second.
@export var top_speed := 8.0
@export var acceleration := 1.5
## Degrees per second at speed.
@export var turning := 30.0
@export_group("Mooring")
@export var catch_distance := 7.5
@export var catch_speed := 4.5
@export_group("The view from the helm")
@export var view_distance := 13.0
@export var view_height := 2.6

const LENGTH := 9.4
const BEAM := 3.6
const DECK := 0.95
const MAST := 6.0
const HELM := Vector3(0, DECK, 3.35)
const WOOD := Color(0.42, 0.28, 0.18)
const PLANK := Color(0.52, 0.37, 0.24)
const SAIL := Color(0.50, 0.17, 0.15)

signal moored(berth: Dictionary)
signal called_boy

## Where the clouds stand. Set by the harbour every physics tick, before this moves.
var tide := 0.0
## Which way the clouds are going: -1, 0 or 1.
var tide_way := 0
## Which of the three tides it is, or is becoming.
var tide_step := 0
## Set while the gate opens and the sea takes the barge along.
var free_of_berths := false
## Whether the boy sits by a valve and can be called to.
var boy_listens := false

var berth := {}
var heading := 0.0
var _at := Vector2.ZERO
var _speed := 0.0
var _turn_speed := 0.0
var _throttle := 0.0
var _rudder := 0.0
var _push := Vector2.ZERO
var _drift := Vector2.ZERO
var _time := 0.0
var _creak := 3.0
## From 0 to 1 while he steps up to the tiller.
var _at_helm := 1.0
## Not caught again at once by the berth it just left.
var _left_berth := 0.0

var _planks: Array[Node3D] = []
var _gates: Array[CollisionShape3D] = []
var _plank_shapes: Array[CollisionShape3D] = []
var _sail := MeshInstance3D.new()
var _sail_paint := ShaderMaterial.new()
## The hull. Its light follows the hour.
var paint := ShaderMaterial.new()
var _tiller := Node3D.new()
var _lantern := Node3D.new()
var slot := BargeSlot.new()


func _ready() -> void:
	sync_to_physics = false
	collision_layer = Cargo.SOLID
	collision_mask = 0
	process_physics_priority = -5 # Before whoever stands on it.
	add_to_group(&"no_climb")
	add_to_group(&"usable")
	add_to_group(&"figures")
	set_meta(&"light_height", 2.0)
	_build()
	slot.barge = self
	slot.position = Vector3(0, DECK, -2.1)
	add_child(slot)


## Straight to a berth, without sailing there.
func put_at(where: Dictionary) -> void:
	berth = where
	_at = where.at
	heading = deg_to_rad(where.turn)
	_speed = 0.0
	_place()
	reset_physics_interpolation()


func speed_now() -> float:
	return absf(_speed)


func lantern_at() -> Vector3:
	return _lantern.global_position


func has_aboard(who: Node3D) -> bool:
	var at := to_local(who.global_position)
	return absf(at.x) < BEAM / 2.0 + 0.2 and absf(at.z) < LENGTH / 2.0 + 0.3 and at.y > 0.2 and at.y < 4.0


func _physics_process(delta: float) -> void:
	_time += delta
	_left_berth = maxf(_left_berth - delta, 0.0)
	if player.hands.helm != self:
		_throttle = 0.0
		_rudder = 0.0
	if not berth.is_empty() and _throttle != 0.0:
		_cast_off()
	if berth.is_empty():
		_sail_on(delta)
		_find_berth()
	else:
		_lie_moored(delta)
	_place()
	_show(delta)


func _sail_on(delta: float) -> void:
	var wanted := top_speed * (_throttle if _throttle > 0.0 else _throttle * 0.35)
	var braking := _throttle * _speed < 0.0
	_speed = move_toward(_speed, wanted, acceleration * (2.0 if braking else 1.0 if _throttle != 0.0 else 0.8) * delta)
	# It answers the helm a little even when it lies still.
	var bite := clampf(absf(_speed) / 3.0, 0.5 if _rudder != 0.0 else 0.0, 1.0) * (-1.0 if _speed < -0.2 else 1.0)
	_turn_speed = lerpf(_turn_speed, _rudder * deg_to_rad(turning) * bite, 1.0 - exp(-2.2 * delta))
	heading = wrapf(heading + _turn_speed * delta, -PI, PI)
	_at += _bow() * _speed * delta
	_steer_clear(delta)


## Carried by the clouds that pour in, clear of the worst of them and with the bow into them.
func drift_to(where: Vector2, delta: float) -> void:
	_speed = move_toward(_speed, 0.0, 2.5 * delta)
	var way := where - _at
	_drift = _drift.lerp(way.limit_length(8.0) * 0.4, 1.0 - exp(-0.8 * delta))
	_at += _drift * delta
	heading = lerp_angle(heading, 0.0, 1.0 - exp(-0.35 * delta))


func _bow() -> Vector2:
	return Vector2(-sin(heading), -cos(heading))


## Three circles along the keel are what may not touch anything. What the clouds are about to
## lift or lower it into counts already, so that it slides aside in time.
func _steer_clear(delta: float) -> void:
	var low := tide - 1.0 - (4.5 if tide_way < 0 else 0.0)
	var high := tide + MAST + (4.5 if tide_way > 0 else 0.0)
	var total := Vector2.ZERO
	var twist := 0.0
	for along: float in [-3.0, 0.0, 3.0]:
		var out := land.push_out(_at + _bow() * along, 2.0, low, high)
		if out.length() > total.length():
			total = out
		twist += _bow().cross(out) * along
	if total == Vector2.ZERO:
		_push = _push.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
		return
	var most := maxf(absf(_speed), 5.0) * delta * 1.3
	_at += total.limit_length(most)
	heading -= clampf(twist * 0.12, -0.7, 0.7) * delta
	var into := -total.normalized().dot(_bow() * signf(_speed))
	if into > 0.0:
		if _speed > 2.5 and into > 0.5:
			player.jolted.emit(0.25)
			Effects.play(get_parent(), global_position, Effects.bonk(), 0.45, 0.0)
		_speed *= exp(-into * 5.0 * delta)


# --- Berths ----------------------------------------------------------------------

func _find_berth() -> void:
	if free_of_berths or _left_berth > 0.0 or absf(_speed) > catch_speed or tide_way != 0 or _throttle > 0.0 or _rudder != 0.0:
		return
	for other in HarbourLand.BERTHS:
		if other.tide == tide_step and _at.distance_to(other.at) < catch_distance:
			_moor(other)
			return


func _moor(where: Dictionary) -> void:
	berth = where
	_speed = 0.0
	Effects.play(get_parent(), global_position, Effects.bonk(), 0.6, -2.0)
	moored.emit(berth)


func _cast_off() -> void:
	berth = {}
	_left_berth = 3.0
	Effects.play(get_parent(), global_position, Effects.bonk(), 0.8, -6.0)


## Warped alongside. When the tide turns it goes to the same quay's berth for that tide.
func _lie_moored(delta: float) -> void:
	if berth.tide != tide_step:
		var next := HarbourLand.BERTHS.filter(func(other: Dictionary) -> bool: return other.dock == berth.dock and other.tide == tide_step)
		if next.is_empty():
			_cast_off()
			return
		berth = next[0]
	var goal: Vector2 = berth.at
	var turn := deg_to_rad(berth.turn)
	# Lying the other way round is just as good.
	if absf(angle_difference(heading, turn)) > PI / 2.0:
		turn += PI
	_at = _at.move_toward(goal, clampf(_at.distance_to(goal) * 0.9, 0.3, 3.2) * delta)
	heading = lerp_angle(heading, turn, 1.0 - exp(-1.3 * delta))
	_speed = 0.0
	_turn_speed = 0.0


## Alongside and still, with the plank out.
func is_moored() -> bool:
	return not berth.is_empty() and tide_way == 0 and berth.tide == tide_step and _at.distance_to(berth.at) < 0.25 \
			and absf(sin(heading - deg_to_rad(berth.turn))) < 0.05


# --- For Hands ---------------------------------------------------------------------

func offer(hands: Hands) -> String:
	return "" if hands.cargo or not has_aboard(hands.player) else "E: take the helm"


func use(hands: Hands) -> void:
	_at_helm = 0.0
	hands.take_helm(self)


func spot() -> Vector3:
	return to_global(HELM + Vector3.UP * 0.6)


func helm_prompt() -> String:
	var words := "" if speed_now() > 3.0 else "W/S: sail   A/D: steer   E: let go"
	if boy_listens:
		words += ("   " if words else "") + "C: call to the boy"
	return words


## Called instead of walking by whoever stands at the helm.
func steer(hands: Hands, delta: float) -> void:
	_throttle = Input.get_axis(&"move_back", &"move_forward")
	_rudder = Input.get_axis(&"move_right", &"move_left")
	if absf(_throttle) < 0.2:
		_throttle = 0.0
	# He walks the last steps, and then stands fast.
	var who := hands.player
	_at_helm = minf(_at_helm + delta / 0.35, 1.0)
	var here := to_local(who.global_position).lerp(HELM + Vector3.UP * (Player.HALF_HEIGHT + 0.03), 1.0 if _at_helm == 1.0 else 1.0 - exp(-12.0 * delta))
	who.global_position = to_global(here)
	who.visual.rotation.y = lerp_angle(who.visual.rotation.y, global_basis.get_euler().y, 1.0 if _at_helm == 1.0 else 1.0 - exp(-12.0 * delta))


# --- What it looks like ----------------------------------------------------------------

func light_up(light: Color) -> void:
	for cloth: ShaderMaterial in [paint, _sail_paint]:
		cloth.set_shader_parameter(&"light", light)


func _place() -> void:
	var moving := clampf(absf(_speed) / top_speed, 0.0, 1.0)
	var bob := sin(_time * 0.9) * 0.05 + sin(_time * 0.57 + 1.0) * 0.04
	var roll := sin(_time * 0.7) * 0.008 + _turn_speed * 0.09 * moving
	var pitch := sin(_time * 0.83 + 0.7) * 0.007 + moving * 0.022
	global_transform = Transform3D(Basis.from_euler(Vector3(pitch, heading, roll)), Vector3(_at.x, tide + bob, _at.y))


func _show(delta: float) -> void:
	var fill := clampf(absf(_speed) / top_speed * 0.8 + 0.2 * maxf(_throttle, 0.0), 0.0, 1.0)
	_sail_paint.set_shader_parameter(&"fill", lerpf(float(_sail_paint.get_shader_parameter(&"fill")), fill, 1.0 - exp(-1.5 * delta)))
	_tiller.rotation.y = lerp_angle(_tiller.rotation.y, -_rudder * 0.45, 1.0 - exp(-5.0 * delta))
	_lantern.rotation = Vector3(sin(_time * 1.3) * 0.06, 0, -_turn_speed * 0.5 + sin(_time * 1.1) * 0.05)
	var out := is_moored()
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var here := false
		if out:
			var quay := to_global(Vector3(side * 3.4, 0, 0))
			here = _is_quay(Vector2(quay.x, quay.z))
		_planks[i].rotation.z = lerp_angle(_planks[i].rotation.z, 0.0 if here else side * 1.45, 1.0 - exp(-7.0 * delta))
		_plank_shapes[i].disabled = not here
		_gates[i].disabled = here
	_creak -= delta
	if _creak < 0.0:
		_creak = randf_range(3.5, 8.0) * (0.5 if speed_now() > 2.0 else 1.0)
		HarbourSounds.play(get_parent(), global_position, "creak", randf_range(0.8, 1.15), -9.0)


func _is_quay(at: Vector2) -> bool:
	for solid in land.solids:
		if solid.has("rect") and (solid.rect as Rect2).has_point(at) and absf(solid.to - (tide_level() + 1.0)) < 0.6:
			return true
	return false


func tide_level() -> float:
	return HarbourLand.TIDES[tide_step]


func _build() -> void:
	var hull := FacetBuilder.new(21)
	hull.side_color = WOOD
	hull.top_color = PLANK
	# Ribs from bow (-Z) to stern: how far along, half the width, keel, and gunwale.
	var ribs: Array[Array] = [[-6.3, 0.05, 1.5, 3.1], [-5.3, 0.62, 0.35, 2.15], [-4.2, 1.25, -0.35, 1.72], [-2.6, 1.72, -0.75, 1.5], [-0.9, 1.84, -0.85, 1.42],
			[0.9, 1.84, -0.85, 1.42], [2.6, 1.72, -0.7, 1.5], [4.2, 1.32, -0.3, 1.75], [5.0, 0.95, 0.25, 2.1]]
	for i in ribs.size() - 1:
		var a := ribs[i]
		var b := ribs[i + 1]
		for side: float in [-1.0, 1.0]:
			var rows: Array[Array] = []
			for r: Array in [a, b]:
				var line: Array[Vector3] = []
				for k in 5:
					var t := k / 4.0
					line.append(Vector3(side * r[1] * sqrt(t) * lerpf(0.94, 1.0, t), lerpf(r[2], r[3], pow(t, 1.25)), r[0]))
				rows.append(line)
			for k in 4:
				hull.side_color = Color(0.24, 0.36, 0.34) if k < 2 else WOOD.lightened(0.05 * (k % 2))
				var gangway := i == 4 and k == 3
				var top := 0.99 if gangway else INF
				var p: Array[Vector3] = [rows[0][k], rows[1][k], rows[1][k + 1], rows[0][k + 1]]
				for n in p.size():
					p[n].y = minf(p[n].y, top)
				hull.quad(p[0], p[1], p[2], p[3], Vector3(side, 0.1, 0))
				# The inside of the planking.
				var thin := Vector3(side * 0.1, 0, 0)
				if k == 3 and not gangway:
					hull.side_color = WOOD.darkened(0.15)
					hull.quad(p[0] - thin, p[1] - thin, p[2] - thin, p[3] - thin, Vector3(-side, 0, 0))
					hull.quad(p[3], p[2], p[2] - thin * 1.6, p[3] - thin * 1.6, Vector3.UP)
	hull.side_color = WOOD
	for i in 19:
		var z := -4.4 + (i + 0.5) * 0.48
		var half := 1.72 - maxf(absf(z) - 1.6, 0.0) * 0.22
		hull.box(Transform3D(Basis.IDENTITY, Vector3(0, DECK - 0.05, z)), Vector3(half * 2.0, 0.1, 0.45))
	hull.box(Transform3D(Basis.IDENTITY, Vector3(0, 3.6, -0.55)), Vector3(0.24, 5.4, 0.24)) # Mast.
	hull.box(Transform3D(Basis.IDENTITY, Vector3(0, 6.05, -0.75)), Vector3(4.6, 0.16, 0.16)) # Yard.
	hull.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.55, -0.75)), Vector3(3.9, 0.12, 0.12))
	hull.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 3.5, -6.35)), Vector3(0.26, 1.3, 0.3)) # The stem, with a hook.
	hull.box(Transform3D(Basis.IDENTITY, Vector3(0, 4.05, -6.85)), Vector3(0.2, 0.18, 0.8))
	for x: float in [-1.0, 1.0]:
		hull.box(Transform3D(Basis.IDENTITY, Vector3(x * 0.62, DECK + 0.12, -2.1)), Vector3(0.16, 0.24, 1.7)) # Cradle.
	var planking := MeshInstance3D.new()
	planking.mesh = hull.to_mesh()
	paint.shader = preload("res://shaders/harbour_boat.gdshader")
	planking.material_override = paint
	add_child(planking)
	CargoLift._part(_tiller, Vector3(0, 0.0, -0.55), Vector3(0.1, 0.1, 1.5), CargoLift._plain(PLANK))
	CargoLift._part(_tiller, Vector3(0, -0.9, 0.35), Vector3(0.14, 2.3, 0.6), CargoLift._plain(WOOD))
	_tiller.position = Vector3(0, DECK + 0.95, 4.75)
	add_child(_tiller)

	_lantern.position = Vector3(0, 3.95, -7.15)
	add_child(_lantern)
	var iron := CargoLift._plain(Drawbridge.IRON)
	CargoLift._part(_lantern, Vector3(0, -0.14, 0), Vector3(0.05, 0.3, 0.05), iron)
	CargoLift._part(_lantern, Vector3(0, -0.3, 0), Vector3(0.4, 0.07, 0.4), iron)
	CargoLift._part(_lantern, Vector3(0, -0.8, 0), Vector3(0.4, 0.07, 0.4), iron)
	var glass: Material = (preload("res://scenes/lantern.tscn").instantiate().get_node("Glass") as MeshInstance3D).material_override
	CargoLift._part(_lantern, Vector3(0, -0.55, 0), Vector3(0.3, 0.44, 0.3), glass)

	_sail_paint.shader = preload("res://shaders/sail.gdshader")
	_sail_paint.set_shader_parameter(&"color", SAIL)
	_sail_paint.set_shader_parameter(&"fill", 0.0)
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(4.2, 3.4)
	cloth.subdivide_width = 7
	cloth.subdivide_depth = 6
	_sail.mesh = cloth
	_sail.material_override = _sail_paint
	_sail.position = Vector3(0, 4.3, -0.75)
	add_child(_sail)

	# What he stands on and bumps into.
	CargoLift._solid(self, Vector3(0, DECK - 0.4, 0), Vector3(3.4, 0.8, 9.0))
	CargoLift._solid(self, Vector3(0, 3.0, -0.55), Vector3(0.3, 5.0, 0.3))
	for side: float in [1.0, -1.0]:
		for z: float in [-2.75, 2.75]:
			CargoLift._solid(self, Vector3(side * 1.78, DECK + 0.45, z), Vector3(0.16, 0.95, 3.7))
		_gates.append(CargoLift._solid(self, Vector3(side * 1.78, DECK + 0.6, 0), Vector3(0.16, 1.3, 1.9)))
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 1.76, DECK + 0.02, 0)
		add_child(hinge)
		for k in 3:
			CargoLift._part(hinge, Vector3(side * 0.78, 0.0, (k - 1) * 0.5), Vector3(1.6, 0.09, 0.46), CargoLift._plain(PLANK.darkened(0.08 * (k % 2))))
		_planks.append(hinge)
		var plank := CargoLift._solid(self, Vector3(side * 2.45, DECK - 0.03, 0), Vector3(1.7, 0.12, 1.6))
		plank.disabled = true
		_plank_shapes.append(plank)
	CargoLift._solid(self, Vector3(0, DECK + 0.45, -4.55), Vector3(3.0, 0.95, 0.2))
	CargoLift._solid(self, Vector3(0, DECK + 0.45, 4.6), Vector3(3.0, 0.95, 0.2))
