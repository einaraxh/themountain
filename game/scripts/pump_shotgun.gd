class_name PumpShotgun
extends Shotgun
## Hits like the double-barrelled shotgun, but one shot at a time, with a pump in
## between. It never runs dry: there is no magazine and no reloading yet.

## When the slide goes back and forward again, in seconds into the pump sound.
const SLIDE_BACK := 0.13
const SLIDE_FORWARD := 0.36
const SLIDE_SECONDS := 0.07

@export_group("Pump")
## Seconds from the shot until he starts to pump.
@export var pump_delay := 0.22
## How long the pump itself takes. The sound speeds up or slows down to match.
@export var pump_time := 0.55
## How far the slide moves, in metres.
@export var slide_length := 0.2

@export_group("Shells")
## Sideways, up and backwards, in metres per second.
@export var shell_speed := Vector3(2.0, 2.6, 0.7)

@export_group("Sound")
@export var shot_sound: AudioStream
@export var shot_volume_db := -3.0
@export var pump_sound: AudioStream
@export var pump_volume_db := -2.0

## Seconds since the shot, while the next one is not in the chamber yet.
var _pumping := 0.0
var _shell_waiting := false

@onready var _slide: Node3D = $Slide
@onready var _slide_rest := _slide.position


func set_equipped(value: bool) -> void:
	super(value)
	# Put away halfway through, the whole pump is left to do.
	_pumping = minf(_pumping, pump_delay * 0.5)


func _physics_process(delta: float) -> void:
	if equipped and rounds == 0:
		var before := _pumping
		_pumping += delta
		if before < pump_delay and _pumping >= pump_delay:
			Effects.play(player.get_parent(), global_position, pump_sound, _sound_length() / pump_time, pump_volume_db)
		if _pumping >= pump_delay + pump_time:
			rounds = 1
	super(delta)


## After the shot he snaps it back to his chest, pumps it there and swings it out again as
## the slide goes home.
func _move(delta: float) -> void:
	_raise(delta)
	var at := 0.0
	if rounds == 0:
		at = maxf(_pumping - pump_delay, 0.0) * _sound_length() / pump_time
	var back := smoothstep(SLIDE_BACK, SLIDE_BACK + SLIDE_SECONDS, at) \
			- smoothstep(SLIDE_FORWARD, SLIDE_FORWARD + SLIDE_SECONDS, at)
	_slide.position = _slide_rest + Vector3(0, 0, slide_length * back)
	if _shell_waiting and at >= SLIDE_BACK + SLIDE_SECONDS:
		_shell_waiting = false
		_eject()
	_chest = 0.0
	if rounds == 0:
		_chest = smoothstep(pump_delay - snap_time, pump_delay, _pumping) \
				* (1.0 - smoothstep(SLIDE_FORWARD, _sound_length() - 0.03, at))
	_hold(back)


## Round the thin part of the stock.
func right_hand() -> Vector3:
	return transform * Vector3(0, -0.04, 0.07)


## On the slide, wherever that is.
func _fore_end() -> Vector3:
	return _slide.position + Vector3(0, -0.035, 0)


## The empty shell leaves on the right side, just in front of his hand.
func _eject() -> void:
	var from := global_transform * Transform3D(Basis.IDENTITY, Vector3(0.05, 0.03, -0.16))
	var out := global_basis.orthonormalized() * Vector3(1, 0, 0)
	var back := global_basis.orthonormalized() * Vector3(0, 0, 1)
	var speed := out * shell_speed.x + Vector3.UP * shell_speed.y + back * shell_speed.z
	SpentShell.eject(player.get_parent(), from, speed * randf_range(0.85, 1.15) + player.velocity * 0.7)


## A click during the pump is kept, and goes off as soon as the next shot is ready.
func pull_trigger() -> void:
	if rounds == 0:
		_asked = can_shoot()
		return
	super()
	if rounds == 0:
		_pumping = 0.0
		_shell_waiting = true


func loaded() -> float:
	return 1.0 if rounds > 0 else minf(_pumping / (pump_delay + pump_time), 0.99)


func _bang(stage: Node3D, at: Vector3) -> void:
	Effects.play(stage, at, shot_sound, 1.0, shot_volume_db)


## The part of the pump sound that matters. After that it only rings out.
func _sound_length() -> float:
	return SLIDE_FORWARD + SLIDE_SECONDS + 0.07
