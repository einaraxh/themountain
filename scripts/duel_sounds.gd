class_name DuelSounds
extends RefCounted
## What the duel sounds like, made by calculation like the sounds in effects.gd.


## An axe into something hard with something soft inside: a dull thump, a crunch, a snap.
static func chop() -> AudioStream:
	return Effects._sound(&"duel_chop", 0.4, func(t: float) -> float:
		var thump := sin(TAU * (62.0 * t + 3.2 * (1.0 - exp(-t * 40.0)))) * exp(-t * 13.0)
		var crunch := randf_range(-1.0, 1.0) * exp(-t * 28.0) * (1.0 if sin(TAU * 47.0 * t) > -0.2 else 0.25)
		var snap := randf_range(-1.0, 1.0) * exp(-absf(t - 0.055) * 160.0) * 0.8
		return clampf(thump * 0.95 + crunch * 0.6 + snap, -1.0, 1.0) * 0.9)


## The end of one: heavy, wet and long.
static func crush() -> AudioStream:
	return Effects._sound(&"duel_crush", 0.9, func(t: float) -> float:
		var thump := sin(TAU * (40.0 * t + 4.5 * (1.0 - exp(-t * 26.0)))) * exp(-t * 6.0)
		var crunch := randf_range(-1.0, 1.0) * exp(-t * 11.0) * (0.35 + 0.65 * absf(sin(TAU * 23.0 * t)))
		return clampf(thump + crunch * 0.7, -1.0, 1.0) * 0.95)


static func thud() -> AudioStream:
	return Effects._sound(&"duel_thud", 0.45, func(t: float) -> float:
		return (sin(TAU * (48.0 * t + 2.0 * (1.0 - exp(-t * 30.0)))) * exp(-t * 11.0) + randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.3) * 0.9)


## It rises. The pitch rises with it, so that one can hear when it is up.
static func hiss() -> AudioStream:
	return Effects._sound(&"duel_hiss", 0.55, func(t: float) -> float:
		var up := t / 0.55
		var buzz := signf(sin(TAU * (90.0 * t + 170.0 * t * t))) * 0.22
		return (randf_range(-1.0, 1.0) * 0.4 + buzz) * up * minf((1.0 - up) * 12.0, 1.0))


## Now.
static func tick() -> AudioStream:
	return Effects._sound(&"duel_tick", 0.16, func(t: float) -> float:
		return (sin(TAU * 1500.0 * t) + 0.5 * sin(TAU * 2260.0 * t)) * exp(-t * 34.0) * 0.5)


## A small dry shell that breaks: a click, and splinters right after it.
static func snap() -> AudioStream:
	return Effects._sound(&"duel_snap", 0.16, func(t: float) -> float:
		var click := (sin(TAU * 2700.0 * t) * 0.6 + randf_range(-1.0, 1.0)) * exp(-t * 260.0)
		var splinters := randf_range(-1.0, 1.0) * (exp(-absf(t - 0.022) * 420.0) * 0.8 + exp(-absf(t - 0.047) * 500.0) * 0.5 + exp(-absf(t - 0.08) * 600.0) * 0.3)
		return clampf((click + splinters) * 1.8 + sin(TAU * 260.0 * t) * exp(-t * 70.0) * 0.5, -1.0, 1.0))


static func screech() -> AudioStream:
	return Effects._sound(&"duel_screech", 0.6, func(t: float) -> float:
		var pitch := 900.0 * t - 480.0 * t * t + 6.0 * sin(TAU * 31.0 * t) / 6.0
		return (sin(TAU * pitch) * 0.45 + randf_range(-1.0, 1.0) * 0.25) * exp(-t * 5.0) * minf(t * 60.0, 1.0))


static func spit() -> AudioStream:
	return Effects._sound(&"duel_spit", 0.25, func(t: float) -> float:
		return (sin(TAU * (520.0 * t - 700.0 * t * t)) * 0.4 + randf_range(-1.0, 1.0) * 0.5) * exp(-t * 16.0))


## He rolls.
static func roll() -> AudioStream:
	return Effects._sound(&"duel_roll", 0.35, func(t: float) -> float:
		return (randf_range(-1.0, 1.0) * 0.35 * absf(sin(TAU * 6.0 * t)) + sin(TAU * 70.0 * t) * 0.3) * exp(-t * 6.0))


## A small bite: two teeth that meet, and a little wetness.
static func nip() -> AudioStream:
	return Effects._sound(&"duel_nip", 0.14, func(t: float) -> float:
		var teeth := (sin(TAU * 1150.0 * t) * 0.5 + randf_range(-1.0, 1.0)) * (exp(-t * 190.0) + 0.7 * exp(-absf(t - 0.028) * 320.0))
		return clampf(teeth * 1.3 + sin(TAU * (210.0 * t - 500.0 * t * t)) * exp(-t * 36.0) * 0.8, -1.0, 1.0) * 0.9)


## A blade through everything at once.
static func execute() -> AudioStream:
	return Effects._sound(&"duel_execute", 0.7, func(t: float) -> float:
		var steel := (sin(TAU * 2100.0 * t) + sin(TAU * 3170.0 * t) * 0.6) * exp(-t * 9.0) * 0.25
		var rush := randf_range(-1.0, 1.0) * exp(-absf(t - 0.05) * 24.0) * 0.6
		return clampf(steel + rush + sin(TAU * (55.0 * t + 3.0 * (1.0 - exp(-t * 30.0)))) * exp(-t * 8.0) * 0.8, -1.0, 1.0))
