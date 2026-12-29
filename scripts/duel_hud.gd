class_name DuelHud
extends Control
## What the duel adds to the screen: the rolls he has, how long until the next execution
## or how full the meter for it is,
## and a big red arrow over whoever can be finished.

const RED := Color(0.96, 0.10, 0.07)
const DARK := Color(0.05, 0.06, 0.10, 0.8)
const BONE := Color(0.93, 0.88, 0.76)

var roll: DodgeRoll
var execution: Execution
var rig: CameraRig
## The mark of what the axe will hit. Not shown under the arrow.
var marker: Control

var _key := KeyCap.new(&"", "F")
var _keys: Array[KeyCap] = [KeyCap.new(&"", "Ctrl"), KeyCap.new(&"", "F")]


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for key: KeyCap in [_key] + _keys:
		add_child(key)
		key.size = key.custom_minimum_size


func _process(_delta: float) -> void:
	if marker and execution.target != null and execution.target == execution.player.axe.target:
		marker.visible = false
	var base := _corner()
	_keys[0].position = base + Vector2(-34.0 - _keys[0].size.x, -15.0)
	_keys[1].position = base + Vector2(-34.0 - _keys[1].size.x, 31.0)
	_key.visible = _tip() != Vector2.INF
	if _key.visible:
		_key.position = (_tip() + Vector2(-_key.size.x / 2.0, -112.0)).round()
	queue_redraw()


## Where the first roll is drawn: left of the tool bar.
func _corner() -> Vector2:
	var screen := get_viewport_rect().size
	return Vector2(screen.x / 2.0 - 430.0, screen.y - 82.0)


## Where the arrow points on the screen.
func _tip() -> Vector2:
	var target := execution.target
	if not is_instance_valid(target) or rig.camera.is_position_behind(target.global_position):
		return Vector2.INF
	var over := target.get_global_transform_interpolated().origin + Vector3.UP * (1.1 + HealthBars.extra_height(target))
	return rig.camera.unproject_position(over) + Vector2(0, 7.0 * sin(Time.get_ticks_msec() * 0.018))


func _draw() -> void:
	var base := _corner()
	for i in DodgeRoll.MOST:
		var at := base + Vector2(i * 36.0, 0)
		var share := clampf(roll.stock - i, 0.0, 1.0)
		draw_circle(at, 14.0, DARK)
		if share >= 1.0:
			draw_circle(at, 11.0, BONE)
		elif share > 0.0:
			draw_arc(at, 9.0, -PI / 2.0, -PI / 2.0 + TAU * share, 20, Color(BONE, 0.6), 4.0)
	# The execution: a red arrow that fills up again.
	var ready := execution.share()
	var bar := Rect2(base + Vector2(-14.0, 38.0), Vector2(100.0, 16.0))
	draw_rect(bar.grow(3.0), DARK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ready, bar.size.y)), RED if ready >= 1.0 else Color(RED.darkened(0.35), 0.8))
	if execution.grudge:
		draw_string(Ui.BOLD, bar.position + Vector2(0.0, 36.0), "Grudge", HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 16, BONE)
	_draw_wind_up()
	var tip := _tip()
	if tip != Vector2.INF:
		var beat := 1.0 + 0.12 * absf(sin(Time.get_ticks_msec() * 0.018))
		var shape := PackedVector2Array([Vector2(0, 0), Vector2(-40, -44), Vector2(-15, -36), Vector2(-20, -78), Vector2(0, -68), Vector2(20, -78), Vector2(15, -36), Vector2(40, -44)])
		for i in shape.size():
			shape[i] = tip + shape[i] * beat
		draw_colored_polygon(shape, RED)
		shape.append(shape[0])
		draw_polyline(shape, Color(0.12, 0.0, 0.0), 4.0, true)


## The meter of the charged swing, round his feet. White and thicker when it is ready.
func _draw_wind_up() -> void:
	var axe := execution.player.axe
	if not axe.is_charging():
		return
	const SIDES := 40
	var feet := execution.player.get_global_transform_interpolated().origin + Vector3.DOWN * Player.HALF_HEIGHT
	var points := PackedVector2Array()
	for i in SIDES + 1:
		points.append(rig.camera.unproject_position(feet + Vector3.FORWARD.rotated(Vector3.UP, rig.yaw - TAU * i / SIDES) * 0.85))
	var share := axe.charge_share()
	draw_polyline(points, DARK, 9.0, true)
	if share >= 1.0:
		draw_polyline(points, Color.WHITE, 7.0 + 2.0 * sin(Time.get_ticks_msec() * 0.02), true)
	elif share > 0.03:
		draw_polyline(points.slice(0, maxi(roundi(SIDES * share), 1) + 1), BONE, 6.0, true)
