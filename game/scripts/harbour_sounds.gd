class_name HarbourSounds
extends RefCounted
## The recorded and rendered sounds of the cloud harbour, in sounds/harbour/.

const FOLDER := "res://sounds/harbour/"


static func bus(title: StringName) -> StringName:
	return title if AudioServer.get_bus_index(title) >= 0 else &"Master"


static func _load(title: String) -> AudioStream:
	var path := FOLDER + title + ".ogg"
	return load(path) if ResourceLoader.exists(path) else null


static func loop(title: String) -> AudioStream:
	var sound := _load(title) as AudioStreamOggVorbis
	if sound:
		sound.loop = true
	return sound


static func play(stage: Node3D, at: Vector3, title: String, pitch := 1.0, volume_db := 0.0, size := 14.0) -> void:
	var sound := _load(title)
	if sound == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = sound
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.unit_size = size
	player.max_distance = 900.0
	player.bus = bus(&"Ambience")
	stage.add_child(player)
	player.global_position = at
	player.play()
	player.finished.connect(player.queue_free)
