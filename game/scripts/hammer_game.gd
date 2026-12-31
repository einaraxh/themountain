class_name HammerGame
extends RefCounted
## What the player does while a nail is hammered in. Each kind is a class of its own below,
## and KINDS lists them. The Hammer runs it: it gives the clicks, and gets back how good
## each blow was. To try another idea, add a class and put it in KINDS.

const GLANCING := 0
const GOOD := 1
const PERFECT := 2
## No blow came of it.
const NOTHING := -1

const GOLD := Color(1.0, 0.78, 0.3)
const PALE := Color(1.0, 0.93, 0.72)
const INK := Color(0.05, 0.07, 0.12, 0.7)
const STEEL := Color(0.33, 0.35, 0.42)
const HEAD := 21.0

static var KINDS: Array[GDScript] = [Pendulum, Release, Beat, Drift]
const TITLES: Array[String] = ["Pendulum", "Hold and release", "On the beat", "Drifting hammer"]

## How far each kind of blow drives the nail in. At 1 it is done.
var sinks: Array[float] = [0.0, 0.5, 1.0]
## 1 is the normal speed. A row of perfect blows makes it faster, and so does loose rock.
var tempo := 1.0
var hammer: Hammer


static func of(kind: int, at: Hammer, how_fast: float) -> HammerGame:
	var game: HammerGame = KINDS[kind].new()
	game.hammer = at
	game.tempo = how_fast
	game.start()
	return game


func start() -> void:
	pass


## Time goes by. A blow can come by itself, when he waited too long.
func tick(_delta: float) -> int:
	return NOTHING


## The button goes down, or up again. Returns how good the blow was, or NOTHING.
func press() -> int:
	return NOTHING


func release() -> int:
	return NOTHING


## Whether the mouse steers something, so that the view has to stand still.
func steers() -> bool:
	return false


func steer(_motion: Vector2) -> void:
	pass


## Drawn around the middle of `on`, in pixels.
func draw(_on: Control) -> void:
	pass


## How good a blow would be right now, for tests.
func quality_now() -> int:
	return GLANCING


static func _head(on: Control, rim := GOLD) -> void:
	on.draw_circle(Vector2.ZERO, HEAD + 4.0, INK, true, -1.0, true)
	on.draw_circle(Vector2.ZERO, HEAD, STEEL, true, -1.0, true)
	on.draw_arc(Vector2.ZERO, HEAD, 0, TAU, 32, rim, 3.0, true)


static func _ring(on: Control, at: Vector2, radius: float, color: Color, thick := 4.5) -> void:
	on.draw_arc(at, radius, 0, TAU, 40, INK, thick + 3.5, true)
	on.draw_arc(at, radius, 0, TAU, 40, color, thick, true)


## A hammer swings past the nail. Click as it crosses the middle.
class Pendulum extends HammerGame:
	## Seconds there and back, half the width of the swing in degrees, and how long it is in
	## pixels.
	const PERIOD := 1.25
	const WIDE := 58.0
	const LONG := 118.0
	## Seconds before or after the middle that still count.
	const PERFECT_TIME := 0.042
	const GOOD_TIME := 0.11
	## How long it hangs still after a blow.
	const PAUSE := 0.16

	var _phase := 0.0
	var _wait := 0.0

	func tick(delta: float) -> int:
		_wait -= delta
		if _wait <= 0.0:
			_phase = fmod(_phase + delta * TAU / PERIOD * tempo, TAU)
		return NOTHING

	func press() -> int:
		if _wait > 0.0:
			return NOTHING
		var quality := quality_now()
		_wait = PAUSE
		return quality

	## -1 to 1. It begins far out on one side.
	func _place() -> float:
		return cos(_phase)

	func quality_now() -> int:
		# Seconds from the middle, at the speed it has there.
		var off := absf(asin(_place())) / TAU * PERIOD / tempo
		return PERFECT if off < PERFECT_TIME else GOOD if off < GOOD_TIME else GLANCING

	func draw(on: Control) -> void:
		var pivot := Vector2(0, -LONG)
		for zone: Array in [[WIDE, Color(1, 1, 1, 0.16)], [_angle(GOOD_TIME), Color(PALE, 0.5)], [_angle(PERFECT_TIME), GOLD]]:
			var half := deg_to_rad(zone[0])
			on.draw_arc(pivot, LONG + HEAD + 14.0, PI / 2 - half, PI / 2 + half, 32, INK if zone[0] == WIDE else Color.TRANSPARENT, 13.0, true)
			on.draw_arc(pivot, LONG + HEAD + 14.0, PI / 2 - half, PI / 2 + half, 32, zone[1], 9.0, true)
		_head(on)
		var way := Vector2.DOWN.rotated(deg_to_rad(WIDE) * _place())
		var end := pivot + way * (LONG + HEAD + 4.0)
		on.draw_line(pivot, end, INK, 9.0, true)
		on.draw_line(pivot, end, Color(0.62, 0.45, 0.28), 5.0, true)
		on.draw_circle(pivot, 5.0, STEEL, true, -1.0, true)
		var side := way.orthogonal() * 17.0
		on.draw_line(end - side, end + side, INK, 21.0, true)
		on.draw_line(end - side * 0.92, end + side * 0.92, [Color(0.85, 0.87, 0.92), PALE, GOLD][quality_now()], 16.0, true)

	## How far from the middle it is after some seconds, in degrees.
	func _angle(seconds: float) -> float:
		return WIDE * sin(minf(seconds * tempo / PERIOD * TAU, PI / 2))


## Hold the button and a ring closes on the nail. Let go as it meets the rim. The click that
## places the nail already begins it, so a nail can go in with one press.
class Release extends HammerGame:
	const CLOSING := 0.62
	const FAR := 105.0
	const PERFECT_TIME := 0.05
	const GOOD_TIME := 0.13
	## Letting go this early was only a click. Nothing happens.
	const CLICK := 0.2

	var _held := false
	var _time := 0.0

	func start() -> void:
		_held = Input.is_action_pressed(&"fire")

	func tick(delta: float) -> int:
		if _held:
			_time += delta * tempo
			if _time > CLOSING + GOOD_TIME * tempo:
				return _done(GLANCING)
		return NOTHING

	func press() -> int:
		_held = true
		_time = 0.0
		return NOTHING

	func release() -> int:
		if not _held:
			return NOTHING
		if _time < CLICK:
			_done(NOTHING)
			return NOTHING
		return _done(quality_now())

	func _done(quality: int) -> int:
		_held = false
		_time = 0.0
		return quality

	func quality_now() -> int:
		var off := absf(_time - CLOSING) / tempo
		return PERFECT if _held and off < PERFECT_TIME else GOOD if _held and off < GOOD_TIME else GLANCING

	func draw(on: Control) -> void:
		_head(on)
		var radius := maxf(lerpf(FAR, HEAD, _time / CLOSING), 6.0)
		_ring(on, Vector2.ZERO, radius, [Color(1, 1, 1, 0.95 if _held else 0.4), PALE, GOLD][quality_now()])


## Rings close on the nail one after another. Click as each one lands: clang, clang, CLANG.
class Beat extends HammerGame:
	const GAP := 0.44
	const FAR := 120.0
	const PERFECT_TIME := 0.05
	const GOOD_TIME := 0.12
	## The first one lands after so many gaps.
	const FIRST := 1.7

	## Gaps until the next ring lands. Below 0 it is late.
	var _next := FIRST

	func start() -> void:
		sinks = [0.0, 0.25, 0.334]

	func tick(delta: float) -> int:
		_next -= delta / GAP * tempo
		if _next * GAP / tempo < -GOOD_TIME:
			_next += 1.0
			return GLANCING
		return NOTHING

	func press() -> int:
		if _next > 0.75:
			return NOTHING # Far too early: that was the last one, twice.
		var quality := quality_now()
		_next += 1.0
		return quality

	func quality_now() -> int:
		var off := absf(_next) * GAP / tempo
		return PERFECT if off < PERFECT_TIME else GOOD if off < GOOD_TIME else GLANCING

	func draw(on: Control) -> void:
		_head(on)
		for i in 3:
			var left := _next + i
			if left < 2.2:
				var strength := 1.0 - clampf(left / 2.2, 0.0, 1.0)
				var ink: Color = [Color(1, 1, 1, 0.25 + 0.7 * strength), PALE, GOLD][quality_now() if i == 0 else 0]
				_ring(on, Vector2.ZERO, HEAD + maxf(left, -0.4) * (FAR - HEAD) / 2.2, ink, 4.5 if i == 0 else 3.0)


## The first idea, kept to compare: the mouse steers a heavy hammer that keeps drifting off
## the nail. Its numbers are on the Hammer in player.tscn.
class Drift extends HammerGame:
	const TRAIL := 12
	## The hammer never gets further from the nail than this, in pixels.
	const REACH := 190.0
	const LIFT := 0.22

	var at := Vector2.ZERO
	var _speed := Vector2.ZERO
	var _lift := LIFT
	var _clock := randf() * 100.0
	var _noise := FastNoiseLite.new()
	var _trail: Array[Vector2] = []

	func start() -> void:
		sinks = [hammer.miss_sinks, hammer.good_sinks, hammer.perfect_sinks]
		_noise.frequency = 1.0
		_noise.seed = randi()
		_throw_off()

	func steers() -> bool:
		return true

	## The hammer is heavy: it drifts off in a slowly changing direction, and follows the
	## mouse with a little weight. Holding it still over the nail takes steady steering.
	func tick(delta: float) -> int:
		_lift -= delta
		_clock += delta
		var push := Vector2(_wander(0.0), _wander(40.0)) * hammer.drift_speed * tempo
		_speed = _speed.lerp(push, 1.0 - exp(-hammer.response * delta))
		at = (at + _speed * delta).limit_length(REACH)
		_trail.append(at)
		if _trail.size() > TRAIL:
			_trail.pop_front()
		return NOTHING

	## Smooth, mostly between -1 and 1.
	func _wander(lane: float) -> float:
		return clampf(_noise.get_noise_2d(_clock * hammer.drift_change, lane) * 2.4, -1.0, 1.0)

	func steer(motion: Vector2) -> void:
		# This much speed dies out after exactly that distance.
		_speed += motion * hammer.response

	func _throw_off() -> void:
		_speed = Vector2.from_angle(randf() * TAU) * hammer.recoil * hammer.response

	func press() -> int:
		if _lift > 0.0:
			return NOTHING
		var quality := quality_now()
		_lift = LIFT
		_trail.clear()
		_throw_off()
		return quality

	func quality_now() -> int:
		return PERFECT if at.length() <= hammer.perfect_radius else GOOD if at.length() <= hammer.good_radius else GLANCING

	func draw(on: Control) -> void:
		_head(on)
		for i in _trail.size() - 1:
			on.draw_line(_trail[i], _trail[i + 1], Color(1, 1, 1, 0.45 * i / TRAIL), 5.0, true)
		_ring(on, at, HEAD, [Color(1, 1, 1, 0.95), PALE, GOLD][quality_now()])
