extends Control
## Health on the left and saturation on the right, above the bar with the tools. The pale part
## of the health is still on its way from food. Over it: what is working now and for how long,
## and what waits behind it.

const Food := preload("res://scripts/food.gd")

const WIDE := 250.0
const HIGH := 18.0
const GAP := 34.0
const FAINT := 0.35
const SATURATED := Color(0.93, 0.62, 0.24)
const HEART := Color(0.86, 0.22, 0.20)

var _player: Player
var _toolbar: Toolbar
var _shown_health := 1.0
var _shown_full := 0.0
var _awake := 0.0
var _heal_fill: StyleBoxTexture
var _full_fill: StyleBoxTexture


func _init(player: Player, toolbar: Toolbar) -> void:
	_player = player
	_toolbar = toolbar
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(PRESET_CENTER_BOTTOM)
	_heal_fill = Ui.frame("fill_health", 2.0, 0.0).duplicate()
	_heal_fill.modulate_color = Color(1.5, 1.35, 1.35, 0.55)
	_full_fill = Ui.frame("fill_reload", 2.0, 0.0).duplicate()
	_full_fill.modulate_color = Color(1.0, 0.86, 0.6)


func _process(delta: float) -> void:
	var share := _player.health / _player.max_health
	var full := _player.nourishment.saturation / _player.nourishment.FULL
	if absf(share - _shown_health) > 0.001 or full > _shown_full + 0.001 or not _player.nourishment.regens.is_empty() or _player.is_holding_food():
		_awake = 4.0
	_awake -= delta
	_shown_health = move_toward(_shown_health, share, delta * 1.6)
	_shown_full = move_toward(_shown_full, full, delta * 0.8)
	var clear := share < 0.995 or _awake > 0.0
	modulate.a = move_toward(modulate.a, 1.0 if clear else FAINT * _toolbar.modulate.a / Toolbar.DIM if _toolbar.modulate.a < 0.9 else 0.8, delta * 3.0)
	queue_redraw()


func _draw() -> void:
	var left := Vector2(-WIDE - GAP / 2.0, 0)
	var right := Vector2(GAP / 2.0 + 14.0, 0)
	var coming := minf(_player.nourishment.coming(), _player.max_health - _player.health) / _player.max_health
	_bar(left, _shown_health, Ui.frame("fill_health", 2.0, 0.0), _shown_health + coming, _heal_fill)
	var preview := 0.0
	if _player.is_holding_food():
		preview = Food.FOODS[_player.held_food()].saturation / _player.nourishment.FULL
	_bar(right, _shown_full, _full_fill, _shown_full + preview if _shown_full + preview <= 1.0 else 0.0, _full_fill, 0.4)
	_heart(left + Vector2(-16, HIGH / 2.0))
	draw_texture_rect(ItemIcon.of(Food.ROAST, Food.model.bind(Food.ROAST)), Rect2(right + Vector2(-29, -5), Vector2.ONE * 28), false)
	_turns(left)


func _bar(at: Vector2, share: float, fill: StyleBox, further: float, further_fill: StyleBox, strength := 1.0) -> void:
	draw_style_box(Ui.frame("groove", 2.0, 0.0), Rect2(at, Vector2(WIDE, HIGH)))
	if further > share + 0.005:
		if strength < 1.0:
			draw_rect(Rect2(at + Vector2(3, 4), Vector2((WIDE - 6) * minf(further, 1.0), HIGH - 8)), Color(SATURATED, strength))
		else:
			draw_style_box(further_fill, Rect2(at, Vector2(maxf(WIDE * minf(further, 1.0), 12.0), HIGH)))
	if share > 0.004:
		draw_style_box(fill, Rect2(at, Vector2(maxf(WIDE * share, 12.0), HIGH)))


## The first is at work, the rest wait.
func _turns(at: Vector2) -> void:
	var x := at.x
	var turns := _player.nourishment.turns()
	for i in turns.size():
		var turn: Dictionary = turns[i]
		var ink := 1.0 if i == 0 else 0.5
		draw_texture_rect(ItemIcon.of(turn.title, Food.model.bind(turn.title)), Rect2(x, at.y - 33, 30, 30), false, Color(1, 1, 1, ink))
		var words := "%d s" % ceili(turn.time)
		draw_string_outline(Ui.BOLD, Vector2(x + 32, at.y - 11), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(Ui.INK, ink))
		draw_string(Ui.BOLD, Vector2(x + 32, at.y - 11), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Ui.BONE, ink))
		x += 88.0


func _heart(at: Vector2) -> void:
	for part: Array in [[11.0, Ui.INK], [8.5, HEART]]:
		var size: float = part[0]
		var shape := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			shape.append(at + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) * size / 16.0)
		draw_colored_polygon(shape, part[1])
