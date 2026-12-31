class_name Hud
extends CanvasLayer
## Everything drawn on top of the game.

const Vitals := preload("res://scripts/vitals.gd")
const AllItems := preload("res://scripts/all_items.gd")
const HIT_TEXT_LIFETIME := 0.8

var _player: Player
var _rig: CameraRig
var _fade_tween: Tween
var _message_time := 0.0
var _lifted := 0.0
var _message_shade := Ui.shade()
var _keys: Control
var _keys_for := ""
var _card: Control
var _vitals: Control
var _hit_labels: Array[Dictionary] = []

@onready var fade: ColorRect = $Fade
@onready var sting: ColorRect = $Sting
@onready var grip: ProgressBar = $Bars/Grip
@onready var health: ProgressBar = $Bars/Health
@onready var reload: ProgressBar = $Bars/Reload
@onready var message: Label = $Message
@onready var toolbar: Toolbar = $Toolbar
@onready var prompt: Label = $Prompt
@onready var ring: HammerRing = $HammerRing
@onready var hint: Hint = $Hint
@onready var crosshair: Crosshair = $Crosshair
@onready var marker: TargetMarker = $TargetMarker


func _ready() -> void:
	AllItems.listen()
	Ui.dress_bar(grip, "fill_grip")
	Ui.dress_bar(reload, "fill_reload")
	message.add_theme_font_override(&"font", Ui.TITLE)
	message.add_theme_font_size_override(&"font_size", 30)
	for words: Label in [message, prompt]:
		words.add_theme_color_override(&"font_color", Ui.BONE)
		words.add_theme_color_override(&"font_outline_color", Color(Ui.INK, 0.7))
	add_child(_message_shade)
	move_child(_message_shade, 0)
	# The words of the prompt are shown as pictures of keys instead.
	prompt.modulate.a = 0.0
	var edges := ShaderMaterial.new()
	edges.shader = preload("res://shaders/sting.gdshader")
	sting.material = edges


func follow(player: Player, rig: CameraRig) -> void:
	_player = player
	_rig = rig
	Options.apply()
	rig.mouse_sensitivity *= Options.read("mouse")
	player.hurt.connect(func() -> void:
		sting.color.a = maxf(sting.color.a, 0.35) if player.last_hit == Player.Hit.LIGHT else 0.8)
	player.notice.connect(say)
	player.attack_feedback.connect(_show_hit_text)
	player.caught.connect(func() -> void: rig.shake(0.4))
	player.hammer.said.connect(say)
	player.hammer.struck.connect(func(quality: int) -> void:
		ring.judge(quality, player.hammer.streak)
		rig.shake([0.12, 0.22, 0.34][quality]))
	toolbar.follow(player)
	health.hide() # Drawn beside the saturation instead.
	_vitals = Vitals.new(player, toolbar)
	_vitals.offset_top = -148
	add_child(_vitals)
	move_child(_vitals, $Bars.get_index())


func _unhandled_input(event: InputEvent) -> void:
	# Some places are without tools, and then there is no pack either.
	if event.is_action_pressed(&"inventory") and _player and visible and toolbar.visible:
		add_child(PackPage.new(_player, self))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(AllItems.ACTION) and _player and visible and toolbar.visible:
		AllItems.open = true
		add_child(PackPage.new(_player, self))
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _player == null:
		return
	var gun := _player.tools[_player.tool_index] as Gun
	_show_bar(grip, _player.grip, _player.max_grip, _player.grip_enabled and Player.free_climbing, delta)
	_show_bar(reload, gun.loaded() if gun else 1.0, 1.0, true, delta)
	sting.color.a = move_toward(sting.color.a, 0.0, delta * 1.6)
	_message_time -= delta
	message.modulate.a = clampf(_message_time * 2.0, 0.0, 1.0)

	_make_room(Toolbar.JOBS_HEIGHT if _player.hammer.equipped and not _player.hammer.only_pitons else 0.0)
	ring.follow(_player.hammer, _rig.camera, delta)
	var tool := _player.tools[_player.tool_index]
	prompt.text = _player.hands.prompt if _player.hands.prompt else tool.prompt if tool.equipped else ""
	_show_keys()
	_shade_message()
	_update_hit_text(delta)
	hint.follow(_player.hint(), _rig.camera, delta)

	var melee := tool as Axe
	var bait := tool as Bait
	crosshair.visible = _player.zooming
	if crosshair.visible:
		crosshair.show_state(bait.can_throw())
	var target: Variant = gun.target if gun else bait.target if bait else melee.marker_target() if melee and melee.equipped else null
	var throw_at := _player.hands.boy_target
	if _player.hands.boy:
		target = throw_at
	marker.visible = is_instance_valid(target) and not _rig.camera.is_position_behind(target.global_position)
	if marker.visible:
		marker.position = _rig.camera.unproject_position(
				target.get_global_transform_interpolated().origin + Vector3.UP * (0.9 if target == throw_at else 0.5 if bait else 1.45 + HealthBars.extra_height(target))) # Above the health bar.
		if target != throw_at and melee:
			marker.show_state(melee.ready_to_strike(), melee.target_attack == Axe.Attack.CHARGE, melee.target_attack != Axe.Attack.NONE)
		else:
			marker.show_state(true if target == throw_at else gun.rounds > 0 if gun else bait.can_throw())


func _show_hit_text(at: Vector3, words: String) -> void:
	var label := Ui.label(words, 22, Ui.GLOW if words.is_valid_int() else Ui.BONE)
	label.name = "CombatText"
	label.add_theme_font_override(&"font", Ui.BOLD)
	label.add_theme_color_override(&"font_outline_color", Ui.INK)
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.hide()
	add_child(label)
	_hit_labels.append({"label": label, "at": at, "left": HIT_TEXT_LIFETIME})


func _update_hit_text(delta: float) -> void:
	var camera := _rig.camera
	for i in range(_hit_labels.size() - 1, -1, -1):
		var hit := _hit_labels[i]
		hit.left -= delta
		var label: Label = hit.label
		if hit.left <= 0.0:
			label.queue_free()
			_hit_labels.remove_at(i)
			continue
		var at: Vector3 = hit.at
		label.visible = not camera.is_position_behind(at)
		if label.visible:
			var age := 1.0 - float(hit.left) / HIT_TEXT_LIFETIME
			label.position = camera.unproject_position(at) - label.size * 0.5 + Vector2.UP * age * 45.0
			label.modulate.a = minf(float(hit.left) * 4.0, 1.0)


## Moves the bars and the words up when something is shown above the toolbar.
func _make_room(height: float) -> void:
	if height == _lifted:
		return
	for control: Control in [$Bars, _vitals, message, prompt]:
		control.offset_top += _lifted - height
		control.offset_bottom += _lifted - height
	_lifted = height


func say(text: String, seconds := 1.6) -> void:
	message.text = text
	_message_time = seconds


## Large words near the top for a while, as when an act begins or ends.
func title(big: String, small := "", seconds := 4.0) -> void:
	if _card:
		_card.queue_free()
	var column := VBoxContainer.new()
	_card = column
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_preset(Control.PRESET_TOP_WIDE)
	column.offset_top = 110
	column.add_theme_constant_override(&"separation", 6)
	var patch := Ui.shade(0.5)
	patch.show_behind_parent = true
	column.add_child(Menu.gap(0))
	column.get_child(0).add_child(patch)
	for part: Array in [[big, 104, Ui.BONE], [small, 32, Ui.BONE]]:
		if part[0]:
			var words := Ui.label(part[0], part[1], part[2])
			words.add_theme_constant_override(&"outline_size", 14)
			words.add_theme_color_override(&"font_outline_color", Color(Ui.INK, 0.45))
			column.add_child(words)
			if part[0] == big:
				column.add_child(Ui.rule())
	add_child(column)
	move_child(column, fade.get_index()) # Under the white of a fade.
	var wide := clampf(Ui.TITLE.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 104).x + 700.0, 900.0, 1600.0)
	patch.size = Vector2(wide, 420)
	patch.position = Vector2((column.size.x - wide) / 2.0, -110)
	column.modulate.a = 0.0
	var tween := column.create_tween()
	tween.tween_property(column, "modulate:a", 1.0, 1.2)
	tween.tween_interval(seconds)
	tween.tween_property(column, "modulate:a", 0.0, 1.6)
	tween.tween_callback(column.queue_free)


## What the hands or the tool can do now, with the keys as pictures.
func _show_keys() -> void:
	if prompt.text != _keys_for:
		_keys_for = prompt.text
		if _keys:
			_keys.queue_free()
			_keys = null
		if _keys_for:
			var tag := PanelContainer.new()
			var back := Ui.frame("tag", 4.0).duplicate() as StyleBoxTexture
			back.content_margin_left = 16.0
			back.content_margin_right = 18.0
			back.content_margin_top = 8.0
			back.content_margin_bottom = 10.0
			tag.add_theme_stylebox_override(&"panel", back)
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.add_child(KeyCap.sentence(_keys_for))
			_keys = tag
			add_child(tag)
			move_child(tag, prompt.get_index())
	if _keys:
		_keys.position = (prompt.get_rect().get_center() - _keys.size / 2.0).round()


func _shade_message() -> void:
	_message_shade.visible = message.modulate.a > 0.0 and message.text != ""
	if _message_shade.visible:
		var words := message.get_minimum_size()
		var wide := 0.0
		for line in message.text.split("\n"):
			wide = maxf(wide, Ui.TITLE.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x)
		_message_shade.size = Vector2(wide * 1.35 + 160.0, words.y * 1.7 + 40.0)
		_message_shade.position = Vector2(message.get_rect().get_center().x, message.position.y + message.size.y - words.y / 2.0) - _message_shade.size / 2.0
		_message_shade.modulate.a = message.modulate.a


func fade_to_white() -> Tween:
	return _fade(1.0, 0.35)


func fade_from_white() -> void:
	fade.color.a = 1.0
	_fade(0.0, 0.7)


func _fade(alpha: float, time: float) -> Tween:
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade, "color:a", alpha, time)
	return _fade_tween


## Bars only appear while there is something to tell.
func _show_bar(bar: ProgressBar, value: float, full: float, enabled: bool, delta: float) -> void:
	bar.max_value = full
	bar.value = value
	var shown := enabled and value < full * 0.995
	bar.modulate.a = move_toward(bar.modulate.a, 1.0 if shown else 0.0, delta * 5.0)
