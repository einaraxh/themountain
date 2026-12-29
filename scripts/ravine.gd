extends Segment
## The ravine: barrels to bring across on the cargo lift, to the old hall on the far side.

@export var barrels := 8
## Seconds before a lost barrel turns up again.
@export var fetch_time := 3.0

var _across := 0
var _goal := Label.new()
var _missing := 0.0
var _warned := false

@onready var lift: CargoLift = $Lift


func _ready() -> void:
	super()
	player.collision_mask |= lift.RAIL_LAYER
	lift.docked.connect(func(_far: bool) -> void: _warned = false)
	lift.slipping.connect(_warn)
	lift.dropped.connect(hud.say.bind("There goes a barrel. Spread the load, or lean against it.", 3.5))
	_goal.position = Vector2(24, 20)
	_goal.add_theme_font_size_override(&"font_size", 22)
	_goal.add_theme_color_override(&"font_outline_color", Color(0.1, 0.12, 0.24, 0.85))
	_goal.add_theme_constant_override(&"outline_size", 6)
	hud.add_child(_goal)
	_count()
	_cover_until_lit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fog"):
		CargoLift.tilting = not CargoLift.tilting
		hud.say("Leaning platform: %s" % on_off(CargoLift.tilting))
	else:
		super(event)


func _physics_process(delta: float) -> void:
	var there := _barrels()
	if lift._posing:
		return
	_count()
	if there.size() >= barrels:
		_missing = 0.0
		return
	_missing += delta
	if _missing > fetch_time:
		_missing = 0.0
		_add_barrel($BarrelSpots.get_child(0).global_position + Vector3.UP * 0.6)
		hud.say("The boy has found another barrel. Best not to ask where.", 4.0)


func _barrels() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"barrels")


## Those standing on the far ledge, not the ones still aboard or in his hands.
func _count() -> void:
	var across := _barrels().filter(func(thing: Cargo) -> bool:
		return thing.is_loose() and thing.global_position.z < lift.far_dock.z - lift.deck.y / 2.0 and thing.global_position.y > lift.far_dock.y - 1.0).size()
	_goal.text = "Barrels across: %d of %d" % [across, barrels]
	if across == barrels and _across < barrels:
		hud.say("All of them across. The old hall will not go thirsty.", 7.0)
	_across = across


func _add_barrel(at: Vector3) -> void:
	var barrel := Cargo.create(Cargo.Kind.BARREL)
	barrel.position = at
	barrel.add_to_group(&"barrels")
	add_child(barrel)


func _warn() -> void:
	if not _warned:
		_warned = true
		hud.say("Too heavy on one side!", 2.0)


## The barrels come afterwards, so that no shadow of them stays behind on the ground.
func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	lift.pose(true)
	await _look.dressed
	lift.pose(false)
	for i in barrels:
		_add_barrel(($BarrelSpots.get_child(i % $BarrelSpots.get_child_count()) as Node3D).global_position + Vector3.UP * 0.45)
	await get_tree().process_frame
	cover.queue_free()
	hud.say("Load the lift, pull the lever and ride along.\n%s" % GUIDE_TIP, 6.0)
