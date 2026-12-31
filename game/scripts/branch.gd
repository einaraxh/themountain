class_name Branch
extends RopeBase
## A line that splits off from another one, at one of its nails or anchors. It only exists
## as long as it has a nail of its own. The dwarf can ride from one line onto the other here.

## The line it hangs on, and at which point: 0 is the first anchor, 1 the first nail.
var line: RopeBase
var index := 0
## Set when it is gone, so that nobody keeps holding on to it.
var torn := false


func _init(on: RopeBase, at: int) -> void:
	line = on
	index = at
	rope_length = on.rope_length
	longest_span = on.longest_span
	shortest_span = on.shortest_span
	finish_distance = on.finish_distance
	top_level = true
	var normal := on.normal_at(on.offset_of(at))
	transform = Transform3D(Basis.looking_at(-normal), on.hook_point(at))
	var start := Marker3D.new()
	start.name = "Anchor"
	start.position = transform.affine_inverse() * on.point_at(on.offset_of(at))
	add_child(start)
	var spare := Node3D.new() # Every rope base has one. Here it stays empty.
	spare.name = "Coil"
	add_child(spare)


func is_anchor(point: int) -> bool:
	return point > 0 and super(point)


func root() -> RopeBase:
	return line.root()


## Also takes down every line that starts from here.
func tear_down() -> void:
	torn = true
	while not nails.is_empty():
		for node: Node in _take_off_last():
			node.queue_free()
	_built.erase(_key())
	remove_from_group(&"rope_bases")
	queue_free()


func _key() -> String:
	return "%s/%d" % [line._key(), index]
