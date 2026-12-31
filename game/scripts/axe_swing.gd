class_name AxeSwing
extends RefCounted
## How the dwarf moves when he swings the axe: a handful of poses for each kind of swing,
## and the way from one to the next. axe.gd starts a swing, dwarf_walk.gd moves his body
## and arms to it. Everything is seen from his torso, which does most of the work.

enum Kind { FOREHAND, BACKHAND, CHOP, SPIN, SWEEP }

## Middle of his right hand, and the axe in it.
var hand := Vector3.ZERO
var hold := Quaternion.IDENTITY
## Radians his torso turns to the left, leans backwards and tips to the left.
var twist := 0.0
var lean := 0.0
var tip := 0.0
## The same turn as `twist`, but feet and all.
var spin := 0.0
## 1 with the left hand on the handle as well, 0 with it flung out for balance.
var both := 0.0
## How deep he goes into his knees, in metres.
var crouch := 0.0
## 0 at rest, 1 in the middle of a swing.
var effort := 0.0

## When a pose is reached, as a share of the swing. The blade is in front of him at HIT.
const WOUND := 0.1
const HIT := 0.2
const THROUGH := 0.36
const SETTLED := 0.8
## The same four for the charged one on the right button. He is wound up when it begins.
const SWEEP_TIMES: Array[float] = [0.04, 0.2, 0.42, 0.92]
## Seconds to come back to rest, if no other swing follows.
const REST_TIME := 0.3

## For each kind the poses WOUND, HIT and THROUGH: where the hand is, which way the handle
## and the edge point, and the degrees he turns, leans and tips.
const POSES := {
	# Down from over his right shoulder to low on his left.
	Kind.FOREHAND: [
		[Vector3(0.58, 0.34, 0.0), Vector3(0.45, 0.85, 0.35), Vector3(-0.4, 0.4, -0.85), -56.0, 8.0, -9.0],
		[Vector3(0.26, 0.1, -0.44), Vector3(0.1, 0.12, -1.0), Vector3(-0.95, -0.45, 0.0), 14.0, -15.0, 2.0],
		[Vector3(-0.08, -0.08, -0.43), Vector3(-0.95, -0.28, -0.12), Vector3(-0.1, -0.5, 0.85), 74.0, -17.0, 11.0]],
	# Up again from there, and out over his right shoulder.
	Kind.BACKHAND: [
		[Vector3(-0.04, -0.06, -0.43), Vector3(-0.92, -0.25, 0.1), Vector3(0.0, 0.2, -1.0), 68.0, -13.0, 10.0],
		[Vector3(0.28, 0.1, -0.44), Vector3(-0.1, 0.1, -1.0), Vector3(0.95, 0.45, 0.0), -6.0, -9.0, 0.0],
		[Vector3(0.64, 0.32, -0.08), Vector3(0.72, 0.7, 0.2), Vector3(-0.1, 0.4, 0.9), -64.0, 4.0, -11.0]],
	# Both hands, right over his head and down into the ground.
	Kind.CHOP: [
		[Vector3(0.24, 0.56, -0.24), Vector3(-0.1, 0.8, 0.62), Vector3(0.0, 0.62, -0.78), -12.0, 19.0, 0.0],
		[Vector3(0.18, 0.14, -0.46), Vector3(-0.1, 0.38, -1.0), Vector3(0.0, -1.0, -0.4), 4.0, -18.0, 0.0],
		[Vector3(0.13, -0.2, -0.4), Vector3(-0.08, -0.62, -0.8), Vector3(0.0, -0.8, 0.62), 10.0, -31.0, 0.0]],
	Kind.SPIN: [
		[Vector3(0.5, 0.1, -0.1), Vector3(0.9, 0.2, 0.2), Vector3(0.1, 0.0, -1.0), -65.0, 0.0, -6.0],
		[Vector3(0.24, 0.04, -0.42), Vector3(0.1, 0.05, -1.0), Vector3(-1.0, 0.0, 0.0), 0.0, -10.0, 4.0],
		[Vector3(0.05, 0.0, -0.42), Vector3(-0.8, -0.1, -0.5), Vector3(-0.5, -0.1, 0.8), 55.0, -12.0, 8.0]],
	# Both hands, far back on his right, low, and all the way round to his left.
	Kind.SWEEP: [
		[Vector3(0.46, 0.0, -0.06), Vector3(0.95, 0.12, 0.3), Vector3(0.2, 0.0, -1.0), -96.0, 6.0, -10.0],
		[Vector3(0.24, -0.04, -0.44), Vector3(0.1, 0.0, -1.0), Vector3(-1.0, 0.0, 0.0), 4.0, -16.0, 3.0],
		[Vector3(-0.02, -0.02, -0.44), Vector3(-0.95, -0.05, -0.2), Vector3(-0.1, 0.0, 0.95), 104.0, -14.0, 12.0]],
}

## The same three poses: how deep he goes into his knees.
const CROUCH := {
	Kind.FOREHAND: [0.0, 0.05, 0.075],
	Kind.BACKHAND: [0.08, 0.04, 0.0],
	Kind.CHOP: [-0.03, 0.06, 0.12],
	Kind.SPIN: [0.07, 0.06, 0.05],
	Kind.SWEEP: [0.12, 0.1, 0.09],
}


static func at_rest(axe: Transform3D) -> AxeSwing:
	var pose := AxeSwing.new()
	pose.hand = axe.origin
	pose.hold = axe.basis.get_rotation_quaternion()
	return pose


## When each pose is reached: wound up, hitting, through, and settled.
static func times(kind: Kind) -> Array[float]:
	if kind == Kind.SWEEP:
		return SWEEP_TIMES
	# The spin goes round once more before it ends.
	return [WOUND, HIT, 0.62 if kind == Kind.SPIN else THROUGH, SETTLED]


## Which way it carries what it hits: 1 to his left, -1 to his right.
static func side(kind: Kind) -> float:
	return -1.0 if kind == Kind.BACKHAND else 0.0 if kind == Kind.CHOP else 1.0


## The pose at `share` of a swing that began from `start`. `strength` scales how much of his
## body he puts into it.
static func at(kind: Kind, share: float, start: AxeSwing, strength: float) -> AxeSwing:
	var wound := _pose(kind, 0, strength)
	var hit := _pose(kind, 1, strength)
	var through := _pose(kind, 2, strength)
	var time := times(kind)
	var end := time[2]
	var pose: AxeSwing
	if share < time[0]:
		pose = start.towards(wound, ease(share / time[0], 0.5))
	elif share < time[1]:
		pose = wound.towards(hit, ease((share - time[0]) / (time[1] - time[0]), 1.4))
	else:
		pose = hit.towards(through, ease(clampf((share - time[1]) / (end - time[1]), 0.0, 1.0), 0.6))
		# The weight carries him on, then he comes halfway back, ready for the next.
		var eased := smoothstep(end, time[3], share) * 0.45
		pose.twist *= 1.0 - eased
		pose.lean *= 1.0 - eased
		pose.crouch *= 1.0 - eased
	if kind == Kind.SPIN and share > WOUND and share < end:
		pose.spin = TAU * ease((share - WOUND) / (end - WOUND), 0.7)
	return pose


func towards(other: AxeSwing, share: float) -> AxeSwing:
	var pose := AxeSwing.new()
	pose.hand = hand.lerp(other.hand, share)
	pose.hold = hold.slerp(other.hold, share)
	pose.twist = lerpf(twist, other.twist, share)
	pose.lean = lerpf(lean, other.lean, share)
	pose.tip = lerpf(tip, other.tip, share)
	pose.both = lerpf(both, other.both, share)
	pose.crouch = lerpf(crouch, other.crouch, share)
	pose.effort = lerpf(effort, other.effort, share)
	return pose


## Wound up for the charged one: `share` of the way there, trembling more and more. `time`
## is how long he has been at it.
static func charging(start: AxeSwing, share: float, strength: float, time: float) -> AxeSwing:
	var pose := start.towards(_pose(Kind.SWEEP, 0, strength), ease(minf(share / 0.4, 1.0), 0.4))
	pose.twist -= 0.25 * share
	pose.crouch += 0.05 * share
	pose.tip += sin(time * 90.0) * 0.03 * share
	pose.hand += Vector3(sin(time * 110.0), cos(time * 97.0), 0.0) * 0.01 * share
	return pose


static func _pose(kind: Kind, number: int, strength: float) -> AxeSwing:
	var from: Array = POSES[kind][number]
	var pose := AxeSwing.new()
	pose.hand = from[0]
	var up: Vector3 = (from[1] as Vector3).normalized()
	var back := -(from[2] as Vector3).slide(up).normalized()
	pose.hold = Basis(up.cross(back), up, back).get_rotation_quaternion()
	pose.twist = deg_to_rad(from[3]) * strength
	pose.lean = deg_to_rad(from[4]) * strength
	pose.tip = deg_to_rad(from[5]) * strength
	pose.both = 1.0 if kind in [Kind.CHOP, Kind.SWEEP] else 0.0
	pose.crouch = CROUCH[kind][number] * strength
	pose.effort = 1.0
	return pose
