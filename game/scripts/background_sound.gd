class_name BackgroundSound
extends AudioStreamPlayer
## Music or wind that loops behind a level. Give it a stream and a bus, "Music" or
## "Ambience". Coming back to a level picks the sound up where it was left.

@export var fade_in := 4.0

static var _left_at := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS # Carries on behind the menu.
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	var full := volume_db
	volume_db = -60.0
	play(_left_at.get(stream.resource_path, 0.0))
	create_tween().tween_property(self, ^"volume_db", full, fade_in).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func _exit_tree() -> void:
	_left_at[stream.resource_path] = get_playback_position()
