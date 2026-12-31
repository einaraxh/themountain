class_name MillThread
extends Node3D
## A thread of web between two nests. A thick one feeds the big nest: it is taut, and lumps
## of light travel along it. With the nest at its far end dead it hangs slack and grey. A
## thin one shows which nests can rebuild each other, and spiders walk along it.

const PIECES := 14
const LIVE := Color(0.86, 0.88, 0.78)
const DEAD := Color(0.42, 0.42, 0.40)
const LIGHT := Color(0.70, 0.95, 0.35)

## Where it runs: from the edge to the middle, by way of points in between.
var points: Array[Vector3] = []
var thick := 0.16
var feeds := false
var alive := true: set = _set_alive

var _line: MeshInstance3D
var _lumps: Array[MeshInstance3D] = []
var _time := randf() * 5.0
var _slack := 0.0


func _ready() -> void:
	if feeds:
		for i in 3:
			_lumps.append(BasinBuildings.glow(self, Vector3.ZERO, Vector3.ONE * 0.42, LIGHT))
	_draw()


## A place on it, from 0 to 1.
func at(share: float) -> Vector3:
	var along := clampf(share, 0.0, 1.0) * (points.size() - 1)
	var i := mini(floori(along), points.size() - 2)
	var part := along - i
	var length := points[i].distance_to(points[i + 1])
	var sag := length * lerpf(0.035, 0.16, _slack) * 4.0 * part * (1.0 - part)
	return points[i].lerp(points[i + 1], part) + Vector3.DOWN * sag


func length() -> float:
	var sum := 0.0
	for i in points.size() - 1:
		sum += points[i].distance_to(points[i + 1])
	return sum


func _process(delta: float) -> void:
	if not alive:
		return
	_time += delta
	for i in _lumps.size():
		var share := fposmod(_time * 5.0 / length() + float(i) / _lumps.size(), 1.0)
		_lumps[i].position = at(share)
		_lumps[i].rotation = Vector3(_time, _time * 1.3, 0.0)


func _set_alive(value: bool) -> void:
	if alive == value:
		return
	alive = value
	for lump in _lumps:
		lump.visible = alive
	if is_inside_tree():
		create_tween().tween_method(_hang, _slack, 0.0 if alive else 1.0, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _hang(slack: float) -> void:
	_slack = slack
	_draw()


func _draw() -> void:
	if _line:
		_line.queue_free()
	var color := LIVE if alive else DEAD
	var web := BasinBuilder.new(3).use(BasinPaint.SNOW, color.darkened(0.12), color)
	var wide := thick * (1.0 if alive else 0.55)
	var count := PIECES * (points.size() - 1)
	for i in count:
		web.round_beam(at(float(i) / count), at(float(i + 1) / count), wide, wide, 5)
	_line = web.part(self)
