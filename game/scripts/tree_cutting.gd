class_name TreeCutting
extends Node3D
## Felling the giant tree with the mouse. First he chooses where it falls. Then he cuts a notch
## on that side, and after that he cuts from behind until the tree goes.
##
## The mouse is the axe: right swings it back, left swings it into the wood, up and down moves
## it along the trunk. One blow above and one below, and the wedge between them flies out. The
## harder the blow the bigger the wedge, but only near the mark. Hard and off the mark, and the
## axe sticks. Nothing can be spoiled: a poor blow only costs time.

@export_group("The player's hand")
## Radians for each pixel the mouse moves, at normal mouse speed.
@export var turn_speed := 0.004
@export var swing_speed := 0.006
## Metres for each pixel, up and down.
@export var aim_speed := 0.0016
## The same for a stick on a pad: radians a second back and forth, and metres a second.
@export var stick_turn := 1.6
@export var stick_back := 5.0
@export var stick_strike := 15.0
@export var stick_aim := 0.9
@export_group("The blows")
## Slower than this, in radians a second, it does nothing. At the other it is as hard as can be.
@export var weakest := 2.0
@export var hardest := 12.0
## How deep the best blow goes, in the notch and from behind.
@export var bite_front := 0.2
@export var bite_back := 0.31
## So near the mark is good enough, and so far off is no use, in metres.
@export var good := 0.08
@export var poor := 0.32
## How long the axe sticks.
@export var stuck_for := 0.9

const S := preload("res://scripts/saw_shapes.gd")
const FIELD := 50.0
## How far back the axe can be swung, and how far it has to be before it can strike again.
const BACK := 1.75
const READY := 0.5
## Where he stands, out from the middle of the trunk and to the side.
const STAND := Vector2(1.95, 0.95)
## Where the axe is swung from.
const SHOULDER := Vector2(1.7, 0.95)
## The middle of the axe's head and its edge, from the middle of the handle.
const HEAD := 0.45
const EDGE := 0.31

enum Stage { AIM, NOTCH, BEHIND, DONE }

var tree: GiantTree
var stage := Stage.AIM
## Something is going on that he can't walk away from.
var busy := false
## How many blows it has taken.
var blows := 0

var _moved := Vector2.ZERO
var _clicked := false
var _left := false
var _listening := false
var _clock := 0.0

var _arm := Node3D.new()
var _axe := AxeModel.new()
var _mark := Node3D.new()
var _slit: MeshInstance3D
var _strip: Array[MeshInstance3D] = []

var _swing := 1.0
var _speed := 0.0
var _high := TreeWood.MIDDLE
var _can_strike := true
var _stuck := 0.0
## The blow that waits for one on the other side of the middle.
var _above := true
var _first_high := 0.0
var _first_bite := 0.0
var _lean := 0.0

var _eye := Camera3D.new()
var _lamp: OmniLight3D
var _eye_at := Vector3.ZERO
var _look_at := Vector3.ZERO
var _eye_goal := Vector3.ZERO
var _look_goal := Vector3.ZERO
var _glide := 3.0
var _follows := false
var _shake := 0.0
var _layer := CanvasLayer.new()
var _tag: Control
var _words := ""


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_eye.fov = FIELD
	_eye.far = 2000.0
	add_child(_eye)
	# So that he sees what he cuts on the shaded side too.
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.5
	lamp.omni_range = 8.0
	lamp.light_specular = 0.0
	_eye.add_child(lamp)
	_lamp = lamp
	_lamp.hide()
	_layer.layer = 2
	add_child(_layer)
	add_child(_arm)
	_arm.add_child(_axe)
	_arm.hide()
	for part in _axe.find_children("*", "GeometryInstance3D", true, false):
		part.set_meta(&"no_look", true)
	add_child(_mark)
	for side: float in [-1.0, 1.0]:
		S.box(_mark, Vector3(side * 0.34, 0, 0), Vector3(0.3, 0.035, 0.03), Ui.GLOW)
	_mark.hide()
	_slit = S.box(self, Vector3.ZERO, Vector3(1.0, 0.04, 0.05), Color(0.16, 0.10, 0.07))
	_slit.hide()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(Ui.GLOW, 0.6)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 22:
		var one := S.box(self, Vector3.ZERO, Vector3(0.9, 0.06, 0.7), Ui.GLOW)
		one.material_override = glow
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.hide()
		_strip.append(one)


func offer(_hands: Hands) -> String:
	if busy or tree.player == null or stage == Stage.DONE:
		return ""
	return "E: fell the tree" if stage == Stage.AIM else "E: go on cutting"


func begin(_hands: Hands) -> void:
	if not busy and stage != Stage.DONE:
		_run()


# --- What happens, in order ---------------------------------------------------------------

func _run() -> void:
	busy = true
	var player := tree.player
	player.busy = true
	player.velocity = Vector3.ZERO
	player.show_tool(false)
	tree.hud.hide()
	_eye_at = tree.rig.camera.global_position
	_look_at = _eye_at - tree.rig.camera.global_basis.z * 6.0
	_eye.fov = FIELD
	_eye.make_current()
	if stage == Stage.AIM and await _choose_way():
		stage = Stage.NOTCH
	if stage == Stage.NOTCH and await _cut(TreeWood.Face.FRONT):
		stage = Stage.BEHIND
	if stage == Stage.BEHIND and await _cut(TreeWood.Face.BACK):
		stage = Stage.DONE
		await _timber()
	await _give_back()
	busy = false


## The mouse turns the way it will fall. False if he would rather not.
func _choose_way() -> bool:
	_listen(true)
	var told := -1
	var turn := tree.heading
	while not _clicked and not _left:
		turn = wrapf(turn - _hand(Vector2(turn_speed, 0), Vector2(stick_turn, 0)).x, -PI, PI)
		tree.aim(turn)
		var way := tree.forward()
		var side := Vector3.UP.cross(way)
		_shot(tree.global_position - way * 9.0 + side * 4.2 + Vector3.UP * 6.5, tree.global_position + way * 11.0 + Vector3.DOWN * 1.0, 6.0)
		_lay_strip(way)
		var count := tree.logs_in_stream(way)
		if count != told:
			told = count
			_prompt("Mouse: where it falls  Click: cut here  E: leave it. %s" % _about(count))
		await get_tree().process_frame
	for one in _strip:
		one.hide()
	_listen(false)
	_prompt("")
	return not _left


func _about(count: int) -> String:
	if count == GiantTree.LOGS:
		return "The stream takes every log"
	if count == 0:
		return "On dry land: every log has to be cut loose"
	return "The stream takes %d of %d logs" % [count, GiantTree.LOGS]


func _lay_strip(way: Vector3) -> void:
	for i in _strip.size():
		var at := tree.global_position + way * (2.4 + i * 1.18)
		at.y = maxf(tree.ground(at), tree.water(at)) + 0.12
		_strip[i].global_transform = Transform3D(Basis.looking_at(way), at)
		_strip[i].show()


## Blow by blow, until that side is done. False if he walks away.
func _cut(side: TreeWood.Face) -> bool:
	var out := tree.forward() * (1.0 if side == TreeWood.Face.FRONT else -1.0)
	var right := Vector3.UP.cross(out)
	var middle := tree.global_position
	var player := tree.player
	player.global_position = middle + out * STAND.x + right * STAND.y + Vector3.UP * (Player.HALF_HEIGHT + 0.02)
	var face := -right * 0.9 - out
	player.visual.rotation.y = atan2(-face.x, -face.z)
	player.reset_physics_interpolation()
	_shot(middle + out * 4.5 - right * 2.1 + Vector3.UP * 2.15, middle + out * 0.75 + right * 0.3 + Vector3.UP * 0.95, 5.0)
	_prompt("Mouse: right swings back, left strikes, up and down aims. Hit the mark, above and then below  E: step back")
	_swing = 1.0
	_speed = 0.0
	_stuck = 0.0
	_can_strike = true
	_arm.show()
	_mark.show()
	_lamp.show()
	_listen(true)
	while tree.wood.share(side) < 0.995 and not _left:
		var delta := get_process_delta_time()
		_move_axe(delta)
		_place_axe(side, out, right)
		_place_mark(side, out)
		if _swing <= 0.0 and _can_strike:
			_strike(side, out)
		await get_tree().process_frame
	_listen(false)
	_prompt("")
	_mark.hide()
	_slit.hide()
	_lamp.hide()
	_first_bite = 0.0
	_above = true
	if _left:
		_arm.hide()
		return false
	await _wait(0.5)
	_arm.hide()
	return true


## Where the next blow should land. The deeper the cut, the wider it has to be.
func _goal_high(side: TreeWood.Face) -> float:
	var open := lerpf(0.2, 0.46, tree.wood.share(side))
	return TreeWood.MIDDLE + (open if _above else -open)


func _move_axe(delta: float) -> void:
	var tilt := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	var turn := _moved.x * swing_speed + tilt.x * (stick_back if tilt.x > 0.0 else stick_strike) * delta
	var lift := -_moved.y * aim_speed - tilt.y * stick_aim * delta
	_moved = Vector2.ZERO
	if _stuck > 0.0:
		_stuck -= delta
		_speed = 0.0
		return
	_high = clampf(_high + lift, TreeWood.LOW + 0.08, TreeWood.HIGH - 0.08)
	var before := _swing
	_swing = clampf(_swing + turn, 0.0, BACK)
	# How fast it comes, over the last few frames.
	_speed = lerpf(_speed, -turn / maxf(delta, 0.001), 1.0 - exp(-30.0 * delta))
	if _swing > READY and before <= READY:
		_can_strike = true
		Effects.play(tree.get_parent(), tree.global_position + Vector3.UP, Effects.swish(), 0.55, -16.0)


## The edge meets the wood when the swing is at 0, wherever the wood is by now.
func _place_axe(side: TreeWood.Face, out: Vector3, right: Vector3) -> void:
	var deep := tree.wood.depth_at(side, _high)
	var up := Vector3.UP * _high
	var hit := tree.global_position + up + out * (TreeWood.RADIUS - deep - 0.08)
	var from := tree.global_position + up + out * SHOULDER.x + right * SHOULDER.y
	var flat := hit - from
	var long := sqrt(maxf(flat.length_squared() - EDGE * EDGE, 0.09))
	# The handle points beside the place, and the edge from there to it.
	var turn := atan2(EDGE, long)
	var handle := flat.normalized().rotated(Vector3.UP, turn)
	var edge := handle.rotated(Vector3.UP, -PI / 2.0)
	var shiver := sin(_clock * 70.0) * 0.025 * clampf(_stuck, 0.0, 1.0)
	var turned := Basis(handle.cross(edge) * -1.0, handle, -edge).rotated(Vector3.UP, _swing + shiver)
	_arm.global_transform = Transform3D(turned, from + Vector3.UP * 0.25 * _swing / BACK)
	_axe.position = Vector3.UP * (long - HEAD)


func _place_mark(side: TreeWood.Face, out: Vector3) -> void:
	var high := _goal_high(side)
	var turned := Basis(Vector3.UP, atan2(out.x, out.z))
	_mark.global_transform = Transform3D(turned, tree.global_position + Vector3.UP * high + out * (TreeWood.RADIUS - tree.wood.depth_at(side, high) + 0.03))
	_mark.visible = _stuck <= 0.0
	_slit.visible = _first_bite > 0.0
	if _slit.visible:
		var tilted := turned * Basis(Vector3.RIGHT, 0.5 if _above else -0.5)
		_slit.global_transform = Transform3D(tilted, tree.global_position + Vector3.UP * _first_high + out * (TreeWood.RADIUS - tree.wood.depth_at(side, _first_high)))


func _strike(side: TreeWood.Face, out: Vector3) -> void:
	_can_strike = false
	var power := clampf((_speed - weakest) / (hardest - weakest), 0.0, 1.0)
	var off := absf(_high - _goal_high(side))
	var aim := 1.0 - smoothstep(good, poor, off)
	var stage_node := tree.get_parent()
	var at := tree.global_position + Vector3.UP * _high + out * (TreeWood.RADIUS - tree.wood.depth_at(side, _high))
	_speed = 0.0
	if power < 0.05:
		Effects.play(stage_node, at, Effects.bonk(), 1.5, -12.0)
		return
	blows += 1
	_shake = maxf(_shake, 0.25 + 0.35 * power)
	if aim < 0.25:
		# Not where the wood gives way.
		Effects.play(stage_node, at, Effects.bonk(), 0.9, -2.0)
		if power > 0.6:
			_stuck = stuck_for
			Effects.play(stage_node, at, Effects.clang(), 0.5, -8.0)
			_say("It sticks")
		return
	Effects.play(stage_node, at, Effects.bonk(), 0.75 - 0.2 * power, 2.0 * power)
	Effects.play(stage_node, at, Effects.crack(), 1.5, -10.0 + 6.0 * power)
	var bite := (bite_front if side == TreeWood.Face.FRONT else bite_back) * lerpf(0.35, 1.0, power) * lerpf(0.4, 1.0, aim)
	Effects.burst(stage_node, at, out + Vector3.UP * 0.6, 5 + roundi(6.0 * power), 3.5, 0.035, S.PALE, 0.7)
	if _first_bite <= 0.0:
		_first_high = _high
		_first_bite = bite
		_above = not _above
		return
	# The two cuts meet.
	tree.wood.take_wedge(side, maxf(_high, _first_high), minf(_high, _first_high), (bite + _first_bite) / 2.0)
	tree.show_wood()
	var middle := (_high + _first_high) / 2.0
	_throw_wedge(at + Vector3.UP * (middle - _high), out, absf(_high - _first_high), bite)
	_first_bite = 0.0
	_above = not _above
	if side == TreeWood.Face.BACK:
		_creak(tree.wood.share(side))


func _throw_wedge(at: Vector3, out: Vector3, high: float, deep: float) -> void:
	var stage_node := tree.get_parent()
	Effects.play(stage_node, at, Effects.crack(), 0.95, 3.0)
	Effects.burst(stage_node, at, out + Vector3.UP * 0.8, 14, 5.0, 0.05, S.PALE, 0.9)
	var chip := Node3D.new()
	stage_node.add_child(chip)
	chip.global_transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), at + out * 0.15)
	var prism := PrismMesh.new()
	prism.size = Vector3(high * 0.7, deep * 1.1, 0.5)
	S.part(chip, prism, Vector3.ZERO, S.PALE, Basis(Vector3.RIGHT, -PI / 2.0) * Basis(Vector3.UP, PI / 2.0))
	var speed := out * randf_range(1.0, 1.9) + Vector3.UP.cross(out) * randf_range(-0.9, 0.5) + Vector3.UP * randf_range(2.2, 3.2)
	var from := chip.global_position
	var spin := Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
	var fly := chip.create_tween()
	fly.tween_method(func(t: float) -> void:
		chip.global_position = from + speed * t + Vector3.DOWN * 7.0 * t * t
		chip.rotation = spin * t, 0.0, 1.5, 1.5)
	fly.tween_callback(chip.queue_free)


## It begins to feel that something is wrong.
func _creak(share: float) -> void:
	var to := 0.045 * share * share
	var from := _lean
	_lean = to
	var move := create_tween()
	move.tween_method(tree.lean, from, to, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if share > 0.25:
		Effects.play(tree.get_parent(), tree.global_position + Vector3.UP * 3.0, preload("res://sounds/harbour/creak.ogg"), lerpf(0.95, 0.6, share), lerpf(-14.0, 2.0, share))
		tree.shed_needles(roundi(6.0 + 18.0 * share))


## The last fibres, and then all of it at once.
func _timber() -> void:
	var way := tree.forward()
	var side := Vector3.UP.cross(way)
	# From the side where the view is freer: towards the middle of the map.
	if side.dot(-tree.global_position) < 0.0:
		side = -side
	var middle := tree.global_position
	_shot(middle + side * 32.0 + way * 15.0 + Vector3.UP * 8.0, middle + way * 7.0 + Vector3.UP * 7.5, 2.2)
	Effects.play(tree.get_parent(), middle + Vector3.UP, Effects.crack(), 0.55, 5.0)
	var from := _lean
	var move := create_tween()
	move.tween_method(tree.lean, from, 0.075, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await move.finished
	_follows = true
	tree.player.jolted.connect(_feel)
	await tree.fall(0.075)
	tree.player.jolted.disconnect(_feel)
	_follows = false
	var count := tree.logs_in_stream(way)
	# A little longer when there is something to look at.
	await _wait(3.0 if count > 0 else 0.6)


func _feel(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _give_back() -> void:
	var player := tree.player
	var rig := tree.rig
	player.last_safe = player.global_transform
	rig.yaw = player.visual.rotation.y
	rig.pitch = -0.2
	_glide = -1.0
	var from := _eye.global_transform
	var move := create_tween()
	move.tween_method(func(s: float) -> void:
		_eye.global_transform = from.interpolate_with(rig.camera.global_transform, s)
		_eye.fov = lerpf(FIELD, rig.camera.fov, s), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	await move.finished
	rig.camera.make_current()
	player.busy = false
	player.show_tool(true)
	tree.hud.show()


# --- The mouse, the camera and the words -----------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _listening:
		return
	if event is InputEventMouseMotion:
		_moved += (event as InputEventMouseMotion).screen_relative * tree.rig.mouse_sensitivity / 0.0025
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"grab"):
		_left = true
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"fire") or event.is_action_pressed(&"jump"):
		_clicked = true
		get_viewport().set_input_as_handled()


func _listen(on: bool) -> void:
	_listening = on
	_moved = Vector2.ZERO
	_clicked = false
	if on:
		_left = false


func _hand(mouse: Vector2, stick: Vector2) -> Vector2:
	var moved := _moved * mouse
	_moved = Vector2.ZERO
	return moved + Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") * stick * get_process_delta_time()


func _wait(seconds: float) -> void:
	var pause := create_tween()
	pause.tween_interval(seconds)
	await pause.finished


## A `glide` of 0 cuts there, higher ones get there faster.
func _shot(eye: Vector3, look: Vector3, glide: float) -> void:
	_eye_goal = eye
	_look_goal = look
	_glide = glide


func _process(delta: float) -> void:
	_clock += delta
	if not busy or not _eye.current or _glide < 0.0:
		return
	if _follows and not tree._logs[2].is_queued_for_deletion():
		_look_goal = tree._logs[2].global_position.lerp(tree.global_position, 0.35)
	var share := 1.0 - exp(-_glide * delta)
	_eye_at = _eye_at.lerp(_eye_goal, share)
	_look_at = _look_at.lerp(_look_goal, share)
	_eye.global_transform = Transform3D(Basis.looking_at(_look_at - _eye_at), _eye_at)
	_shake = move_toward(_shake, 0.0, delta * 1.4)
	_eye.h_offset = randf_range(-0.35, 0.35) * _shake * _shake
	_eye.v_offset = randf_range(-0.35, 0.35) * _shake * _shake


func _prompt(words: String) -> void:
	_words = words
	if _tag:
		_tag.queue_free()
		_tag = null
	if words.is_empty():
		return
	_tag = PanelContainer.new()
	var back := Ui.frame("tag", 4.0).duplicate() as StyleBoxTexture
	back.content_margin_left = 16.0
	back.content_margin_right = 18.0
	back.content_margin_top = 8.0
	back.content_margin_bottom = 10.0
	_tag.add_theme_stylebox_override(&"panel", back)
	_tag.add_child(KeyCap.sentence(words))
	_layer.add_child(_tag)
	_tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 28)


func _say(text: String) -> void:
	var words := Ui.label(text, 30, Ui.BONE)
	words.add_theme_constant_override(&"outline_size", 10)
	words.add_theme_color_override(&"font_outline_color", Color(Ui.INK, 0.7))
	_layer.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 32)
	words.position.y -= 58.0
	var fade := words.create_tween()
	fade.tween_interval(0.9)
	fade.tween_property(words, "modulate:a", 0.0, 0.4)
	fade.tween_callback(words.queue_free)
