class_name TargetMarker
extends Control
## Points down at the current target. Ice blue with a second arrowhead for a melee charge.

const SIZE := Vector2(30, 22)
const OUTLINE := Color(0.05, 0.07, 0.12, 0.8)
const CHARGE := Color("78edff")

var _charge_target := false


func show_state(ready_to_fire: bool, charge_target := false, in_range := true) -> void:
	modulate.a = 1.0 if ready_to_fire else 0.55 if in_range else 0.28
	_charge_target = charge_target
	queue_redraw()


## The tip is at the marker's own position.
func _draw() -> void:
	var points := PackedVector2Array([Vector2(-SIZE.x / 2.0, -SIZE.y), Vector2(SIZE.x / 2.0, -SIZE.y), Vector2.ZERO])
	draw_colored_polygon(points, CHARGE if _charge_target else Ui.GLOW)
	points.append(points[0])
	draw_polyline(points, OUTLINE, 2.5, true)
	if _charge_target:
		var chevron := PackedVector2Array([Vector2(-17, -34), Vector2(0, -27), Vector2(17, -34)])
		draw_polyline(chevron, OUTLINE, 7.0, true)
		draw_polyline(chevron, CHARGE, 3.5, true)
