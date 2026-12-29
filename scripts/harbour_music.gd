class_name HarbourMusic
extends AudioStreamPlayer
## Layers of one piece that play together the whole time. The horns bring them in. Every
## layer rests now and then, so there is silence in between.

const LAYERS: Array[String] = ["music_wind", "music_strings", "music_harp", "music_brass"]

var wanted: Array[float] = [1.0, 0.0, 0.0, 0.0]
## Everything steps back for a while when this is above 0.
var hush := 0.0
var _now: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _together := AudioStreamSynchronized.new()


func _ready() -> void:
	bus = HarbourSounds.bus(&"Music")
	_together.stream_count = LAYERS.size()
	for i in LAYERS.size():
		_together.set_sync_stream(i, HarbourSounds.loop(LAYERS[i]))
		_together.set_sync_stream_volume(i, -60.0)
	stream = _together
	volume_db = -4.0


func _process(delta: float) -> void:
	hush = maxf(hush - delta, 0.0)
	for i in LAYERS.size():
		var goal := 0.0 if hush > 0.0 else wanted[i]
		_now[i] = move_toward(_now[i], goal, delta / (1.5 if hush > 0.0 else 7.0))
		_together.set_sync_stream_volume(i, linear_to_db(maxf(_now[i], 0.001)))
