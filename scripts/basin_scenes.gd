class_name BasinScenes
extends Node
## The two moments in act 1 when the view leaves him: the first look at the valley, and the
## lanterns that are lit at the end. Any key brings it back.

signal over

const FIRST: Array[Vector3] = [Vector3(-92, 44, 40), Vector3(-44, 27, 34), Vector3(-16, 9, 17)]
const FIRST_LOOK: Array[Vector3] = [Vector3(150, 90, -170), Vector3(70, 40, -90), Vector3(0, 6, -30)]
const FIRST_TIME := 10.0

var basin: Segment

var _camera := Camera3D.new()
var _words := CanvasLayer.new()
var _playing: Tween
var _look := Vector3.ZERO
var _follow_lift := false


func _init() -> void:
	set_process(false)


func is_playing() -> bool:
	return _playing != null


## Down over the valley and in behind him.
func opening() -> void:
	_begin()
	_title("Dwarf & Son", "Act 1: the basin", 1.4, 4.6)
	_playing.tween_method(_fly.bind(FIRST, FIRST_LOOK, true), 0.0, 1.0, FIRST_TIME)
	_playing.tween_callback(_end)


## From the lift over the valley, and up to the gate as the lanterns come on.
func ending(minutes: int) -> void:
	_begin()
	var from := BasinPlan.LIFT_HIGH + Vector3(-15, 10, 21)
	var spots: Array[Vector3] = [from, from + Vector3(-7, 5, 5), from + Vector3(-22, 11, 9)]
	var looks: Array[Vector3] = [BasinPlan.LIFT_HIGH + Vector3(-3, 4, -2), Vector3(255, 120, -130), BasinMountain.GATE_SEEN]
	_playing.tween_method(_fly.bind(spots, looks, false), 0.0, 1.0, 13.0)
	_playing.tween_callback(_title.bind("Act 2", "The lift runs. This is as far as it goes for now.\nIt took you %d %s." % [minutes, "minute" if minutes == 1 else "minutes"], 0.0, 6.0, 0.42))
	_playing.tween_interval(7.5)
	_playing.tween_callback(_end)


func _begin() -> void:
	basin.add_child(_camera)
	_camera.fov = 62.0
	_camera.far = basin.rig.camera.far
	_camera.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	_camera.make_current()
	basin.hud.visible = false
	basin.player.busy = true
	_words.layer = 4
	add_child(_words)
	_bars()
	_playing = create_tween()


## Black above and below, as in a film.
func _bars() -> void:
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0.02, 0.025, 0.04)
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 0.91
		bar.anchor_bottom = 0.09 if top else 1.0
		_words.add_child(bar)


func _title(big: String, small: String, wait: float, stay: float, top := 0.0) -> void:
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.anchor_top = top
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.modulate.a = 0.0
	for line: Array in [[big, 92], [small, 36]]:
		var label := Menu.label(line[0], line[1], Color.WHITE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_constant_override(&"outline_size", line[1] / 6)
		label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.08, 0.15, 0.75))
		column.add_child(label)
	_words.add_child(column)
	var show_it := column.create_tween()
	show_it.tween_interval(wait)
	show_it.tween_property(column, "modulate:a", 1.0, 1.4)
	show_it.tween_interval(stay)
	show_it.tween_property(column, "modulate:a", 0.0, 1.2)


## A soft curve through three points, for the camera and for what it looks at.
func _fly(share: float, spots: Array[Vector3], looks: Array[Vector3], home: bool) -> void:
	var t := smoothstep(0.0, 1.0, share)
	var at := spots[0].bezier_interpolate(spots[1], spots[1], spots[2], t)
	var look := looks[0].bezier_interpolate(looks[1], looks[1], looks[2], t)
	var pose := Transform3D(Basis.looking_at(look - at, Vector3.UP), at)
	if home: # The last bit is where the game's own camera is.
		pose = pose.interpolate_with(basin.rig.camera.global_transform, smoothstep(0.62, 1.0, share))
	_camera.global_transform = pose


func _unhandled_input(event: InputEvent) -> void:
	if _playing and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		_end()


func _end() -> void:
	if _playing == null:
		return
	_playing.kill()
	_playing = null
	basin.rig.camera.make_current()
	basin.hud.visible = true
	basin.player.busy = false
	over.emit()
	_camera.queue_free()
	_words.queue_free()
	queue_free()
