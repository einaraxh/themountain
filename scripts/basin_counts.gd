class_name BasinCounts
extends PanelContainer
## How much iron, and what else that counts, he has: in the corner of the screen.

const SHOWN: Array[String] = [BasinGoods.SCRAP, BasinGoods.PITONS, BasinGoods.PLANKS, BasinGoods.BOLTS, BasinGoods.BLADE]

## Seconds a number stands out after it has changed.
const NEWS := 0.45

var _player: Player
var _parts := {}
var _had := {}
var _last := {}
var _row := HBoxContainer.new()


func _init(player: Player) -> void:
	_player = player
	position = Vector2(24, 20)
	mouse_filter = MOUSE_FILTER_IGNORE
	var back := Ui.frame("tag", 4.0).duplicate() as StyleBoxTexture
	back.content_margin_left = 12.0
	back.content_margin_right = 18.0
	back.content_margin_top = 6.0
	back.content_margin_bottom = 8.0
	add_theme_stylebox_override(&"panel", back)
	_row.add_theme_constant_override(&"separation", 18)
	add_child(_row)


func _ready() -> void:
	for title in SHOWN:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", 6)
		var picture := TextureRect.new()
		picture.texture = ItemIcon.of(title, BasinGoods.model.bind(title))
		picture.custom_minimum_size = Vector2(44, 44)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pair.add_child(picture)
		var number := Ui.label("0", 22, Ui.BONE)
		number.add_theme_font_override(&"font", Ui.BOLD)
		number.add_theme_font_size_override(&"font_size", 26)
		pair.add_child(number)
		pair.visible = title == BasinGoods.SCRAP
		_row.add_child(pair)
		_parts[title] = [pair, number]


## Each is shown from the first time he has one. They dim together with the bar.
func _process(_delta: float) -> void:
	for title in SHOWN:
		var count := _player.pack.count(title)
		if count > 0:
			_had[title] = true
		_parts[title][0].visible = title == BasinGoods.SCRAP or (count > 0 if title in [BasinGoods.BLADE, BasinGoods.PLANKS] else _had.has(title))
		if count != _last.get(title, 0):
			_parts[title][1].text = str(count)
			_flash(_parts[title][1])
		_last[title] = count
	reset_size()
	var hud := get_parent() as Hud
	if hud:
		modulate.a = hud.toolbar.modulate.a


func _flash(number: Label) -> void:
	number.pivot_offset = number.size / 2.0
	var tween := create_tween().set_parallel()
	tween.tween_property(number, "scale", Vector2.ONE, NEWS).from(Vector2.ONE * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(number, "modulate", Color.WHITE, NEWS * 2.0).from(Color(1.0, 0.7, 0.3))
