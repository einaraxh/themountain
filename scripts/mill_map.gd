extends Segment
## The new sawmill by itself, to try the fight: break every egg and cover every hole. The
## mill is a part, MillPart, that act 1 uses too. Here are only the land round it, his
## weapons, the time, and what happens when he falls.

const BOLTS := 10

var kit := TileKit.new()
var mill := MillPart.new()
var _webbing: Webbing
var _roll: DodgeRoll
var _execution: Execution
var _start: Transform3D
var _time := 0.0
var _falls := 0


func _ready() -> void:
	RopeBase.forget_all()
	Zipline.forget_all()
	mill.at = Vector3.ZERO
	add_child(mill)
	_around()
	kit.commit(self)
	super()
	_start = player.global_transform
	player.place(_start)
	rig.snap_behind()
	player.leave_tools()
	player.axe.slashes = false
	player.axe.strike_damage = 1
	var bow := Crossbow.new()
	bow.damage = 3
	bow.shot_range = 24.0
	player.learn(bow)
	player.learn(player.axe)
	_webbing = Webbing.new(player)
	_roll = DodgeRoll.new(player, _webbing)
	_execution = Execution.new(player, _webbing)
	_execution.executed.connect(_roll.give_one)
	for part: Node in [_webbing, _roll, _execution]:
		add_child(part)
	var extra := DuelHud.new()
	extra.roll = _roll
	extra.execution = _execution
	extra.rig = rig
	extra.marker = hud.marker
	hud.add_child(extra)
	hud.move_child(extra, 0)
	_fill_bolts()
	mill.setup(player, hud, _webbing)
	mill.water = true
	mill.cleared.connect(_on_cleared)
	hud.title("It's not safe to work here", "Break every egg and cover the three holes.", 6.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	kit.shade(get_world_3d().direct_space_state)


## The meadow in front, the slope up, and high rock behind and on the left.
func _around() -> void:
	var low := func(_p: Vector2) -> float: return -MillYard.DROP
	var grass := func(_p: Vector2) -> int: return TilePaint.GRASS
	kit.ground(Rect2i(-14, 7, 31, 11), grass, low)
	kit.ground(Rect2i(7, -10, 10, 17), grass, low)
	kit.strew(Rect2(-50, 32, 100, 36), 90, TilePaint.GRASS, grass, low, ["tuft", "tuft", "flowers", "bush"])
	var up := func(p: Vector2) -> float: return clampf(-MillYard.DROP + (52.0 - p.y) / 3.0, -MillYard.DROP - 0.12, 0.02)
	kit.cliff([Vector2(1, 6.9), Vector2(1, 14), Vector2(3, 14), Vector2(3, 6.9)], -MillYard.DROP, up, func(_p: Vector2) -> int: return TilePaint.PATH)
	var high := func(_p: Vector2) -> float: return 14.0
	kit.cliff([Vector2(-18, -14), Vector2(-18, 18), Vector2(-14, 18), Vector2(-14, -10), Vector2(17, -10), Vector2(17, -14)], -MillYard.DROP, high, grass)
	kit.cliff([Vector2(-14.2, 18), Vector2(-14.2, 22), Vector2(21, 22), Vector2(21, -14), Vector2(17, -14), Vector2(17, 18)], -MillYard.DROP, func(_p: Vector2) -> float: return 1.0, grass)
	kit.oak(Vector3(36, -MillYard.DROP, 16), 0.9)
	for tree: Vector3 in [Vector3(-40, 44, 1.0), Vector3(-26, 60, 0.9), Vector3(34, 50, 1.1), Vector3(48, 34, 0.9), Vector3(44, 4, 1.0), Vector3(52, -20, 1.1), Vector3(38, -30, 0.9), Vector3(-10, 62, 1.0)]:
		kit.spruce(Vector3(tree.x, -MillYard.DROP, tree.y), tree.z)


func _fill_bolts() -> void:
	var missing := BOLTS - player.pack.count(BasinGoods.BOLTS)
	if missing > 0:
		BasinGoods.give(player, BasinGoods.BOLTS, missing)


func _process(delta: float) -> void:
	if not mill.is_cleared():
		_time += delta


func _on_cleared() -> void:
	hud.title("Safe to work here", "%d:%02d, and %d fall%s. R starts over." % [int(_time) / 60, int(_time) % 60, _falls, "" if _falls == 1 else "s"], 12.0)


func _on_died() -> void:
	if _busy:
		return
	_busy = true
	_falls += 1
	await hud.fade_to_white().finished
	mill.recover()
	_webbing.clear()
	_roll.stock = DodgeRoll.MOST
	_execution.wait = 0.0
	_fill_bolts()
	player.health = player.max_health
	player.last_safe = _start
	player.respawn()
	rig.snap_behind()
	_busy = false
	hud.fade_from_white()
