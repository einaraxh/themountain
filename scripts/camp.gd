class_name Camp
extends Node3D
## A place to rest. The fire is lit when he comes by, and from then on he wakes up here
## when it goes badly.

signal lit(camp: Camp)

var player: Player
var is_lit := false

var _flames: Array[MeshInstance3D] = []
var _light := OmniLight3D.new()
var _time := 0.0


func _ready() -> void:
	_build()
	for i in 4:
		var flame := BasinBuildings.glow(self, Vector3(sin(i * 1.6) * 0.16, 0.4, cos(i * 1.6) * 0.16), Vector3(0.26, 0.6, 0.26), [Color(1.0, 0.55, 0.16), Color(1.0, 0.72, 0.25), Color(1.0, 0.44, 0.12), Color(1.0, 0.86, 0.45)][i])
		flame.hide()
		_flames.append(flame)
	_light.light_color = Color(1.0, 0.62, 0.3)
	_light.light_energy = 0.0
	_light.omni_range = 9.0
	_light.position.y = 1.2
	add_child(_light)


func _build() -> void:
	var made := BasinBuilder.new(9).use(BasinPaint.ROCK, BasinLand.DARK_WARM)
	for i in 8:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		made.lump(way * 0.72 + Vector3.UP * 0.08, Vector3.ONE * 0.24, i)
	made.use(BasinPaint.WOOD, BasinBuildings.TIMBER)
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		made.round_beam(way * 0.5, Vector3.UP * 0.62 - way * 0.05, 0.08, 0.06, 5)
	# A log to sit on, and a rolled out hide.
	made.round_beam(Vector3(-1.1, 0.24, 1.7), Vector3(1.0, 0.24, 1.9), 0.27, 0.25, 7, BasinBuildings.PLANK)
	made.use(BasinPaint.EARTH, Color(0.56, 0.36, 0.24), Color(0.66, 0.44, 0.30))
	made.block(Vector3(1.9, 0.06, -0.5), Vector3(0.95, 0.12, 1.9), 0.3)
	made.block(Vector3(2.15, 0.17, -1.3), Vector3(0.7, 0.18, 0.35), 0.3)
	made.finish(self, "Camp", 0)


## Where he wakes up: on the hide, looking at the fire.
func bed() -> Transform3D:
	return Transform3D(global_basis * Basis(Vector3.UP, 1.3), to_global(Vector3(1.6, 0.0, 0.5)))


func boy_place() -> Vector3:
	return to_global(Vector3(0.5, 0.0, 1.15))


func light(quietly := false) -> void:
	is_lit = true
	BasinSounds.hum(self, Vector3.UP * 0.4, "fire", -6.0, 3.0, 22.0)
	for flame in _flames:
		flame.show()
	if quietly:
		return
	Effects.burst(get_parent(), global_position + Vector3.UP * 0.5, Vector3.UP, 18, 3.0, 0.05, Color(1.0, 0.7, 0.3), 0.9)
	Effects.play(get_parent(), global_position, Effects.swish(), 0.5, 2.0)


func _process(delta: float) -> void:
	if not is_lit:
		return
	_time += delta
	for i in _flames.size():
		var beat := 0.75 + 0.35 * sin(_time * (7.0 + i * 1.7) + i * 2.0)
		_flames[i].scale = Vector3(1.1 - beat * 0.25, beat, 1.1 - beat * 0.25)
		_flames[i].position.y = 0.16 + 0.3 * beat
		_flames[i].rotation.y = _time * (0.6 + i * 0.3)
	_light.light_energy = 1.5 + 0.25 * sin(_time * 9.0) + 0.15 * sin(_time * 14.3)


func _physics_process(_delta: float) -> void:
	if player and player.global_position.distance_to(global_position) < 4.5 and player.state == Player.State.GROUND:
		if not is_lit:
			light()
			lit.emit(self)
		elif not has_meta(&"current"):
			lit.emit(self)
