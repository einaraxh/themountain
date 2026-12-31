@tool
class_name DwarfFigure
extends FacetFigure
## The dwarf's body, built from simple faceted shapes. The nodes in dwarf.tscn are the
## joints: every limb turns around its own node, so it can be animated without a
## skeleton. All measures are in metres, facing -Z.
##
## The figure itself is his chest, which carries his head and arms. The hips turn on their
## own at the waist, and the legs, with knees, hang from the hips.

## His chest sits this much below the middle of the player, so that he stands on the ground.
const SEAT := Vector3(0.0, -0.05, 0.0)
## In the player's space: where hips and chest turn, the hips, and where his ankles are when
## he stands.
const WAIST := Vector3(0.0, -0.15, 0.0)
const HIPS := Vector3(0.0, -0.25, 0.0)
const ANKLE := Vector3(0.2, -0.55, 0.0)
## The thigh is as long as the shin.
const THIGH := 0.15

## The iron helmet, or else he is bald.
@export var helmet := false:
	set(value): helmet = value; _rebuild()

@export_group("Colours")
@export var steel := Color(0.46, 0.46, 0.5):
	set(value): steel = value; _rebuild()
@export var hair := Color(0.28, 0.28, 0.3):
	set(value): hair = value; _rebuild()
@export var brow := Color(0.19, 0.19, 0.21):
	set(value): brow = value; _rebuild()
@export var skin := Color(0.9, 0.6, 0.44):
	set(value): skin = value; _rebuild()
@export var tunic := Color(0.25, 0.37, 0.23):
	set(value): tunic = value; _rebuild()
@export var leather := Color(0.33, 0.2, 0.15):
	set(value): leather = value; _rebuild()
@export var brass := Color(0.85, 0.63, 0.22):
	set(value): brass = value; _rebuild()
@export var wool := Color(0.24, 0.2, 0.2):
	set(value): wool = value; _rebuild()

## Middle of the left and the right hand with the arms at rest. The right one is where the
## tools are held.
var hands: Array[Vector3] = [Vector3(-0.47, -0.17, -0.09), Vector3(0.44, -0.08, -0.17)]


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	_clear()
	_build_hips()
	_build_chest()
	_build_head()
	_build_arm($ArmLeft, -1.0, hands[0])
	_build_arm($ArmRight, 1.0, hands[1])
	_build_leg($Hips/LegLeft, -1.0)
	_build_leg($Hips/LegRight, 1.0)


func _build_hips() -> void:
	_joint = $Hips
	var y := _origin().y
	_stack(wool, 8, [[Vector3(0, y - 0.07, 0), 0.3, 0.16], [Vector3(0, y + 0.08, 0), 0.3, 0.2]])
	# A short coat, open at the bottom for his knees.
	_stack(tunic, 10, [[Vector3(0, y - 0.09, 0), 0.385, 0.29], [Vector3(0, y + 0.09, 0), 0.34, 0.225]])
	_stack(leather, 10, [[Vector3(0, y + 0.05, 0), 0.362, 0.25], [Vector3(0, y + 0.14, 0), 0.362, 0.245]])
	_box(brass, Vector3(0, y + 0.095, -0.25), Vector3(0.16, 0.13, 0.05))
	_box(leather, Vector3(0, y + 0.095, -0.26), Vector3(0.09, 0.065, 0.05))


func _build_chest() -> void:
	_joint = $Body
	var y := WAIST.y - SEAT.y
	# Broad, but not deep.
	_stack(tunic, 10, [
		[Vector3(0, y - 0.04, 0), 0.335, 0.21], [Vector3(0, y + 0.16, 0.0), 0.39, 0.235],
		[Vector3(0, y + 0.34, 0.01), 0.37, 0.22], [Vector3(0, y + 0.46, 0.01), 0.24, 0.17]])
	for x: float in [-1.0, 1.0]:
		_strap(leather, 0.09, [Vector3(x * 0.18, y, 0.215), Vector3(x * 0.19, y + 0.16, 0.235), Vector3(x * 0.23, y + 0.32, 0.215),
				Vector3(x * 0.3, y + 0.415, 0.09), Vector3(x * 0.3, y + 0.415, -0.06), Vector3(x * 0.23, y + 0.3, -0.2),
				Vector3(x * 0.19, y + 0.16, -0.235), Vector3(x * 0.18, y, -0.215)])


func _build_head() -> void:
	_joint = $Head
	if helmet:
		_build_helmet()
	else:
		_build_crown()
	# A big round nose, just below the rim.
	_stack(skin.lerp(Color(0.9, 0.4, 0.3), 0.25), 8, [
		[Vector3(0, 0.18, -0.335), 0.05, 0.05], [Vector3(0, 0.205, -0.34), 0.08, 0.075],
		[Vector3(0, 0.25, -0.345), 0.1, 0.092], [Vector3(0, 0.295, -0.34), 0.08, 0.075], [Vector3(0, 0.32, -0.335), 0.04, 0.04]])
	# The beard, wide at the cheeks and down over the belt to a point, with a moustache on top.
	_stack(hair, 8, [
		[Vector3(0, -0.27, -0.345), 0.03, 0.025], [Vector3(0, -0.17, -0.345), 0.11, 0.055],
		[Vector3(0, -0.02, -0.325), 0.185, 0.08],
		[Vector3(0, 0.13, -0.25), 0.25, 0.14], [Vector3(0, 0.235, -0.16), 0.285, 0.15]])
	# Whiskers up to the rim, with bare cheeks between them.
	for x: float in [-1.0, 1.0]:
		_stack(hair, 6, [[Vector3(x * 0.235, 0.2, -0.07), 0.055, 0.13], [Vector3(x * 0.25, 0.38, -0.05), 0.05, 0.12]])
	for x: float in [-1.0, 1.0]:
		_tube(hair.lightened(0.08), 6, [
			[Vector3(x * 0.01, 0.175, -0.355), 0.045], [Vector3(x * 0.11, 0.155, -0.345), 0.062],
			[Vector3(x * 0.23, 0.06, -0.31), 0.012]])
	# The brows lie against his face, right under the rim. They turn around their own joints.
	for x: float in [-1.0, 1.0]:
		_joint = $Head/BrowLeft if x < 0.0 else $Head/BrowRight
		# A level row of thick tufts, combed outwards.
		for k in 3:
			var from := Vector3(x * (0.04 + 0.062 * k), 0.345, -0.29 + 0.016 * k * k)
			_tube(brow.lightened(0.07 * (k % 2)), 5, [
				[from, 0.022], [from + Vector3(x * 0.035, -0.008, -0.01), 0.048],
				[from + Vector3(x * 0.078, -0.028, 0.008), 0.038], [from + Vector3(x * 0.12, -0.05, 0.035), 0.004]])


## An iron cap that rises to a blunt point, with a ridge over the top and riveted bands.
func _build_helmet() -> void:
	_stack(skin, 10, [[Vector3(0, 0.2, -0.01), 0.25, 0.27], [Vector3(0, 0.38, -0.01), 0.26, 0.28]])
	_stack(hair, 8, [[Vector3(0, 0.25, 0.07), 0.25, 0.22], [Vector3(0, 0.38, 0.05), 0.27, 0.25]])
	_stack(steel, 8, [
		[Vector3(0, 0.42, 0.0), 0.295, 0.305], [Vector3(0, 0.53, 0.01), 0.268, 0.28],
		[Vector3(0, 0.63, 0.025), 0.175, 0.19], [Vector3(0, 0.71, 0.04), 0.07, 0.08], [Vector3(0, 0.74, 0.045), 0.02, 0.025]])
	var iron := steel.darkened(0.25)
	_stack(iron, 8, [[Vector3(0, 0.365, 0.0), 0.32, 0.33], [Vector3(0, 0.445, 0.0), 0.312, 0.322]])
	# From the brow over the top to the neck.
	_strap(iron, 0.075, [Vector3(0, 0.42, -0.305), Vector3(0, 0.53, -0.268), Vector3(0, 0.63, -0.155), Vector3(0, 0.705, -0.03),
			Vector3(0, 0.735, 0.045), Vector3(0, 0.705, 0.115), Vector3(0, 0.63, 0.217), Vector3(0, 0.53, 0.292), Vector3(0, 0.42, 0.306)])
	for k in 5:
		var turn := deg_to_rad(-60.0 + 30.0 * k)
		_box(steel.lightened(0.15), Vector3(sin(turn) * 0.31, 0.405, -cos(turn) * 0.32), Vector3.ONE * 0.032)


## His bare head: bald on top, and hair from ear to ear around the back.
func _build_crown() -> void:
	_stack(skin, 10, [
		[Vector3(0, 0.2, -0.01), 0.25, 0.27], [Vector3(0, 0.36, -0.01), 0.262, 0.28], [Vector3(0, 0.47, 0.0), 0.255, 0.272],
		[Vector3(0, 0.56, 0.01), 0.205, 0.225], [Vector3(0, 0.615, 0.02), 0.11, 0.125], [Vector3(0, 0.625, 0.02), 0.03, 0.03]])
	_stack(hair, 9, [
		[Vector3(0, 0.2, 0.09), 0.25, 0.2], [Vector3(0, 0.3, 0.1), 0.3, 0.235], [Vector3(0, 0.42, 0.095), 0.295, 0.23],
		[Vector3(0, 0.49, 0.09), 0.24, 0.195]])
	for x: float in [-1.0, 1.0]:
		# Tufts combed back over his ears.
		_tube(hair.lightened(0.06), 5, [[Vector3(x * 0.245, 0.43, -0.09), 0.03], [Vector3(x * 0.275, 0.41, 0.0), 0.07],
				[Vector3(x * 0.315, 0.36, 0.08), 0.055], [Vector3(x * 0.345, 0.3, 0.13), 0.005]])
		_tube(skin.darkened(0.06), 6, [[Vector3(x * 0.245, 0.31, -0.1), 0.04], [Vector3(x * 0.3, 0.32, -0.095), 0.062], [Vector3(x * 0.33, 0.33, -0.08), 0.035]])


func _build_arm(joint: Node3D, side: float, hand: Vector3) -> void:
	_joint = joint
	var shoulder := joint.position
	var elbow := shoulder + (joint.get_node(^"Forearm") as Node3D).position
	_tube(tunic, 7, [
		[shoulder + Vector3(-side * 0.06, 0.07, 0), 0.08], [shoulder + Vector3(side * 0.03, 0.03, 0), 0.145],
		[shoulder.lerp(elbow, 0.55), 0.145], [elbow.lerp(hand, 0.15), 0.135]])
	_joint = joint.get_node(^"Forearm")
	_tube(skin, 7, [[elbow, 0.08], [elbow.lerp(hand, 0.65), 0.085]])
	# A big mitten, closed around whatever he holds, with the thumb on the inside.
	var along := (hand - elbow).normalized()
	_tube(skin, 7, [
		[hand - along * 0.1, 0.075], [hand - along * 0.05, 0.115], [hand + along * 0.05, 0.12], [hand + along * 0.105, 0.075]])
	_tube(skin.darkened(0.08), 5, [
		[hand + Vector3(-side * 0.09, 0.03, 0.02), 0.03], [hand + Vector3(-side * 0.1, 0.045, -0.05), 0.042],
		[hand + Vector3(-side * 0.05, 0.03, -0.12), 0.025]])


func _build_leg(joint: Node3D, side: float) -> void:
	_joint = joint
	var hip := _origin()
	var knee := hip + Vector3.DOWN * THIGH
	var ankle := knee + Vector3.DOWN * THIGH
	_stack(wool, 7, [[knee + Vector3.DOWN * 0.03, 0.09, 0.09], [knee + Vector3.UP * 0.03, 0.115, 0.115],
			[hip.lerp(knee, 0.35), 0.13, 0.135], [hip + Vector3.UP * 0.04, 0.12, 0.12]])
	_joint = joint.get_node(^"Shin")
	_stack(wool, 7, [[knee.lerp(ankle, 0.8), 0.09, 0.095], [knee, 0.1, 0.1]])
	# A leather patch, so that the knee can be seen from afar.
	_stack(leather.lightened(0.06), 6, [[knee + Vector3(0, -0.055, -0.07), 0.045, 0.03], [knee + Vector3(0, -0.02, -0.08), 0.078, 0.04],
			[knee + Vector3(0, 0.025, -0.08), 0.078, 0.04], [knee + Vector3(0, 0.06, -0.075), 0.045, 0.03]])
	# Boots: a thick sole, a blunt toe, and a folded top halfway up the shin.
	_stack(leather, 8, [[ankle + Vector3(0, -0.02, 0.012), 0.112, 0.12], [knee.lerp(ankle, 0.5), 0.115, 0.12]])
	_stack(leather.lightened(0.1), 8, [[knee.lerp(ankle, 0.62), 0.135, 0.14], [knee.lerp(ankle, 0.38), 0.14, 0.145]])
	_joint = joint.get_node(^"Shin/Foot")
	var under := ankle + Vector3(side * 0.015, -0.1, -0.05)
	_stack(leather.darkened(0.35), 8, [[under, 0.145, 0.225], [under + Vector3.UP * 0.04, 0.145, 0.225]])
	_stack(leather, 8, [[under + Vector3.UP * 0.04, 0.135, 0.215], [under + Vector3(0, 0.095, 0.01), 0.13, 0.185],
			[under + Vector3(-side * 0.01, 0.15, 0.06), 0.11, 0.12]])


## Bends a leg so that its ankle gets as close as it can to a point, seen from the player,
## with the knee towards `ahead`. The foot is turned as given, whatever the leg does. Hips
## and chest have to be in place.
func step_to(side: int, ankle: Vector3, ahead: Vector3, foot: Basis) -> void:
	var hips := transform * ($Hips as Node3D).transform
	var leg := ($Hips/LegLeft if side == 0 else $Hips/LegRight) as Node3D
	var shin := leg.get_node(^"Shin") as Node3D
	var inside := hips.basis.inverse()
	var to := (hips.affine_inverse() * ankle - leg.position).limit_length(THIGH * 1.995)
	var way := to.normalized()
	ahead = (inside * ahead).slide(way).normalized()
	var knee := to / 2.0 + ahead * sqrt(maxf(THIGH * THIGH - to.length_squared() / 4.0, 0.0))
	leg.basis = _hanging(knee.normalized(), ahead)
	var lower := _hanging((to - knee).normalized(), ahead)
	shin.basis = leg.basis.inverse() * lower
	(shin.get_node(^"Foot") as Node3D).basis = lower.inverse() * inside * foot


func _hanging(down: Vector3, ahead: Vector3) -> Basis:
	var x := ahead.cross(-down).normalized()
	return Basis(x, -down, x.cross(-down))
