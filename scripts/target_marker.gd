class_name TargetMarker
extends Control
## Lantern-yellow triangle pointing down at the enemy the shotgun or the axe will hit. Dim until
## it can.

const SIZE := Vector2(30, 22)


func show_state(ready_to_fire: bool) -> void:
	modulate.a = 1.0 if ready_to_fire else 0.55
	queue_redraw()


## The tip is at the marker's own position.
func _draw() -> void:
	var points := PackedVector2Array([Vector2(-SIZE.x / 2.0, -SIZE.y), Vector2(SIZE.x / 2.0, -SIZE.y), Vector2.ZERO])
	draw_colored_polygon(points, Ui.GLOW)
	points.append(points[0])
	draw_polyline(points, Color(0.05, 0.07, 0.12, 0.8), 2.5, true)
