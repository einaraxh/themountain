extends "res://scripts/dev_page.gd"
## For testing: F9 opens a box with the map, where the dwarf stands and what the middle of
## the view hits, to copy and paste somewhere else. Quick note writes something down about
## that spot. Every map has its own list of notes, which stays when the game is closed.

const ACTION := &"dev_info"
const KEY := KEY_F9
## One file for each map: in the project's folder, or beside the saves in an exported game.
const NOTES := "map_notes"
const WIDTH := 640.0

## The notes of this map, each with `note`, `location` and `looking_at`.
var _notes: Array = []
## What was typed but not saved when the box closed.
var _draft := ""
var _box: TextEdit
var _typed: TextEdit
var _writing: Control
var _list: Control


## For How to play, which shows the key and can open before any map.
static func listen() -> void:
	DodgeRoll.listen_for(ACTION, KEY)


func _init(segment: Segment) -> void:
	super(segment, ACTION, KEY)
	on_the_left = true


func words() -> String:
	return "Map: %s\nLocation: %s\nLooking at: %s" % [_map(), _location(), _looking_at()]


## All notes of this map, as they are copied.
func list() -> String:
	var lines: PackedStringArray = ["Map: %s" % _map()]
	for i in _notes.size():
		var one: Dictionary = _notes[i]
		lines.append("\n%d. %s\n   Location: %s\n   Looking at: %s" % [i + 1, one.note.replace("\n", "\n   "), one.location, one.looking_at])
	return "\n".join(lines)


func _location() -> String:
	return _written(_segment.player.global_position + Vector3.DOWN * Player.HALF_HEIGHT)


func _map() -> String:
	var path := _segment.scene_file_path
	for place in Menu.PLACES:
		if place.scene == path:
			return "%s (%s)" % [place.title, path.trim_prefix("res://")]
	return path.trim_prefix("res://")


func _looking_at() -> String:
	var hit := looked_at()
	if hit.is_empty():
		return "nothing, only sky"
	return "%s, %s" % [_written(hit.position), _name_of(hit.collider)]


## x, y, z in metres, y is up. The same numbers as in the Godot editor.
func _written(at: Vector3) -> String:
	at = at.snappedf(0.1) + Vector3.ZERO # Adding zero turns -0.0 into 0.0.
	return "(%.1f, %.1f, %.1f)" % [at.x, at.y, at.z]


## The way to it in the scene, without the parts that scripts made and never named.
func _name_of(thing: Node) -> String:
	var parts: PackedStringArray = []
	while thing and thing != _segment:
		if not thing.name.contains("@"):
			parts.insert(0, thing.name)
		thing = thing.get_parent()
	return "/".join(parts) if parts else "unnamed"


func _fill(column: VBoxContainer) -> void:
	_read()
	_box = _paper(words())
	_box.scroll_fit_content_height = true
	column.add_child(_box)
	var copy := _copier("Copy", func() -> String: return _box.text)
	var note := Ui.button("Quick note", _write)
	column.add_child(_row([copy, note, Ui.button("Close", close)]))

	_writing = VBoxContainer.new()
	_writing.add_theme_constant_override(&"separation", 10)
	_writing.hide()
	column.add_child(_writing)
	_typed = _paper(_draft)
	_typed.editable = true
	_typed.placeholder_text = "Your note. Enter saves, Shift+Enter makes a new line"
	_typed.custom_minimum_size.y = 100
	_typed.text_changed.connect(func() -> void: _draft = _typed.text)
	_typed.gui_input.connect(_on_typed)
	_writing.add_child(_typed)
	_writing.add_child(_row([Ui.button("Save note", _save_note)]))

	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 10)
	column.add_child(_list)
	_show_list()
	# Everything is marked from the start, so Ctrl+C is enough.
	_box.grab_focus()
	_box.select_all()
	if _draft:
		_write()


func _paper(text: String) -> TextEdit:
	var paper := TextEdit.new()
	paper.text = text
	paper.editable = false
	paper.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	paper.custom_minimum_size = Vector2(WIDTH, 0)
	paper.add_theme_font_override(&"font", Ui.BODY)
	paper.add_theme_font_size_override(&"font_size", 20)
	for color: StringName in [&"font_color", &"font_readonly_color"]:
		paper.add_theme_color_override(color, Ui.BONE)
	return paper


func _row(slabs: Array[Button]) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for slab in slabs:
		slab.custom_minimum_size = Vector2(190, 48)
		slab.add_theme_font_size_override(&"font_size", 21)
		row.add_child(slab)
	return row


func _copier(title: String, what: Callable) -> Button:
	var slab := Ui.button(title, func() -> void: pass)
	slab.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(what.call())
		slab.text = "Copied")
	return slab


# --- Notes ----------------------------------------------------------------------------

func _write() -> void:
	_writing.show()
	_typed.grab_focus()
	_typed.set_caret_line(_typed.get_line_count() - 1)
	_typed.set_caret_column(_typed.get_line(_typed.get_line_count() - 1).length())


func _on_typed(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and key.keycode in [KEY_ENTER, KEY_KP_ENTER] and not key.shift_pressed:
		_typed.accept_event()
		_save_note()


func _save_note() -> void:
	var note := _typed.text.strip_edges()
	if note.is_empty():
		_typed.grab_focus()
		return
	_notes.append({"note": note, "location": _location(), "looking_at": _looking_at()})
	if not _keep():
		_notes.pop_back()
		return # What was typed stays in the box.
	_typed.text = ""
	_draft = ""
	_writing.hide()
	_show_list()


func _show_list() -> void:
	for old in _list.get_children():
		old.queue_free()
	if _notes.is_empty():
		return
	_list.add_child(Ui.text("Notes on this map: %d" % _notes.size(), 20, Ui.SOFT))
	var paper := _paper(list())
	paper.custom_minimum_size.y = 230
	_list.add_child(paper)
	paper.scroll_vertical = 1000000.0 # The newest is last.
	var last := Ui.button("Remove last", func() -> void:
		_notes.pop_back()
		_keep()
		_show_list())
	var all := Ui.button("Clear list", func() -> void: pass)
	all.pressed.connect(func() -> void:
		if all.text == "Clear list":
			all.text = "Sure? Click"
			return
		_notes.clear()
		_keep()
		_show_list())
	_list.add_child(_row([_copier("Copy list", list), last, all]))


func _path() -> String:
	var folder := "res://" if OS.has_feature("editor") else "user://"
	return folder + NOTES + "/" + _segment.scene_file_path.get_file().get_basename() + ".json"


func _read() -> void:
	_notes = []
	if FileAccess.file_exists(_path()):
		var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path()))
		if kept is Array:
			_notes = kept


## Writes the list to disk. False if that failed.
func _keep() -> bool:
	DirAccess.make_dir_recursive_absolute(_path().get_base_dir())
	var file := FileAccess.open(_path(), FileAccess.WRITE)
	if file == null:
		_segment.hud.say("The note could not be saved", 4.0)
		push_warning("Could not write %s" % _path())
		return false
	file.store_string(JSON.stringify(_notes, "\t"))
	return true
