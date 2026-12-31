@tool
class_name SonFigure
extends FacetFigure
## The boy's body, built from simple faceted shapes. The nodes in son_figure.tscn are the
## joints. On his father's back he hangs facing backwards. On the ground he sits with his
## legs out in front, and lying on his father's hand he is as straight as a plank.

@export_group("Colours")
@export var hat := Color(0.82, 0.18, 0.16):
	set(value): hat = value; _rebuild()
@export var skin := Color(0.93, 0.65, 0.49):
	set(value): skin = value; _rebuild()
@export var suit := Color(0.92, 0.63, 0.13):
	set(value): suit = value; _rebuild()
@export var leather := Color(0.33, 0.2, 0.15):
	set(value): leather = value; _rebuild()
@export var brass := Color(0.9, 0.7, 0.28):
	set(value): brass = value; _rebuild()

@export_group("Sitting on the back")
## Degrees the legs hang out to the sides.
@export var legs_apart := 7.0
## Degrees the feet are turned out, so that nothing points forwards.
@export var toes_out := 80.0
## Degrees the arms are lifted out to the sides.
@export var arms_lift := 32.0
## How much closer to his father's back he sits, in metres.
@export var snug := 0.08

@export_group("Covering his ears")
## Seconds to get the hands up when his father aims a gun, and down again.
@export var hands_up_time := 0.05
@export var hands_down_time := 0.1
## Degrees the upper arm goes up from hanging, and the elbow bends.
@export var ears_shoulder := 115.0
@export var ears_elbow := 32.0
## How far the shoulders come out and up, to reach past the brim of the hat.
@export var ears_reach := Vector2(0.03, 0.035)
## Sitting on the ground, he does it too when his father is this close.
@export var ears_distance := 8.0

@export_group("Holding bait")
## Degrees the arm that holds it is lifted, and the elbow bends.
@export var hold_shoulder := 72.0
@export var hold_elbow := 45.0
## The same while his father aims.
@export var aim_shoulder := 118.0
@export var aim_elbow := 22.0

@export_group("Glancing at goats")
## How close a goat has to be, in metres.
@export var glance_distance := 9.0
## Shortest and longest look at it, and the time in between, in seconds.
@export var glance_time := Vector2(1.2, 2.6)
@export var glance_pause := Vector2(0.8, 2.4)
## How far he can turn his head, in degrees.
@export var glance_turn := 80.0

## 1 sitting on the back, 0 standing by himself.
var _seated := 1.0
## 1 sitting on the ground.
var _sat := 0.0
## 1 with both hands over his ears.
var _covered := 0.0
## 1 with the bait held up, and how far his throwing arm has come down after a throw.
var _held := 0.0
var _raised := 0.0
var _thrown := 0.0
var _bundle: BaitBundle
## Seconds left of this look at a goat, or until the next. And where his head points.
var _glancing := false
var _glance_left := 0.0
var _look := Vector2.ZERO
## 1 with an arm stretched out towards something.
var _pointing := 0.0

@onready var _son := get_parent() as Son
@onready var _shoulder: Vector3 = ($ArmRight as Node3D).position


func _ready() -> void:
	_rebuild()
	if _son and not Engine.is_editor_hint():
		_bundle = BaitBundle.new()
		_bundle.position = Vector3(0.05, -0.16, 0.0)
		_bundle.visible = false
		$ArmRight/Forearm.add_child(_bundle)
	set_physics_process(_son != null and not Engine.is_editor_hint())
	_pose()


func _physics_process(delta: float) -> void:
	var carried := _son.state == Son.State.CARRIED
	var seat := 1.0 if carried or _son.state == Son.State.HOPPING else 0.0
	var sit := 1.0 if _son.state in [Son.State.WAITING, Son.State.FALLING] else 0.0
	var hears := carried or (_son.state == Son.State.WAITING
			and global_position.distance_to(_son.player.global_position) < ears_distance)
	var bait := _son.player.tools[_son.player.tool_index] as Bait
	var axe := _son.player.tools[_son.player.tool_index] is Axe # That makes no noise.
	var cover := 1.0 if hears and _son.player.aiming and not bait and not axe else 0.0
	var hold := 1.0 if carried and bait else 0.0
	var raise := 1.0 if _son.player.aiming and not axe else 0.0
	var thrown := bait.just_thrown() if bait else 0.0
	_bundle.visible = hold > 0.0 and bait.can_throw()
	_glance(delta, (carried or _son.state == Son.State.WAITING) and cover == 0.0 and _covered == 0.0)
	_point(delta)
	if _pointing == 0.0 and _seated == seat and _sat == sit and _covered == cover and _held == hold and _raised == raise and _thrown == thrown:
		return
	# He turns round on the way up, and is settled as soon as he is there.
	_sat = move_toward(_sat, sit, delta / 0.15)
	_seated = seat if carried and _son.lift() == 0.0 else move_toward(_seated, seat, delta / Son.HOP_TIME)
	_covered = move_toward(_covered, cover, delta / (hands_up_time if cover > _covered else hands_down_time))
	_held = move_toward(_held, hold, delta / 0.12)
	_raised = move_toward(_raised, raise, delta / 0.12)
	_thrown = thrown
	_pose()
	if _pointing > 0.0:
		_stretch_arm()


func _point(delta: float) -> void:
	var may := _son.pointing_left > 0.0 and _covered == 0.0 and _son.state in [Son.State.CARRIED, Son.State.WAITING]
	_pointing = move_toward(_pointing, 1.0 if may else 0.0, delta / 0.3)


## The arm on that side, and his head after it. He jabs a little with it, being eager.
func _stretch_arm() -> void:
	var to := (global_transform.affine_inverse() * _son.pointed).normalized()
	var arm: Node3D = $ArmLeft if to.x < 0.0 else $ArmRight
	var share := smoothstep(0.0, 1.0, _pointing)
	var jab := 0.12 * maxf(sin(_son.pointing_left * 9.0), 0.0) * share
	# Not straight through himself.
	to = Vector3(to.x + 0.25 * (-1.0 if to.x < 0.0 else 1.0), to.y + jab, to.z).normalized()
	var straight := Quaternion(Vector3.DOWN, to) if to.y < 0.999 else Quaternion(Vector3.RIGHT, PI)
	arm.basis = Basis(arm.basis.get_rotation_quaternion().slerp(straight, share)) * Basis.from_scale(Vector3(1.0 + 0.2 * share, 1.0 + 0.9 * share, 1.0 + 0.2 * share))
	($Head as Node3D).basis = Basis(Vector3.UP, clampf(atan2(-to.x, -to.z), -1.4, 1.4) * share) * Basis(Vector3.RIGHT, clampf(to.y, -0.4, 0.4) * share)


## Turns his head to a goat nearby now and then. One in the air he follows all the way.
func _glance(delta: float, may: bool) -> void:
	var goat := _goat_nearby() if may else null
	var goal := Vector2.ZERO
	if goat == null:
		_glancing = false
		_glance_left = 0.0 # The first look comes at once.
	else:
		_glance_left -= delta
		if goat.state == Goat.State.LEAPING:
			_glancing = true
			_glance_left = maxf(_glance_left, 0.6)
		elif _glance_left <= 0.0:
			_glancing = not _glancing
			var span := glance_time if _glancing else glance_pause
			_glance_left = randf_range(span.x, span.y)
		if _glancing:
			var to := global_transform.affine_inverse() * (goat.global_position + Vector3.UP * 0.7) - ($Head as Node3D).position
			var turn := atan2(-to.x, -to.z)
			# Right behind him he keeps to the side he is already looking.
			if absf(turn) > 2.6 and absf(_look.x) > 0.1:
				turn = absf(turn) * signf(_look.x)
			var limit := deg_to_rad(glance_turn)
			goal = Vector2(clampf(turn, -limit, limit), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.45, 0.45))
	_look = _look.lerp(goal, 1.0 - exp(-11.0 * delta))
	($Head as Node3D).basis = Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y)


func _goat_nearby() -> Goat:
	var best: Goat = null
	var nearest := glance_distance
	for goat: Goat in get_tree().get_nodes_in_group(&"goats"):
		var away := goat.global_position.distance_to(global_position)
		if away < nearest:
			nearest = away
			best = goat
	return best


## Where the bait leaves his hand.
func hand() -> Vector3:
	return _bundle.global_position


func _pose() -> void:
	rotation.y = PI * _seated
	position.z = -snug * _seated
	for side: float in [-1.0, 1.0]:
		var leg: Node3D = $LegLeft if side < 0.0 else $LegRight
		var arm: Node3D = $ArmLeft if side < 0.0 else $ArmRight
		leg.basis = Basis(Vector3.BACK, deg_to_rad(legs_apart) * side * _seated) \
				* Basis(Vector3.UP, deg_to_rad(-toes_out) * side * _seated) \
				* Basis(Vector3.UP, -0.2 * side * _sat) * Basis(Vector3.RIGHT, 1.5 * _sat)
		var cover := smoothstep(0.0, 1.0, _covered)
		arm.rotation.z = deg_to_rad(lerpf(arms_lift * maxf(_seated, _sat * 0.5), ears_shoulder, cover)) * side
		arm.position = _shoulder * Vector3(side, 1, 1) + Vector3(ears_reach.x * side, ears_reach.y, 0) * cover
		var elbow := ears_elbow * cover
		arm.rotation.x = 0.0
		if side > 0.0 and _held > 0.0:
			# The bait in one hand, up high while his father aims. It swings down over his
			# head when he throws.
			arm.rotation.z = lerpf(arm.rotation.z, deg_to_rad(lerpf(hold_shoulder, aim_shoulder, _raised) - 60.0 * _thrown), _held)
			arm.rotation.x = -1.2 * _thrown * _held
			elbow = lerpf(elbow, lerpf(hold_elbow, aim_elbow, _raised), _held)
		(arm.get_node(^"Forearm") as Node3D).rotation.z = deg_to_rad(elbow) * side


func _rebuild() -> void:
	if not is_node_ready():
		return
	_clear()
	_build_body()
	_build_head()
	for side: float in [-1.0, 1.0]:
		_build_arm($ArmLeft if side < 0.0 else $ArmRight, side)
		_build_leg($LegLeft if side < 0.0 else $LegRight, side)


func _build_body() -> void:
	_joint = $Body
	# Stocky: broad, but not deep.
	_stack(suit, 10, [
		[Vector3(0, -0.215, 0.0), 0.1, 0.07], [Vector3(0, -0.165, 0.0), 0.152, 0.1],
		[Vector3(0, -0.09, 0.0), 0.174, 0.113], [Vector3(0, -0.01, 0.0), 0.162, 0.107],
		[Vector3(0, 0.05, 0.0), 0.12, 0.085], [Vector3(0, 0.08, 0.0), 0.08, 0.06]])
	# The harness that holds him on the back.
	_stack(leather, 10, [[Vector3(0, -0.118, 0), 0.179, 0.119], [Vector3(0, -0.063, 0), 0.179, 0.119]])
	_box(brass, Vector3(0, -0.09, -0.117), Vector3(0.085, 0.078, 0.03))
	_box(leather, Vector3(0, -0.09, -0.123), Vector3(0.045, 0.038, 0.03))
	for x: float in [-1.0, 1.0]:
		_strap(leather, 0.042, [Vector3(x * 0.06, -0.09, 0.106), Vector3(x * 0.075, -0.01, 0.098),
				Vector3(x * 0.085, 0.052, 0.062), Vector3(x * 0.085, 0.076, 0.0), Vector3(x * 0.085, 0.052, -0.062),
				Vector3(x * 0.075, -0.01, -0.098), Vector3(x * 0.06, -0.09, -0.106)])


func _build_head() -> void:
	_joint = $Head
	_stack(skin, 9, [
		[Vector3(0, 0.035, 0), 0.09, 0.085], [Vector3(0, 0.07, 0), 0.145, 0.135], [Vector3(0, 0.17, 0), 0.155, 0.145]])
	# A pointed hat, pulled down over the eyes, with a folded brim.
	_stack(hat, 8, [
		[Vector3(0, 0.24, 0), 0.165, 0.158], [Vector3(0, 0.37, 0.01), 0.115, 0.11],
		[Vector3(0, 0.5, 0.025), 0.045, 0.043], [Vector3(0, 0.525, 0.03), 0.012, 0.012]])
	_stack(hat.darkened(0.12), 8, [
		[Vector3(0, 0.145, 0), 0.186, 0.178], [Vector3(0, 0.165, 0), 0.196, 0.188], [Vector3(0, 0.255, 0), 0.178, 0.17]])
	# A button nose, and no mouth: he takes everything with the same straight face.
	_stack(skin.lerp(Color(0.9, 0.4, 0.3), 0.25), 8, [
		[Vector3(0, 0.077, -0.155), 0.024, 0.022], [Vector3(0, 0.095, -0.162), 0.047, 0.044],
		[Vector3(0, 0.13, -0.164), 0.05, 0.047], [Vector3(0, 0.155, -0.16), 0.03, 0.028]])


func _build_arm(joint: Node3D, side: float) -> void:
	_joint = joint
	var shoulder := joint.position
	var hand := Vector3(side * 0.2, -0.115, 0.0)
	var elbow := shoulder.lerp(hand, 0.5)
	_tube(suit.darkened(0.06), 6, [
		[shoulder + Vector3(-side * 0.02, 0.025, 0), 0.03], [shoulder + Vector3(side * 0.012, 0.0, 0), 0.052],
		[elbow, 0.047], [shoulder.lerp(hand, 0.62), 0.03]])
	_joint = joint.get_node(^"Forearm")
	_tube(suit.darkened(0.06), 6, [
		[shoulder.lerp(hand, 0.4), 0.03], [elbow, 0.046], [shoulder.lerp(hand, 0.75), 0.045]])
	_tube(leather.lightened(0.09), 6, [
		[shoulder.lerp(hand, 0.62), 0.04], [shoulder.lerp(hand, 0.78), 0.053],
		[hand + Vector3(0, -0.012, 0), 0.05], [hand + Vector3(0, -0.04, 0), 0.026]])


func _build_leg(joint: Node3D, side: float) -> void:
	_joint = joint
	var x := joint.position.x
	_stack(suit.darkened(0.06), 6, [[Vector3(x, -0.25, 0), 0.052, 0.054], [Vector3(x, -0.15, 0), 0.062, 0.066]])
	_stack(leather.lightened(0.09), 7, [
		[Vector3(x + side * 0.004, -0.32, -0.025), 0.06, 0.09], [Vector3(x + side * 0.004, -0.285, -0.022), 0.058, 0.083],
		[Vector3(x, -0.235, 0.0), 0.06, 0.062]])
