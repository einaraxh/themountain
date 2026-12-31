@tool
class_name BaseRopes
extends Node3D
## A thin, dark rope wherever a wall comes up through the ground: where the finished surfaces cut
## each other (MapCrossing), or along the bases worked out from the outlines (MapBase) in a map
## without a Spacing. The first takes a while, and comes a moment after the map. Hide this node to
## be rid of them.

const HALF_WIDTH := 0.05
const COLOR := Color(0.09, 0.09, 0.16)

var _paint := ShaderMaterial.new()
## One set of ropes for the layers (false) and one for the slopes (true).
var _sets := {}
## The line being worked out, beside everything else, and for which set.
var _crossing: MapCrossing
var _job := -1
## Something changed meanwhile.
var _stale := false
var _for_slopes := false


func _ready() -> void:
	_paint.shader = preload("res://map_tools/rope.gdshader")
	_paint.set_shader_parameter(&"color", COLOR)
	_paint.set_shader_parameter(&"half_width", HALF_WIDTH)
	var map := get_parent() as PlatformMap
	map.changed.connect(_lay_again)
	map.switched.connect(_lay)
	# The platforms have to be carved first.
	map.ready.connect(_lay)


func _lay_again() -> void:
	for old: Node in _sets.values():
		old.queue_free()
	_sets.clear()
	_stale = _job >= 0
	_lay()


func _lay() -> void:
	var map := get_parent() as PlatformMap
	var on_slopes := map.is_smoothed()
	for which: bool in _sets:
		_sets[which].visible = which == on_slopes
	if _sets.has(on_slopes):
		return
	if map.spacing <= 0.0:
		var lines: Array[PackedVector3Array] = []
		for base in map.bases():
			lines.append(base.points)
		_hang(lines, on_slopes)
	elif _job < 0:
		_stale = false
		_for_slopes = on_slopes
		_crossing = MapCrossing.new(map)
		_job = WorkerThreadPool.add_task(_crossing.work_out)
	set_process(_job >= 0)


func _process(_delta: float) -> void:
	if _job >= 0 and WorkerThreadPool.is_task_completed(_job):
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		if not _stale:
			_hang(_crossing.lines, _for_slopes)
		_crossing = null
		# There may be more to do by now.
		_lay()


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


func _hang(lines: Array[PackedVector3Array], on_slopes: bool) -> void:
	var ropes := Node3D.new()
	for line in lines:
		ropes.add_child(LedgeRopes.rope((get_parent() as PlatformMap).lifted_line(line), _paint, HALF_WIDTH))
	ropes.visible = on_slopes == (get_parent() as PlatformMap).is_smoothed()
	# Not saved with the scene.
	add_child(ropes, false, INTERNAL_MODE_BACK)
	_sets[on_slopes] = ropes
