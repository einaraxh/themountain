class_name RollingLogs
extends Node3D
## A pile of logs at the top of the ramp by the sawmill, held by one wedge. Cut it, and
## they roll through the yard over whatever is there.

const LONG := 7.0
const RADIUS := 0.5

var player: Player

var _logs: Array[Dictionary] = []
var _rolling := false
var _hit := {}
var _wedge: Choppable

@onready var _middle := Vector3(BasinPlan.YARD.x, BasinPlan.YARD_LEVEL, BasinPlan.YARD.y)


func _ready() -> void:
	for i in 5:
		var node := LogRun.log_mesh(60 + i, LONG).part(self)
		var at := 27.2 - (i % 3) * 1.0 - (0.5 if i > 2 else 0.0)
		_logs.append({"node": node, "x": at, "up": 0.86 if i > 2 else 0.0, "speed": 0.0, "wait": i * 0.3})
		_put(_logs[i])
	_wedge = Choppable.new()
	var wedge := _wedge
	wedge.position = _middle + Vector3(24.4, 1.6, 4.7)
	wedge.full_health = 5
	add_child(wedge)
	var wood := BasinBuilder.new(3).use(BasinPaint.WOOD, Color(0.80, 0.55, 0.30))
	wood.beam(Vector3(0, -2.0, 0), Vector3(0, 2.0, 0), 0.24)
	wood.beam(Vector3(0, 1.9, 0.1), Vector3(0, 1.9, -2.0), 0.24)
	wood.use(BasinPaint.PALE, Color(0.82, 0.24, 0.16))
	wood.block(Vector3(0, 0.25, 0), Vector3(0.32, 0.4, 0.32))
	wedge.shaky = wood.part(wedge)
	wedge.cut.connect(func(_from: Vector3) -> void:
		wedge.queue_free()
		_rolling = true
		Effects.play(get_parent(), _middle + Vector3(24, 3, 0), Effects.rumble(), 1.2, 6.0))


## Along the ramp and out over the yard, as seen from the middle of the mill.
func _put(log: Dictionary) -> void:
	var x: float = log.x
	var floor_y := lerpf(0.65, 4.5, clampf(inverse_lerp(17.6, 28.0, x), 0.0, 1.0)) if x > 17.0 else 0.0
	(log.node as Node3D).position = _middle + Vector3(x, floor_y + RADIUS + log.up, 0)
	(log.node as Node3D).rotation = Vector3(0, 0, (27.0 - x) / RADIUS)


func _physics_process(delta: float) -> void:
	if not _rolling:
		return
	var moving := false
	for i in _logs.size():
		var log := _logs[i]
		log.wait -= delta
		var stop := _stop_of(i)
		if log.wait > 0.0 or log.x <= stop:
			moving = moving or log.wait > 0.0
			continue
		moving = true
		log.up = move_toward(log.up, 0.0, delta * 2.0)
		log.speed = log.speed + 6.5 * delta if log.x > 17.0 else maxf(log.speed - 1.2 * delta, 2.0)
		log.x = maxf(log.x - log.speed * delta, stop)
		_put(log)
		_run_over(log.node.global_position, log.speed)
	if not moving:
		_rolling = false
		_settle()


func _stop_of(i: int) -> float:
	return 5.6 + (i % 3) * 1.05


func has_rolled() -> bool:
	return not is_instance_valid(_wedge) or _wedge.health <= 0


## They lie where they stop, as when he left.
func restore() -> void:
	_wedge.health = 0
	_wedge.queue_free()
	for i in _logs.size():
		_logs[i].x = _stop_of(i)
		_logs[i].up = 0.0
		_put(_logs[i])
	_settle()


func _settle() -> void:
	var ends: Array = []
	for log in _logs:
		ends.append([log.node.position, Vector3(0.9, 0.95, LONG)])
	var holder := Node3D.new()
	add_child(holder)
	BasinBuilder.solid(holder, ends)


func _run_over(at: Vector3, speed: float) -> void:
	var reach := func(thing: Node3D) -> bool:
		var to := thing.global_position - at
		return absf(to.x) < 1.1 and absf(to.z) < LONG / 2.0 + 0.4 and absf(to.y) < 1.6
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		if reach.call(enemy) and not _hit.has(enemy.get_instance_id()):
			_hit[enemy.get_instance_id()] = true
			enemy.call(&"take_hit", at + Vector3.RIGHT, 30, 9.0)
	if reach.call(player) and speed > 2.5:
		player.take_bite(at + Vector3.RIGHT, 24.0)
