class_name SawPanel
extends CanvasLayer
## What Gnorp can make: the crafting menu of the saw machine. The game waits meanwhile.

## NEW_LOG begins at the crane. SPARE takes a stump that is left from before. ALONE does too,
## but Gnorp does it all by himself: only what the two of them have made before.
enum From { NEW_LOG, SPARE, ALONE }

signal chosen(goods: Dictionary, from: From)

var _spares := 0
## Titles of what has been made before.
var _known: Array = []
var _done := false


func _init(spares: int, known: Array) -> void:
	_spares = spares
	_known = known


func _ready() -> void:
	layer = 5
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dark := ColorRect.new()
	dark.color = Color(Ui.NIGHT, 0.45)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var board := PanelContainer.new()
	board.add_theme_stylebox_override(&"panel", Ui.panel(40.0))
	middle.add_child(board)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	board.add_child(column)
	var title := Ui.label("What shall it be?", 42, Ui.BONE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(title)
	column.add_child(Ui.rule())
	for goods in SawShapes.GOODS:
		column.add_child(_row(goods))
	var stock := "No spare stumps. A thicker log leaves more of them." if _spares == 0 \
			else "%d spare stump%s in the rack. That skips the crane and the saw." % [_spares, "" if _spares == 1 else "s"]
	column.add_child(Ui.label(stock, 20, Ui.SOFT))
	column.add_child(Menu.gap(2))
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override(&"separation", 16)
	column.add_child(bottom)
	bottom.add_child(Ui.button("Not now", close))


func _row(goods: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	var niche := PanelContainer.new()
	niche.custom_minimum_size = Vector2.ONE * 96.0
	niche.add_theme_stylebox_override(&"panel", Ui.frame("slot", 4.0, 7.0))
	niche.add_child(CraftPage._picture(ItemIcon.of("saw machine %s" % goods.title, _model.bind(goods)), 0.0))
	row.add_child(niche)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 390
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	words.add_child(Ui.text(Ui.start_of_line(goods.title), 27, Ui.BONE))
	words.add_child(Ui.text(goods.about, 20, Ui.SOFT))
	for from: From in From.values():
		var pick := Ui.button(["New log", "Spare stump", "Gnorp alone"][from], _choose.bind(goods, from))
		pick.custom_minimum_size.x = 180
		pick.disabled = from != From.NEW_LOG and _spares == 0 or from == From.ALONE and not _known.has(goods.title)
		pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pick)
	return row


## Tilted, or a thing that lies flat would be only a line in its picture.
static func _model(goods: Dictionary) -> Node3D:
	var stand := Node3D.new()
	var tilted := Node3D.new()
	tilted.rotation = Vector3(0, 0, PI / 2.0)
	stand.add_child(tilted)
	SawShapes.finished(tilted, goods)
	return stand


func _choose(goods: Dictionary, from: From) -> void:
	if not _done:
		close()
		chosen.emit(goods, from)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"grab") or event.is_action_pressed(&"inventory"):
		close()
	get_viewport().set_input_as_handled()


func close() -> void:
	_done = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
