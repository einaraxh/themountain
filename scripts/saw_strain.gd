class_name SawStrain
extends RefCounted
## The one rule for everything that cuts in the saw machine. The harder it is pushed into the
## wood the faster it cuts, but the more it is slowed down. Pushed too hard, it stalls. It is
## fastest a little before that.

signal stalled

## How hard it brakes when pushed with a pressure of 1. Lower is easier.
const BRAKE := 0.55
## How fast it slows down and recovers.
const HASTE := 2.6
## Slower than this it stops altogether, for so many seconds.
const STALLS_AT := 0.28
const STUCK := 1.5
## The least that is left when somebody leans on it all the time.
const CREEP := 0.1

## 1 is full speed, 0 is standing still.
var turn := 1.0

var _stuck := 0.0
var _running := true


## `pressure`: 0 is no contact, 0.8 is as good as it gets, above 1.1 it stalls before long.
func step(pressure: float, delta: float) -> void:
	if _stuck > 0.0:
		_stuck -= delta
		turn = move_toward(turn, 0.0, delta * 4.0)
		return
	turn += (maxf(1.0 - BRAKE * pressure * pressure, CREEP) - turn) * minf(HASTE * delta, 1.0)
	# After a stall it has to come up to speed before it can do it again. Whoever still
	# leans on it meanwhile only gets on slowly.
	_running = _running or turn > 0.6
	if _running and turn < STALLS_AT:
		_stuck = STUCK
		_running = false
		stalled.emit()


func is_stuck() -> bool:
	return _stuck > 0.0


## How much it cuts, as a share of what it would without being slowed down.
func bite(pressure: float) -> float:
	return 0.0 if is_stuck() else pressure * turn


## 0 when all is well, 1 when it is about to stall. This is what Gnorp and the belts show.
func worry() -> float:
	return 1.0 if is_stuck() else smoothstep(0.18, 0.62, 1.0 - turn)


func reset() -> void:
	turn = 1.0
	_stuck = 0.0
	_running = true
