class_name HammerRing
extends Control
## The game that is played while a nail goes in, see HammerGame, and a short verdict after
## each blow. It is drawn beside the dwarf, so that he can be seen at work.

const PERFECT := Color(1.0, 0.78, 0.3)
## How far to the side of the nail it is: past his shoulder, in metres, and then some room
## for the hammer to drift, in pixels.
const BESIDE := 0.7
const ROOM := 110.0

var _game: HammerGame
var _verdict := ""
var _verdict_color := Color.WHITE
var _verdict_time := 0.0
var _size := 32
var _hammering := false
## 1 to the right of him, -1 to the left.
var _side := 1.0


func follow(hammer: Hammer, camera: Camera3D, delta: float) -> void:
	_verdict_time -= delta
	var started := hammer.hammering and not _hammering
	_hammering = hammer.hammering
	visible = (_hammering or _verdict_time > 0.0) and not camera.is_position_behind(hammer.nail_position)
	_game = hammer.game
	if not visible:
		return
	# Looking away must not take the nail off the screen.
	var room := get_viewport_rect().size
	var nail := camera.unproject_position(hammer.nail_position)
	if started:
		_side = 1.0 if nail.x < room.x * 0.6 else -1.0
	var metre := nail.distance_to(camera.unproject_position(hammer.nail_position + camera.global_basis.x))
	position = (nail + Vector2(_side * (metre * BESIDE + ROOM), 0.0)).clamp(Vector2(160, 160), room - Vector2(160, 260))
	queue_redraw()


func judge(quality: int, streak: int) -> void:
	_verdict = ["Miss", "Good", "Perfect!" if streak < 2 else "Perfect!  × %d" % streak][quality]
	_size = 32 + 3 * mini(streak, 8)
	_verdict_color = [Color(0.75, 0.8, 0.9), Color.WHITE, PERFECT][quality]
	_verdict_time = 0.55 + 0.1 * mini(streak, 5)


func _draw() -> void:
	if _game:
		_game.draw(self)
	if _verdict_time > 0.0:
		var font := Ui.TITLE
		var width := font.get_string_size(_verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
		var at := Vector2(-width / 2.0, 72.0 - (0.55 - _verdict_time) * 40.0)
		draw_string_outline(font, at, _verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 7, Color(0.1, 0.16, 0.28, 0.85))
		draw_string(font, at, _verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, _verdict_color)
