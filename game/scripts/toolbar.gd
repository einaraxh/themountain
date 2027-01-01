class_name Toolbar
extends Control
## The row of numbered slots at the bottom of the screen: the first slots of the pack.

## How far the chosen slot stands out, in pixels.
const RAISED := 7.0
## Room for what the hammer can build.
const JOBS_HEIGHT := 72.0
## Untouched for this long, with nothing dangerous near, it dims so the view is left alone.
const REST := 6.0
const DIM := 0.3
const DANGER := 18.0

var _player: Player
var _slots: Array[ItemSlot] = []
var _weapon := ItemSlot.new()
var _idle := 0.0
var _seen := []
var _look_around := 0.0


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_weapon.shortcut = "Q"
	_weapon.position.x = -ItemSlot.SIDE - 18.0
	add_child(_weapon)
	for i in Pack.BAR:
		var slot := ItemSlot.new(i + 1)
		slot.position = place_of(i)
		_slots.append(slot)
		add_child(slot)


func follow(player: Player) -> void:
	_player = player


## Where a slot goes in a grid as wide as the bar.
static func place_of(slot: int) -> Vector2:
	return Vector2(slot % Pack.BAR, slot / Pack.BAR) * (ItemSlot.SIDE + ItemSlot.GAP)


static func width() -> float:
	return place_of(Pack.BAR - 1).x + ItemSlot.SIDE


func _process(delta: float) -> void:
	if _player == null:
		return
	_weapon.item = _player.pack.weapon
	_weapon.chosen = _player.weapon_active()
	_weapon.position.y = lerpf(_weapon.position.y, -RAISED if _weapon.chosen else 0.0, 1.0 - exp(-22.0 * delta))
	for i in _slots.size():
		var slot := _slots[i]
		slot.item = _player.pack.at(i)
		slot.chosen = not _weapon.chosen and i == _player.slot
		slot.position.y = lerpf(slot.position.y, -RAISED if slot.chosen else 0.0, 1.0 - exp(-22.0 * delta))
	_rest(delta)
	queue_redraw()


func wake() -> void:
	_idle = 0.0


func _rest(delta: float) -> void:
	_idle += delta
	var now := [_player.slot, _player.health, _weapon.item, _weapon.chosen]
	for slot in _slots:
		now.append(slot.item)
		now.append(slot.item.count if slot.item else 0)
	if now != _seen or Input.is_action_pressed(&"fire") or Input.is_action_pressed(&"aim"):
		_seen = now
		wake()
	_look_around -= delta
	if _look_around <= 0.0:
		_look_around = 0.3
		for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
			if enemy is Node3D and enemy.global_position.distance_to(_player.global_position) < DANGER:
				wake()
				break
	var resting: bool = _idle > REST and Options.read("calm_bar")
	modulate.a = move_toward(modulate.a, DIM if resting else 1.0, delta * (0.6 if resting else 8.0))


func _draw() -> void:
	if _player == null:
		return
	var item := _weapon.item if _weapon.chosen else _player.pack.at(_player.slot)
	if item == null:
		return
	if item.tool is Hammer and not item.tool.only_pitons:
		_draw_jobs(_slots[_player.slot], item.tool)
	else:
		var x := _weapon.position.x if _weapon.chosen else place_of(_player.slot).x
		_write(Ui.start_of_line(item.title),
				Vector2(x + ItemSlot.SIDE / 2.0 - 150.0, -RAISED - 12.0), 300.0, 22, Ui.BONE)


func _write(text: String, at: Vector2, wide: float, height: int, ink: Color) -> void:
	draw_string_outline(Ui.TITLE, at, text, HORIZONTAL_ALIGNMENT_CENTER, wide, height, 8, Color(Ui.INK, ink.a * 0.85))
	draw_string(Ui.TITLE, at, text, HORIZONTAL_ALIGNMENT_CENTER, wide, height, ink)


## What the hammer can build, above its slot. Dimmed when it makes no sense here.
func _draw_jobs(slot: ItemSlot, hammer: Hammer) -> void:
	var wide := 102.0
	var left := maxf(slot.position.x + ItemSlot.SIDE / 2.0 - wide * Hammer.Job.size() / 2.0, 0.0)
	for job: Hammer.Job in Hammer.Job.values():
		var box := Rect2(left + job * wide, -105, wide - 6, 84)
		var picked := hammer.job == job
		var strength := 1.0 if picked else 0.8 if hammer.can_build(job) else 0.3
		draw_style_box(Ui.frame("slot_chosen" if picked else "slot", 4.0), box)
		draw_texture_rect(ItemIcon.of(Hammer.TITLES[job], _job_model.bind(job)),
				Rect2(box.get_center() - Vector2(25, 36), Vector2.ONE * 50), false, Color(1, 1, 1, strength))
		_write(Hammer.TITLES[job], Vector2(box.position.x, box.end.y - 12), box.size.x, 18, Color(Ui.BONE, strength))


func _job_model(job: Hammer.Job) -> Node3D:
	var model := MeshInstance3D.new()
	match job:
		Hammer.Job.NAIL:
			model.mesh = RopeBase.nail_mesh()
			model.material_override = RopeMesh.material(Color(0.5, 0.53, 0.6))
		Hammer.Job.ZIPLINE:
			model.mesh = Zipline.post_mesh()
			model.material_override = RopeMesh.material(Zipline.WOOD)
	return model
