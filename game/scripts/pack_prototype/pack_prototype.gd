extends CanvasLayer
## Developer-only entry point. Owns the pause and pointer while the prototype is open.

const Board := preload("res://scripts/pack_prototype/pack_board.gd")
const ACTION := &"dev_pack_prototype"

var _board: Board
var _mouse := Input.MOUSE_MODE_VISIBLE
var _hud: CanvasLayer
var _hud_was_visible := false


func _init(hud: CanvasLayer) -> void:
	_hud = hud


func _ready() -> void:
	DodgeRoll.listen_for(ACTION, KEY_F11)
	process_mode = PROCESS_MODE_ALWAYS
	layer = 10
	hide()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(ACTION) or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
	elif not visible and not get_tree().paused and event.is_action_pressed(ACTION):
		get_viewport().set_input_as_handled()
		open()


func open() -> void:
	_mouse = Input.mouse_mode
	_hud_was_visible = _hud.visible
	_hud.hide()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _board == null:
		var veil := ColorRect.new()
		veil.color = Color("#15150f63")
		add_child(veil)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_board = Board.new()
		_board.close_requested.connect(close)
		add_child(_board)
		get_viewport().size_changed.connect(_fit)
	_fit()
	show()
	_board.present()


func close() -> void:
	hide()
	_resume()


func _exit_tree() -> void:
	if visible:
		_resume()


func _resume() -> void:
	if is_instance_valid(_hud):
		_hud.visible = _hud_was_visible
	get_tree().paused = false
	Input.mouse_mode = _mouse


func _fit() -> void:
	_board.fit_in(get_viewport().get_visible_rect().size)
