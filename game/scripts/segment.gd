class_name Segment
extends Node3D
## One playable place. Handles what every place needs: arriving, leaving,
## falling, dying, the menu and the mouse.

## Which marker under "Arrivals" the player appears at. Empty uses the Player's
## own position in the scene.
static var arrive_at := &""
static var _greeted := false

const DevInfo := preload("res://scripts/dev_info.gd")
const DevMelee := preload("res://scripts/dev_melee.gd")
const DevWeapon := preload("res://scripts/dev_weapon.gd")
const DevSpawn := preload("res://scripts/dev_spawn.gd")
const CombatSettings := preload("res://scripts/combat_settings.gd")
const PackPrototype := preload("res://scripts/pack_prototype/pack_prototype.gd")
const GUIDE_TIP := "H shows how to play"

@export_group("Shortcut key (M)")
@export_file("*.tscn") var shortcut_scene := ""
@export var shortcut_marker := &""

@export_group("Inventory")
## Gives this map instance its own pack and starting loadout.
@export var separate_inventory := false

var webbing: Webbing
var roll: DodgeRoll
var execution: Execution
var dev_melee: DevMelee
var dev_weapon: DevWeapon
var combat_settings: CombatSettings

var _busy := false
var _look := Look.new()

@onready var player: Player = $Player
@onready var rig: CameraRig = $CameraRig
@onready var hud: Hud = $HUD


func _ready() -> void:
	combat_settings = CombatSettings.new(scene_file_path)
	player.combat = combat_settings.values
	var marker := get_node_or_null("Arrivals/%s" % arrive_at) as Node3D if arrive_at else null
	if marker:
		player.place(marker.global_transform)
		rig.snap_behind()
		hud.fade_from_white()
	hud.follow(player, rig)
	_add_combat()
	Zipline.restore(self)
	RopeBase.restore(self)
	_look.player = player
	add_child(_look)
	add_child(DevInfo.new(self))
	dev_melee = DevMelee.new(self)
	add_child(dev_melee)
	dev_weapon = DevWeapon.new(self)
	add_child(dev_weapon)
	add_child(DevSpawn.new(self))
	if OS.is_debug_build():
		add_child(PackPrototype.new(hud))
	player.fell.connect(_put_back.bind(player.respawn))
	player.died.connect(_on_died)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not _greeted:
		_greeted = true
		hud.say(GUIDE_TIP, 5.0)


## Combat uses the same systems in every playable map. Maps can tune them after super().
func _add_combat() -> void:
	webbing = Webbing.new(player)
	roll = DodgeRoll.new(player, webbing)
	execution = Execution.new(player, webbing)
	execution.executed.connect(roll.give_one)
	for part: Node in [webbing, roll, execution]:
		add_child(part)
	var extra := DuelHud.new()
	extra.roll = roll
	extra.execution = execution
	extra.rig = rig
	extra.marker = hud.marker
	hud.add_child(extra)
	hud.move_child(extra, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		RopeBase.forget_all()
		Zipline.forget_all()
		restart()
	elif event.is_action_pressed(&"shortcut") and shortcut_scene:
		travel(shortcut_scene, shortcut_marker)
	elif event.is_action_pressed(&"toggle_help"):
		add_child(Menu.over_the_game(Menu.Page.GUIDE))
	elif event.is_action_pressed(&"next_look"):
		_look.next()
		hud.say("%s\n%s" % [Look.title(), Look.LOOKS[Look.current].about], 5.0)
	elif event.is_action_pressed(&"toggle_free_climbing"):
		Player.free_climbing = not Player.free_climbing
		player.unhook()
		hud.say("Free climbing without rope: %s" % on_off(Player.free_climbing))
	elif event.is_action_pressed(&"toggle_god_mode"):
		if player.state == Player.State.FLY:
			player.stop_flying()
			hud.say("God mode: off")
		elif player.start_flying():
			hud.say("God mode: on\nJump: up   Let go: down   Run: faster", 4.0)
	elif event.is_action_pressed(&"toggle_grip"):
		player.grip_enabled = not player.grip_enabled
		hud.say("Grip limit when climbing freely: %s" % on_off(player.grip_enabled))
	elif event.is_action_pressed(&"ui_cancel"):
		add_child(Menu.over_the_game())
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func travel(scene: String, marker: StringName) -> void:
	if _busy:
		return
	_busy = true
	player.set_physics_process(false)
	await hud.fade_to_white().finished
	arrive_at = marker
	get_tree().change_scene_to_file(scene)


func restart() -> void:
	arrive_at = &""
	get_tree().reload_current_scene()


func _put_back(how: Callable) -> void:
	if _busy:
		return
	_busy = true
	await hud.fade_to_white().finished
	_busy = false
	how.call()
	hud.fade_from_white()


## Most places start over.
func _on_died() -> void:
	_put_back(restart)


func on_off(value: bool) -> String:
	return "on" if value else "off"
