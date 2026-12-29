class_name DwarfClimb
extends Node
## Works out how the dwarf hangs on the rock: where his body, hands and feet are. It only
## looks at what the player does and never changes that. dwarf_walk.gd moves the joints.
##
## A hand or foot that has taken hold stays on that spot of the rock while his body goes on,
## until it is left behind. Then it moves on, one hand together with the opposite foot.

## Where hands and feet look for a hold, to the side of and above his middle, in metres.
@export var hand_hold := Vector2(0.31, 0.37)
@export var foot_hold := Vector2(0.25, -0.42)
## How far ahead of that they reach when he moves.
@export var stride := 0.19
## Longest and shortest time a hand is off the rock, in seconds.
@export var slowest_reach := 0.24
@export var fastest_reach := 0.1
## How far a hand comes off the rock on its way.
@export var lift := 0.1
## Degrees his body leans towards the higher hand.
@export var body_lean := 9.0

@export_group("Hanging still")
## How far he shifts his weight from side to side, and moves in and out as he breathes.
@export var weight_shift := 0.03
@export var breath := 0.014

@export_group("On the rope")
## Degrees he leans back in the harness, and how far out that brings him.
@export var lean_back := 20.0
@export var lean_out := 0.07
## How far apart his hands are on the rope.
@export var rope_grip := 0.34
@export var rope_stride := 0.3

@export_group("Hammering")
## Where the piton is, seen from his middle, when he has climbed up to it: right over his head.
@export var nail_at := Vector2(0.0, 1.02)
## How fast he climbs up to it and back, in metres per second.
@export var nail_speed := 3.2
## Degrees the hammer goes back over his shoulder before a blow.
@export var raise := 95.0

## Middle of the hand on the rock, and the ankle in front of it, in metres off the rock.
const PALM := 0.07
const ANKLE := 0.25
## Left behind further than this it lets go at once.
const TOO_FAR := 0.48
## Nor his arms, from the shoulder to the fist.
const ARM := 0.6
## Feet step this much shorter than hands.
const FOOT_SHARE := 0.6
## In the hammer as it is modelled: how high its head is, half the length of that, and where
## his fist goes on the handle.
const HEAD_UP := 0.42
const HAMMER_HEAD := 0.17
const FIST := Vector3(0.0, 0.0, -0.05)

## Where his torso is, seen from where it is when he stands.
var torso := Transform3D.IDENTITY
## Left hand, right hand, left ankle and right ankle, in the same space.
var holds: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
## Radians his head is turned to the left and up.
var look := Vector2.ZERO

var _player: Player
var _on := false
## Up a ledge he caught in a jump: his hands stay on its edge.
var _hauled := false
var _before := Vector3.ZERO
var _speed := Vector3.ZERO
## In the world: where each one is, where it left from, where it goes, and how far on the
## way it is, 1 when it has taken hold.
var _at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _way: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _reach_time := 0.2
var _clock := 0.0
## How far he has climbed towards the piton, from where the player is.
var _off := Vector3.ZERO
## 1 with both hands on the rope.
var _roped := 0.0
## Which way along the rope his left hand is.
var _left_way := 0.0
## 1 with the hammer out.
var _working := 0.0
## 1 with the hammer over his shoulder, 0 with its face on the piton.
var _high := 1.0
## 1 right after a miss.
var _sting := 0.0
var _stowed: Tool


func setup(player: Player) -> void:
	_player = player
	await player.ready
	player.hammer.struck.connect(func(quality: int) -> void: _sting = 1.0 if quality == 0 else 0.0)


## Whether he hangs on the rock. Call once every physics step.
func update(delta: float) -> bool:
	var on := _player.state == Player.State.CLIMB or (_player.state == Player.State.SCRIPTED and ((_on and not _hauled) or _player.is_on_wall_side()))
	if on and not _on:
		_hauled = _player.is_hauling()
		_start()
	_on = on
	_stow(_player.tools[_player.tool_index] if on else null)
	if on:
		_hang(delta)
	return on


func _start() -> void:
	_before = _player.global_position
	_speed = Vector3.ZERO
	_off = Vector3.ZERO
	_roped = 0.0
	_left_way = 0.0
	_working = 0.0
	torso = Transform3D.IDENTITY
	var out := _out()
	for i in 4:
		var spot := _hold(i, _player.global_position, out)
		_at[i] = spot if _hauled else _find(spot, out, i)
		_from[i] = _at[i]
		_way[i] = 0.0 if _hauled else 1.0
	if _hauled:
		_reach_time = fastest_reach


func _hang(delta: float) -> void:
	var visual := _player.visual.global_transform.orthonormalized()
	var out := _out()
	var hammer := _player.hammer
	var working := hammer.equipped and hammer.step >= Hammer.Step.HELD and _player.state == Player.State.CLIMB
	_climb_to_nail(working, out, delta)
	var middle := _player.global_position + _off
	_speed = _speed.lerp((middle - _before) / delta, 1.0 - exp(-25.0 * delta))
	_before = middle
	_clock += delta
	_working = move_toward(_working, 1.0 if working else 0.0, delta * 7.0)
	# Down in a few hundredths of a second, held there for a moment, and up again.
	var raised := smoothstep(0.35, 1.0, hammer.swing())
	_high = move_toward(_high, raised, delta * (28.0 if raised < _high else 8.0))
	_roped = move_toward(_roped, 1.0 if _player.is_gliding() else 0.0, delta * 6.0)
	_sting = move_toward(_sting, 0.0, delta * 2.6)

	_take_steps(middle, out, delta)
	var inside := visual.affine_inverse()
	for i in 4:
		holds[i] = inside * _at[i]
	if _roped > 0.0 and _player.harness:
		_hold_rope(inside)
	_move_body(inside, middle, out, delta)
	if _working > 0.0:
		_hammer_away(inside, hammer)


## Out of the rock. On the way around a corner it turns with him.
func _out() -> Vector3:
	if _player.state == Player.State.CLIMB:
		return _player.wall_normal
	return _player.visual.global_basis.z.normalized()


# --- Hands and feet -------------------------------------------------------------------

func _side(limb: int) -> float:
	return -1.0 if limb % 2 == 0 else 1.0


## Where a hand or foot would like to be, before looking at the rock.
func _hold(limb: int, middle: Vector3, out: Vector3) -> Vector3:
	var right := Vector3.UP.cross(out).normalized()
	var spot := hand_hold if limb < 2 else foot_hold
	if limb < 2:
		# On the way down his hands stay lower, or his arms would have to stretch.
		spot.y -= 0.17 * clampf(-_speed.y, 0.0, 1.0)
	return middle + right * spot.x * _side(limb) + out.cross(right) * spot.y


## The rock there, or the top of a ledge if it ends.
func _find(spot: Vector3, out: Vector3, limb: int) -> Vector3:
	var gap := PALM if limb < 2 else ANKLE
	var hit := _player.probe(spot + out * 0.5, -out * 1.5)
	if not hit.is_empty():
		return hit.position + out * gap
	var top := _player.probe(spot + Vector3.UP * 0.3 - out * (_player.wall_gap + 0.15), Vector3.DOWN * 1.0)
	if limb < 2 and not top.is_empty():
		return top.position + Vector3.UP * PALM
	return spot - out * (_player.wall_gap - gap)


## On top of the ledge, just inside its edge.
func _on_edge(limb: int, out: Vector3) -> Vector3:
	return _player.haul_grip + Vector3.UP.cross(out).normalized() * hand_hold.x * _side(limb) - out * 0.08 + Vector3.UP * PALM


func _take_steps(middle: Vector3, out: Vector3, delta: float) -> void:
	var along := _speed.slide(out)
	var fast := along.length()
	var reach := (rope_stride if _player.is_gliding() else stride) * smoothstep(0.1, 0.8, fast)
	var lead := along.normalized() * reach
	var busy := false
	for i in 4:
		if _way[i] >= 1.0:
			continue
		_way[i] = minf(_way[i] + delta / _reach_time, 1.0)
		var goal := _on_edge(i, out) if _hauled and i < 2 else _find(_hold(i, middle, out) + lead * (1.0 if i < 2 else FOOT_SHARE), out, i)
		var t := smoothstep(0.0, 1.0, _way[i])
		_at[i] = _from[i].lerp(goal, t) + out * sin(t * PI) * lift
		busy = busy or _way[i] < 0.7
	# What is on the rock, but too far away to hold on to, comes along.
	var worst := 0.0
	var next := 0
	for i in 4:
		if _hauled and i < 2:
			continue
		var behind := (_at[i] - _hold(i, middle, out)).slide(out)
		if behind.length() > TOO_FAR:
			_at[i] -= behind - behind.limit_length(TOO_FAR)
		if _way[i] < 1.0:
			continue
		# Moving, only what is left behind counts.
		var share := -behind.dot(along.normalized()) if fast > 0.3 else behind.length()
		if i >= 2:
			share /= FOOT_SHARE
		if share > worst:
			worst = share
			next = i
	if busy or worst < (reach * 0.7 if fast > 0.3 else 0.08):
		return
	_reach_time = clampf(1.7 * reach / maxf(fast, 0.1), fastest_reach, slowest_reach)
	# Left hand and right foot, or right hand and left foot.
	for i: int in [next] if _hauled else [0, 3] if next == 0 or next == 3 else [1, 2]:
		_way[i] = 0.0
		_from[i] = _at[i]


## Hands around the rope in front of him, one on each side, or one above the other.
func _hold_rope(inside: Transform3D) -> void:
	var line := _player.harness
	var offset := line.nearest_offset(_player.global_position + Vector3.UP * 0.12)
	var way := (inside.basis * line.tangent_at(offset))
	if _left_way == 0.0 or absf(way.x) > 0.25:
		_left_way = -1.0 if way.x > 0.0 else 1.0
	for i in 2:
		var apart := rope_grip * 0.5 * (_left_way if i == 0 else -_left_way)
		var spot := inside * line.point_at(clampf(offset + apart, 0.0, line.used()))
		holds[i] = holds[i].lerp(spot, smoothstep(0.0, 1.0, _roped))


# --- Body -----------------------------------------------------------------------------

func _move_body(inside: Transform3D, middle: Vector3, out: Vector3, delta: float) -> void:
	var still := (1.0 - smoothstep(0.05, 0.5, _speed.length())) * (1.0 - _working)
	var up := inside.basis * out.cross(Vector3.UP.cross(out).normalized())
	var higher := clampf(holds[1].y - holds[0].y, -0.5, 0.5) * (1.0 - _roped) * (1.0 - _working)
	var sway := sin(_clock * 1.1) * still
	var tilt := atan2(up.z, up.y) + deg_to_rad(lean_back) * _roped + (0.12 * _high - 0.04) * _working
	var turn := higher * deg_to_rad(body_lean) * 1.4 - (0.2 * _high - 0.08) * _working
	var lean := higher * deg_to_rad(body_lean) * 2.0 + sway * 0.035 + sin(_clock * 47.0) * 0.05 * _sting * _working
	var to := inside * middle
	to.x += (holds[0].x + holds[1].x) * 0.12 * (1.0 - _roped) + sway * weight_shift
	to += (inside.basis * out) * (sin(_clock * 1.9) * breath * still + lean_out * _roped)
	var goal := Transform3D(Basis.from_euler(Vector3(tilt, turn, lean)), to)
	torso = torso.interpolate_with(goal, 1.0 - exp(-16.0 * delta))
	var there := inside.basis * _speed
	var glance := clampf(-there.x * 0.35, -0.5, 0.5)
	look = look.lerp(Vector2(glance - turn, 0.0), 1.0 - exp(-8.0 * delta))


# --- Hammering ------------------------------------------------------------------------

## The outline reaches further than his arms, so he climbs up to the piton, and back when
## it is in.
func _climb_to_nail(working: bool, out: Vector3, delta: float) -> void:
	var goal := Vector3.ZERO
	if working:
		var right := Vector3.UP.cross(out).normalized()
		var whole := _player.hammer.nail_position - right * nail_at.x - out.cross(right) * nail_at.y - _player.global_position
		whole = whole.slide(out)
		# Straight under it if he can, or else as close to that as there is room.
		var up := out.cross(right)
		var least := INF
		for low: float in [0.0, 0.15, 0.3, 0.45, 0.6, 0.8]:
			for share: float in [1.0, 0.75, 0.5, 0.25, 0.0]:
				var way := whole - right * whole.dot(right) * (1.0 - share) + up * low
				var off := low + absf(whole.dot(right)) * (1.0 - share)
				if off >= least:
					continue
				var spot := _player.global_position + way
				var hit := _player.probe(spot + out * 0.8, -out * 2.0)
				if hit.is_empty() or not _has_room(hit.position + out * _player.wall_gap):
					continue
				least = off
				goal = hit.position + out * _player.wall_gap - _player.global_position
	_off = _off.move_toward(goal, nail_speed * delta)


## Whether his body fits there, without his feet in the ground.
func _has_room(middle: Vector3) -> bool:
	return _player.probe(middle, Vector3.DOWN * 0.75).is_empty() and _player.probe(middle, Vector3.UP * 0.5).is_empty()


## An overhead smash. At the moment of a blow the hammer stands upright, its face flat on the
## piton. Then it goes back over his shoulder, ready for the next. His left hand holds on.
func _hammer_away(inside: Transform3D, hammer: Hammer) -> void:
	var share := smoothstep(0.0, 1.0, _working)
	var nail := inside * hammer.nail_place()
	var into := -nail.basis.y.normalized()
	var top := nail * Vector3(0, 0.52, 0)
	# From his fist to the head of the hammer.
	var up := Vector3(-0.55, 1.0, 0.0).slide(into).normalized()
	var upright := Basis(up.cross(-into), up, -into)
	var back := Basis(up.cross(-into), deg_to_rad(raise) * _high)
	var fist := top - into * HAMMER_HEAD - up * (HEAD_UP - FIST.y)
	fist += Vector3(0.12, 0.08, 0.1) * _high
	# Where he cannot get close enough his arm ends before the piton, and the hammer with it.
	var shoulder := torso * (Vector3(0.36, 0.22, 0.0) + DwarfFigure.SEAT)
	fist = shoulder + (fist - shoulder).limit_length(ARM)
	var shake := sin(_clock * 60.0) * 0.04 * _sting
	holds[1] = holds[1].lerp(fist + Vector3(shake, shake, 0.0), share)
	var turned := back * upright
	hammer.transform = Transform3D(turned, holds[1] - turned * FIST)


## Both hands are on the rock, so the tool is put away. Only its shape: it still works.
func _stow(tool: Tool) -> void:
	if tool is Bait or (tool is Hammer and (tool as Hammer).step >= Hammer.Step.HELD):
		tool = null
	_player.hammer.on_wall = _on and tool == null
	if tool == _stowed:
		return
	_show(_stowed, true)
	_show(tool, false)
	_stowed = tool


func _show(tool: Tool, value: bool) -> void:
	if tool:
		for part in tool.get_children():
			if part is MeshInstance3D and part.owner:
				(part as MeshInstance3D).visible = value
