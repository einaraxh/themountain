extends Axe
## A pair of quick cuts followed by a straight thrust. Uses the same hand and
## target tracking as the axe, but cannot cut through obstacles in the level.

const Model := preload("res://scripts/rusty_shortsword_model.gd")
var _weapon_model: Node3D


func _init() -> void:
	title = "Rusty shortsword"
	cuts_wood = false
	strike_time = 0.50
	strike_damage = 10
	strike_damage_min = 8
	strike_damage_max = 12
	keeps_recovery_on_roll = true
	strike_knockback = 3.5
	slashes = false
	body = 0.72
	bite_time = 0.025
	combo_pause = 0.95


func _ready() -> void:
	super()
	_replace_model()


func _replace_model() -> void:
	if _weapon_model:
		remove_child(_weapon_model)
		_weapon_model.queue_free()
	_weapon_model = icon_model()
	add_child(_weapon_model)


func icon_model() -> Node3D:
	return Model.new()


func carry(hand: Vector3, hold: Quaternion) -> void:
	# Turn the flat out towards the camera and keep the point forward.
	if _sword_pose():
		hold *= Quaternion(Vector3.RIGHT, -0.34) * Quaternion(Vector3.UP, 0.85)
	super(hand, hold)


func _sword_pose() -> bool:
	return true


func _swing_pose(share: float) -> AxeSwing:
	if _kind != AxeSwing.Kind.CHOP or not _sword_pose():
		return super(share)
	var drawn := _thrust(Vector3(0.45, 0.08, -0.12), -0.12, -0.48, 0.03)
	var extended := _thrust(Vector3(0.22, 0.10, -0.63), 0.23, 0.34, -0.25)
	var guard := _thrust(Vector3(0.43, 0.04, -0.36), -0.46, -0.12, -0.05)
	if share < AxeSwing.WOUND:
		return _start.towards(drawn, smoothstep(0.0, AxeSwing.WOUND, share))
	if share < AxeSwing.HIT:
		return drawn.towards(extended, smoothstep(AxeSwing.WOUND, AxeSwing.HIT, share))
	return extended.towards(guard, smoothstep(AxeSwing.THROUGH, AxeSwing.SETTLED, share))


func _thrust(hand: Vector3, pitch: float, twist: float, lean: float) -> AxeSwing:
	var pose := AxeSwing.new()
	pose.hand = hand
	pose.twist = twist
	pose.lean = lean
	pose.hold = Quaternion(Vector3.UP, -twist) * Quaternion(Vector3.RIGHT, -PI / 2.0 - pitch)
	pose.crouch = maxf(0.0, -lean * 0.32)
	pose.effort = 1.0
	return pose
