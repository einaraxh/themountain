extends Segment
## The sawmill as a fight, in a map of its own: the compound with three ways in, and the
## cluster of nests in it. How the fight goes is in mill_cluster.gd. Here are his weapons,
## the time, and what happens when he falls.

const AXE_DAMAGE := 5
const BOLTS := 8

var fight := MillCluster.new()
var _start: Transform3D
var _time := 0.0
var _falls := 0

@onready var land: SawmillLand = $Land


func _ready() -> void:
	super()
	_start = player.global_transform
	player.place(_start)
	rig.snap_behind()
	player.leave_tools()
	# As in act 1: every stroke does the same. The third one would do 1.
	player.axe.strike_damage = AXE_DAMAGE
	player.axe.slashes = false
	player.learn(Crossbow.new())
	player.learn(player.axe)
	BasinGoods.give(player, BasinGoods.BOLTS, BOLTS)
	fight.name = "Fight"
	add_child(fight)
	fight.cleared.connect(_on_cleared)
	fight.setup(player, hud, land)
	_make_sounds()
	_cover_until_lit()


func _cover_until_lit() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 5
	cover.add_child(Menu.loading_screen())
	add_child(cover)
	await _look.dressed
	await get_tree().process_frame
	cover.queue_free()
	hud.title("The sawmill", "Red flags show three ways in.", 6.0)


func _make_sounds() -> void:
	var fall := AudioStreamPlayer3D.new()
	var rush: AudioStreamOggVorbis = preload("res://sounds/basin/waterfall.ogg").duplicate()
	rush.loop = true
	fall.stream = rush
	fall.position = Vector3(-76, 18, -154)
	fall.unit_size = 14.0
	add_child(fall)
	fall.play()


func _process(delta: float) -> void:
	if not fight.is_cleared():
		_time += delta


func _on_cleared() -> void:
	hud.title("The sawmill is quiet", "%d:%02d, and %d fall%s. R starts over." % [int(_time) / 60, int(_time) % 60, _falls, "" if _falls == 1 else "s"], 12.0)


func _on_died() -> void:
	if _busy:
		return
	_busy = true
	_falls += 1
	await hud.fade_to_white().finished
	fight.recover()
	player.health = player.max_health
	player.last_safe = _start
	player.respawn()
	rig.snap_behind()
	var missing := BOLTS - player.pack.count(BasinGoods.BOLTS)
	if missing > 0:
		BasinGoods.give(player, BasinGoods.BOLTS, missing)
	_busy = false
	hud.fade_from_white()
