class_name Crosshair
extends Control
## Middle of the screen, only while aiming the bait. Dims when there is nothing to throw.

func show_state(loaded: bool) -> void:
	modulate.a = 1.0 if loaded else 0.45
	queue_redraw()


func _draw() -> void:
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(direction * 5.0, direction * 14.0, Color(0.05, 0.07, 0.12, 0.7), 5.0)
		draw_line(direction * 6.0, direction * 13.0, Color.WHITE, 2.0)
	draw_circle(Vector2.ZERO, 1.6, Color.WHITE)
