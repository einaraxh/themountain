class_name BasinSounds
extends Node
## What is heard in act 1. The music is one piece in four layers that play together, and
## each joins when he has come a bit further. A fifth, restless one takes over while
## spiders are after him. Around it lie the sea, the birds, the wind and the river.

const FOLDER := "res://sounds/basin/"
## The layers, how far he must have come for each, and how loud it is.
const LAYERS: Array[Array] = [["music_harp", 0, -9.0], ["music_wood", 2, -12.0], ["music_strings", 4, -14.0], ["music_brass", 6, -13.0]]
const SILENT := -60.0
const FADE := 5.0
## Spiders closer than this are heard in the music.
const DANGER_REACH := 13.0

var player: Player
var step := 0

var _music := AudioStreamPlayer.new()
var _together := AudioStreamSynchronized.new()
var _loud: Array[float] = []
var _danger := AudioStreamPlayer.new()
var _threat := 0.0
var _calm := 0.0
var _sea := AudioStreamPlayer.new()
var _birds := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _rush: AudioStreamPlayer3D
var _look_wait := 0.0


static func loop(title: String) -> AudioStream:
	var sound := load(FOLDER + title + ".ogg" if not title.begins_with("res:") else title) as AudioStreamOggVorbis
	sound.loop = true
	return sound


## One sound, at a place.
static func play(stage: Node3D, at: Vector3, title: String, volume_db := 0.0, pitch := 1.0) -> void:
	var speaker := _speaker(load(FOLDER + title + ".ogg"), volume_db, 12.0, 140.0)
	speaker.pitch_scale = pitch
	stage.add_child(speaker)
	speaker.global_position = at
	speaker.play()
	speaker.finished.connect(speaker.queue_free)


static func _speaker(sound: AudioStream, volume_db: float, size: float, far: float) -> AudioStreamPlayer3D:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = sound
	speaker.volume_db = volume_db
	speaker.unit_size = size
	speaker.max_distance = far
	speaker.bus = &"Ambience"
	return speaker


## Something that sounds all the time where it is: water, a fire, a wheel.
static func hum(at: Node3D, spot: Vector3, title: String, volume_db: float, size: float, far: float) -> AudioStreamPlayer3D:
	var speaker := _speaker(loop(title), volume_db, size, far)
	at.add_child(speaker)
	speaker.position = spot
	speaker.play(randf() * 20.0)
	return speaker


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS # Carries on behind the menu.
	_together.stream_count = LAYERS.size()
	for i in LAYERS.size():
		_together.set_sync_stream(i, loop(LAYERS[i][0]))
		_together.set_sync_stream_volume(i, SILENT)
		_loud.append(SILENT)
	_start(_music, _together, &"Music", 0.0)
	_start(_danger, loop("music_danger"), &"Music", SILENT)
	_start(_sea, loop("sea"), &"Ambience", SILENT)
	_start(_birds, loop("birds"), &"Ambience", SILENT)
	_start(_wind, loop("res://sounds/snowy_wind.ogg"), &"Ambience", SILENT)


func _start(speaker: AudioStreamPlayer, sound: AudioStream, bus: StringName, volume_db: float) -> void:
	speaker.stream = sound
	speaker.bus = bus
	speaker.volume_db = volume_db
	add_child(speaker)
	speaker.play()


func _process(delta: float) -> void:
	_listen(delta)
	# Above -40 dB a fade is heard, below it goes quickly.
	for i in LAYERS.size():
		var goal: float = LAYERS[i][2] if step >= LAYERS[i][1] else SILENT
		_loud[i] = _toward(_loud[i], goal, delta / FADE)
		_together.set_sync_stream_volume(i, _loud[i])
	_music.volume_db = lerpf(0.0, -14.0, _threat)
	_danger.volume_db = linear_to_db(maxf(_threat, 0.001)) - 8.0
	var at := player.global_position
	# The sea is loudest at the water's edge, and still there from the terraces.
	var inland := clampf(-at.z / 110.0, 0.0, 1.0) + clampf(at.y / 60.0, 0.0, 0.6)
	_sea.volume_db = _toward(_sea.volume_db, lerpf(-9.0, -34.0, clampf(inland, 0.0, 1.0)), delta)
	var indoors := Rect2(-31, -125, 20, 26).has_point(Vector2(at.x, at.z)) and at.y < 14.0
	var woods := smoothstep(8.0, 20.0, at.y) * smoothstep(60.0, 30.0, at.x)
	var high := smoothstep(12.0, 32.0, at.y) * smoothstep(40.0, 90.0, at.x)
	_birds.volume_db = _toward(_birds.volume_db, -46.0 if indoors else lerpf(-19.0, -11.0, woods) - high * 10.0, delta)
	_wind.volume_db = _toward(_wind.volume_db, -40.0 if indoors else lerpf(-30.0, -11.0, high), delta)


## In decibels, but even to the ear.
static func _toward(now: float, goal: float, share: float) -> float:
	return linear_to_db(maxf(move_toward(db_to_linear(now), db_to_linear(goal), share * maxf(db_to_linear(goal), db_to_linear(now))), 0.001))


## Are any of them after him? It takes a while to calm down again.
func _listen(delta: float) -> void:
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.25
		var hunted := false
		for enemy in get_tree().get_nodes_in_group(&"enemies"):
			var spider := enemy as Spider
			if spider and not spider.state in [Spider.State.IDLE, Spider.State.HOMEWARD] and spider.global_position.distance_to(player.global_position) < DANGER_REACH:
				hunted = true
				break
		_calm = 0.0 if hunted else _calm + 0.25
	_threat = move_toward(_threat, 1.0 if _calm < 4.0 else 0.0, delta / (1.2 if _calm < 4.0 else 5.0))


## The water that comes when the jam is gone.
func let_the_river_go(stage: Node3D, quietly := false) -> void:
	if _rush:
		return
	_rush = hum(stage, Vector3(-62.5, 3.0, -78.5), "waterfall", 2.0, 11.0, 150.0)
	var brook := hum(stage, Vector3(-53.0, 1.5, -56.0), "stream", 0.0, 7.0, 60.0)
	var lower := hum(stage, Vector3(-60.0, 1.0, -20.0), "stream", 0.0, 7.0, 60.0)
	if quietly:
		return
	for speaker: AudioStreamPlayer3D in [_rush, brook, lower]:
		var full := speaker.volume_db
		speaker.volume_db = SILENT
		var swell := speaker.create_tween()
		swell.tween_interval(0.4 if speaker == _rush else 6.0)
		swell.tween_property(speaker, "volume_db", full, 1.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
