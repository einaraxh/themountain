extends Segment
## The quarry: a place to try out mining, hauling and drawbridges. The furnace on this
## side wants iron, and the iron is on the far side of two chasms.

@export var iron_needed := 6

var _iron := 0
var _clock := 0.0
var _goal := Label.new()

@onready var cart: Cart = $Cart
@onready var land: QuarryLand = $Land


func _ready() -> void:
	super()
	for i in player.tools.size():
		if player.tools[i] is Pickaxe:
			player.equip(i)
	$Furnace.fed.connect(_on_fed)
	land.said.connect(hud.say.bind(3.5))
	cart.went_over.connect(hud.say.bind("There goes the cart.", 2.5))
	cart.came_back.connect(hud.say.bind("The boy has fetched the cart. Best not to ask how.", 4.0))
	_goal.position = Vector2(24, 20)
	_goal.add_theme_font_size_override(&"font_size", 22)
	_goal.add_theme_color_override(&"font_outline_color", Color(0.1, 0.16, 0.28, 0.85))
	_goal.add_theme_constant_override(&"outline_size", 6)
	hud.add_child(_goal)
	_show_goal()
	_cover_until_lit()


func _process(delta: float) -> void:
	if _iron < iron_needed:
		_clock += delta


func _show_goal() -> void:
	_goal.text = "Iron for the furnace: %d of %d" % [_iron, iron_needed]


## The bridges lie level while the light is worked out, so their planks look right.
func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	var bridges := find_children("*", "Drawbridge", true, false)
	for bridge: Drawbridge in bridges:
		bridge.pose(true)
	await _look.dressed
	for bridge: Drawbridge in bridges:
		bridge.pose(false)
	await get_tree().process_frame
	cover.queue_free()
	hud.say("The furnace needs iron, and the drawbridge needs a counterweight.\n%s" % GUIDE_TIP, 6.0)


func _on_fed() -> void:
	_iron += 1
	_show_goal()
	if _iron == iron_needed:
		hud.say("The furnace roars. That took %d:%02d." % [int(_clock) / 60, int(_clock) % 60], 8.0)
