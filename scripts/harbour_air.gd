class_name HarbourAir
extends Node
## Colours of the hour: night, first light, morning red, and sunrise. Sky, clouds, rock, fog
## and whoever stands in them all take theirs from here.

const HOURS: Array[Dictionary] = [
	{ # Before dawn: the stars are out.
		"zenith": Color(0.045, 0.065, 0.17), "mid": Color(0.12, 0.17, 0.35), "horizon": Color(0.33, 0.32, 0.51), "haze": Color(0.22, 0.25, 0.44),
		"glow": Color(0.78, 0.46, 0.50), "glow_strength": 0.55, "stars": 1.0,
		"lit": Color(0.56, 0.58, 0.80), "shade": Color(0.17, 0.20, 0.42),
		"sky_light": Color(0.46, 0.51, 0.74), "bounce": Color(0.31, 0.33, 0.58), "dawn_side": Color(0.36, 0.22, 0.31),
		"sun": Color(1.0, 0.55, 0.38), "over": 0.0, "figures": Color(0.52, 0.56, 0.80)},
	{ # First light.
		"zenith": Color(0.10, 0.15, 0.35), "mid": Color(0.34, 0.35, 0.58), "horizon": Color(0.79, 0.56, 0.62), "haze": Color(0.42, 0.41, 0.62),
		"glow": Color(0.98, 0.58, 0.46), "glow_strength": 0.75, "stars": 0.35,
		"lit": Color(0.72, 0.61, 0.79), "shade": Color(0.29, 0.31, 0.55),
		"sky_light": Color(0.55, 0.58, 0.86), "bounce": Color(0.46, 0.41, 0.63), "dawn_side": Color(0.44, 0.27, 0.34),
		"sun": Color(1.0, 0.50, 0.33), "over": 0.35, "figures": Color(0.66, 0.65, 0.86)},
	{ # Red on the peaks.
		"zenith": Color(0.19, 0.27, 0.53), "mid": Color(0.62, 0.53, 0.72), "horizon": Color(0.98, 0.70, 0.60), "haze": Color(0.63, 0.55, 0.71),
		"glow": Color(1.0, 0.68, 0.44), "glow_strength": 0.85, "stars": 0.0,
		"lit": Color(0.95, 0.76, 0.80), "shade": Color(0.42, 0.41, 0.66),
		"sky_light": Color(0.64, 0.65, 0.89), "bounce": Color(0.61, 0.51, 0.68), "dawn_side": Color(0.58, 0.35, 0.34),
		"sun": Color(1.0, 0.57, 0.34), "over": 0.85, "figures": Color(0.79, 0.74, 0.88)},
	{ # Sunrise.
		"zenith": Color(0.28, 0.43, 0.72), "mid": Color(0.74, 0.70, 0.80), "horizon": Color(1.0, 0.84, 0.64), "haze": Color(0.86, 0.75, 0.76),
		"glow": Color(1.0, 0.82, 0.54), "glow_strength": 0.9, "stars": 0.0,
		"lit": Color(1.0, 0.90, 0.84), "shade": Color(0.60, 0.57, 0.77),
		"sky_light": Color(0.70, 0.72, 0.92), "bounce": Color(0.76, 0.66, 0.74), "dawn_side": Color(0.68, 0.48, 0.38),
		"sun": Color(1.0, 0.74, 0.46), "over": 1.0, "figures": Color(1.0, 0.92, 0.86)},
]

## Seven degrees up, in the north.
const SUNWARD := Vector3(0.0, 0.1219, -0.9925)

var land: HarbourLand
var sea: CloudSea
var gate: SeaGate
var barge: CloudBarge
var sky: ShaderMaterial
var far: ShaderMaterial
var environment: Environment
var sun: DirectionalLight3D

## 0 is before dawn, 3 sunrise. Creeps towards `goal`.
var hour := 0.0
var goal := 0.0
## Seconds for one hour to pass.
var pace := 22.0
## Lamps burn north of this line. It moves south through the town.
var lamp_front := 1000.0
var _shown := -1.0
var _shown_open := -1.0
## What the painted light gives figures. Read by the harbour.
var figure_light := Color.WHITE


func _process(delta: float) -> void:
	hour = move_toward(hour, goal, delta / pace)
	var lantern := barge.lantern_at()
	var glowing := Vector4(lantern.x, lantern.y - 0.5, lantern.z, 1.35 * lerpf(1.0, 0.5, hour / 3.0))
	sea.paint_all(&"lantern", glowing)
	land.paint.set_shader_parameter(&"lantern", glowing)
	for paint: ShaderMaterial in [land.paint, land.glow]:
		paint.set_shader_parameter(&"lamp_front", lamp_front)
	land.glow.set_shader_parameter(&"cloud_level", sea.level - 0.5)
	environment.fog_height = sea.level - 0.6
	if hour != _shown or gate.open != _shown_open:
		_shown = hour
		_shown_open = gate.open
		show_hour()


func show_hour() -> void:
	var a := HOURS[mini(int(hour), 2)]
	var b := HOURS[mini(int(hour), 2) + 1]
	var t := smoothstep(0.0, 1.0, hour - mini(int(hour), 2))
	var now := {}
	for key: String in a:
		now[key] = lerp(a[key], b[key], t)
	var up := smoothstep(2.2, 3.0, hour)
	for paint: ShaderMaterial in [sky, far]:
		for key: StringName in [&"zenith", &"mid", &"horizon", &"haze", &"glow", &"glow_strength"]:
			paint.set_shader_parameter(key, now[key])
	sky.set_shader_parameter(&"stars", now.stars)
	sky.set_shader_parameter(&"sun_up", up)
	sky.set_shader_parameter(&"sunward", SUNWARD)
	far.set_shader_parameter(&"rock_light", now.sky_light)
	far.set_shader_parameter(&"sun_light", now.sun)
	far.set_shader_parameter(&"sun_over", now.over)
	far.set_shader_parameter(&"sunward", SUNWARD)
	var through := smoothstep(0.05, 0.75, gate.open) * up
	sea.paint_all(&"lit", now.lit)
	sea.paint_all(&"shade", now.shade)
	sea.paint_all(&"haze", now.haze)
	sea.paint_all(&"sun", now.sun)
	sea.paint_all(&"sun_through", through)
	sea.paint_all(&"sun_open", up)
	sea.paint_all(&"sunward", SUNWARD)
	for key: StringName in [&"sky_light", &"bounce", &"dawn_side"]:
		land.paint.set_shader_parameter(key, now[key])
	land.paint.set_shader_parameter(&"sun_light", now.sun)
	land.paint.set_shader_parameter(&"sun_over", now.over)
	land.paint.set_shader_parameter(&"sun_through", through * 1.1)
	land.glow.set_shader_parameter(&"fog_color", (now.shade as Color).lerp(now.lit, 0.3))
	environment.fog_light_color = (now.shade as Color).lerp(now.lit, 0.45)
	environment.ambient_light_color = now.sky_light
	figure_light = now.figures
	sun.light_color = now.sun
	sun.light_energy = through * 1.1
