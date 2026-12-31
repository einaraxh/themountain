extends Segment
## A yard by a stream with the saw machine in it, and above it a bluff with a giant tree in the
## middle of a waterfall. What they do is in scripts/saw_machine.gd and scripts/giant_tree.gd.

## Begins up by the tree instead of down in the yard.
@export var start_at_tree := false

@onready var map: PlatformMap = $Map
@onready var machine: SawMachine = $SawMachine
@onready var tree: GiantTree = $GiantTree

var _look_before := 0


func _ready() -> void:
	RopeBase.forget_all()
	Zipline.forget_all()
	# Plain colours, whichever style is picked for the other places.
	_look_before = Look.current
	Look.current = _plain_look()
	for one in map.platforms():
		if one.solid:
			one.body.add_to_group(&"no_climb")
			one.body.add_to_group(&"walkable")
	for part in map.find_children("*", "GeometryInstance3D", true, false):
		part.set_meta(&"no_look", true)
	$LogBoom.set_meta(&"no_look", true)
	super()
	player.leave_tools()
	hud.toolbar.hide()
	machine.setup(player, rig, hud)
	tree.setup(player, rig, hud, map.surface)
	tree.log_came.connect(_on_log_came)
	for x: float in [-15.6, -7.4]:
		BasinSounds.hum(self, Vector3(x, 7, -30), "waterfall", -3.0, 9.0, 70.0)
	if start_at_tree:
		player.place($AtTree.global_transform)
	rig.snap_behind()
	if start_at_tree:
		hud.title("The giant tree", "It stands in the middle of the falls.", 4.0)
	else:
		hud.title("The saw machine", "Gnorp's booth is up on the ledge.", 4.0)


func _on_log_came(count: int) -> void:
	hud.say("%d of %d logs above the mill%s" % [count, GiantTree.LOGS, "\nR starts over" if count == GiantTree.LOGS else ""], 3.0)


func _exit_tree() -> void:
	# Unless another style was picked while here.
	if Look.current == _plain_look():
		Look.current = _look_before


static func _plain_look() -> int:
	for i in Look.LOOKS.size():
		if Look.LOOKS[i].title == "Clean low-poly":
			return i
	return 0

