class_name ItemSlot
extends Control
## One square of the bar or the pack, with a picture of what is in it.

const SIDE := 72.0
const GAP := 6.0
const PLAIN: Texture2D = preload("res://images/ui/slot.png")
const POINTED_AT: Texture2D = preload("res://images/ui/slot_hover.png")
const CHOSEN: Texture2D = preload("res://images/ui/slot_chosen.png")
const SHELL := Color(1.0, 0.7, 0.3)
const EMPTY := Color(0.3, 0.33, 0.42)

var item: PackItem = null
## The key that picks it, or 0.
var number := 0
var shortcut := ""
var chosen := false
var pointed_at := false
## While it is being dragged somewhere else.
var lifted := false

var _drawn := []


func _init(at_number := 0) -> void:
	number = at_number
	size = Vector2.ONE * SIDE
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Drawn again only when something about it has changed.
func _process(_delta: float) -> void:
	var gun := item.tool as Gun if item else null
	var now := [item, chosen, pointed_at, lifted, item.count if item else 0, item.icon() if item else null,
			gun.rounds if gun else 0, gun.ammo if gun else 0]
	if now != _drawn:
		_drawn = now
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(CHOSEN if chosen else POINTED_AT if pointed_at else PLAIN, Rect2(Vector2.ZERO, size), false)
	if item:
		draw_texture_rect(item.icon(), Rect2(Vector2.ZERO, size).grow(-7), false, Color(1, 1, 1, 0.25 if lifted else 1.0))
		if not lifted:
			_draw_amount()
	if number or shortcut:
		_write(shortcut if shortcut else str(number), Vector2(10, 22), HORIZONTAL_ALIGNMENT_LEFT, 15, Ui.GLOW if chosen else Color(Ui.SOFT, 0.9))


func _draw_amount() -> void:
	var gun := item.tool as Gun
	if gun:
		# A mark for every shot in the barrel, and the number in the pack.
		for i in gun.capacity:
			var shell := Rect2(11 + i * 9, size.y - 20, 6, 10)
			draw_rect(shell.grow(1.5), Ui.INK)
			draw_rect(shell, SHELL if i < gun.rounds else EMPTY)
		if gun.max_ammo > 0:
			var out := gun.ammo + gun.rounds == 0
			_write(str(gun.ammo), Vector2(0, size.y - 10), HORIZONTAL_ALIGNMENT_RIGHT, 20, Ui.ALARM if out else Ui.BONE)
	elif item.count > 0:
		_write(str(item.count), Vector2(0, size.y - 10), HORIZONTAL_ALIGNMENT_RIGHT, 20, Ui.BONE)


func _write(text: String, at: Vector2, side: HorizontalAlignment, height: int, ink: Color) -> void:
	var width := size.x - 10.0 - at.x
	draw_string_outline(Ui.BOLD, at, text, side, width, height, 7, Ui.INK)
	draw_string(Ui.BOLD, at, text, side, width, height, ink)
