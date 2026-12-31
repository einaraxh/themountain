class_name HarbourHorn
extends Node3D
## One of the three great horns. The wind through the mountain blows it: all it takes is an
## open valve at its foot. While it sounds the clouds stand lower, and one bar is drawn
## from the gate. The second has lost its tongue, and something is stuck in the third.

enum Trouble { NONE, NO_TONGUE, BLOCKED }

## From the valve to the bell, in this node's own space.
@export var path: Array[Vector3] = []
@export var foot := 0.5
@export var bell := 2.0
@export var trouble := Trouble.NONE
@export var number := 0
## Where he stands to work it.
@export var lever_at := Vector3.ZERO

signal changed
signal boy_wanted(horn: HarbourHorn)

var sounding := false
## For the rings in the clouds: seconds it has sounded, and how strongly.
var time := 0.0
var strength := 0.0
var land: HarbourLand
## No more pulling, once the gate is open.
var locked := false
var _handle := Node3D.new()
var _voice := AudioStreamPlayer3D.new()
var _mist := 0.0
var _busy := false


func _ready() -> void:
	add_to_group(&"usable")
	_build()
	_voice.stream = HarbourSounds.loop("horn_%d" % (number + 1))
	_voice.unit_size = 60.0
	_voice.max_db = 0.0
	_voice.max_distance = 600.0
	_voice.volume_db = -60.0
	_voice.bus = HarbourSounds.bus(&"Music")
	_voice.position = path[-1]
	add_child(_voice)


func mouth() -> Vector3:
	return to_global(path[-1])


## The way out of the bell.
func outward() -> Vector3:
	return (global_basis * (path[-1] - path[-2])).normalized()


func _build() -> void:
	var tube := PaintedBuilder.new(30 + number)
	tube.kind = TexturePaint.ROCK
	tube.side_color = HarbourLand.BRONZE
	tube.top_color = HarbourLand.VERDIGRIS
	const SIDES := 9
	var points := _smooth()
	var before := PackedVector3Array()
	for i in points.size():
		var t := float(i) / (points.size() - 1)
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.FORWARD).normalized()
		var up := side.cross(way)
		var r := lerpf(foot, bell * 0.52, pow(t, 1.4)) + bell * 0.48 * pow(t, 9.0)
		# Bands round it, where the pieces were joined.
		if i % 4 == 2:
			r *= 1.12
		tube.side_color = HarbourLand.BRONZE if i % 4 != 3 else HarbourLand.VERDIGRIS
		var ring := PackedVector3Array()
		for k in SIDES:
			var angle := TAU * k / SIDES
			ring.append(points[i] + (side * cos(angle) + up * sin(angle)) * r)
		if i > 0:
			for k in SIDES:
				var j := (k + 1) % SIDES
				tube.quad(before[k], before[j], ring[j], ring[k], (ring[k] + ring[j]) / 2.0 - points[i])
		before = ring
	# Dark inside.
	tube.side_color = Color(0.10, 0.10, 0.13)
	tube.top_color = Color(0.10, 0.10, 0.13)
	var deep := points[-1].lerp(points[-3], 0.8)
	for k in SIDES:
		tube.tri(before[k], before[(k + 1) % SIDES], deep, -(before[k] - points[-1]) + (points[-1] - points[-2]))
	tube.top_color = HarbourLand.SNOW
	tube.side_color = HarbourLand.STONE_LIGHT
	RavineLand.block(tube, Transform3D(Basis.IDENTITY, path[0] + Vector3.DOWN * 0.6), Vector2.ONE * foot * 4.4, Vector2.ONE * foot * 3.4, 0.9)
	# A cradle of stone under the long ones.
	if path.size() > 3:
		var at := points[points.size() / 2]
		RavineLand.block(tube, Transform3D(Basis.IDENTITY, Vector3(at.x, path[0].y - 0.5, at.z)), Vector2.ONE * (foot * 3.0 + 1.0), Vector2.ONE * (foot * 2.0 + 0.6), at.y - path[0].y - foot * 0.4)
	var tubing := Node3D.new()
	tubing.name = "Tube"
	tubing.add_to_group(&"no_climb")
	add_child(tubing)
	tube.finish(tubing, land.paint)

	var iron := CargoLift._plain(Drawbridge.IRON)
	var bronze := CargoLift._plain(HarbourLand.BRONZE.lightened(0.15))
	var post := Node3D.new()
	post.position = lever_at
	add_child(post)
	CargoLift._part(post, Vector3(0, 0.45, 0), Vector3(0.5, 0.9, 0.5), CargoLift._plain(HarbourLand.STONE))
	CargoLift._part(post, Vector3(0, 0.93, 0), Vector3(0.6, 0.1, 0.6), bronze)
	_handle.position.y = 0.95
	post.add_child(_handle)
	CargoLift._part(_handle, Vector3(0, 0.5, 0), Vector3(0.09, 1.0, 0.09), iron)
	CargoLift._part(_handle, Vector3(0, 1.0, 0), Vector3(0.24, 0.24, 0.24), CargoLift._plain(Color(0.78, 0.22, 0.14)))
	_handle.rotation.x = 0.55
	var body := StaticBody3D.new()
	body.collision_layer = Cargo.SOLID
	body.add_to_group(&"no_climb")
	post.add_child(body)
	CargoLift._solid(body, Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.5))


func _smooth() -> Array[Vector3]:
	var line: Array[Vector3] = []
	for i in path.size() - 1:
		for k in 5:
			line.append(path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)], k / 5.0))
	line.append(path[-1])
	return line


func _process(delta: float) -> void:
	_handle.rotation.x = lerp_angle(_handle.rotation.x, -0.55 if sounding else 0.55, 1.0 - exp(-9.0 * delta))
	strength = move_toward(strength, 1.0 if sounding else 0.0, delta / (1.6 if sounding else 2.5))
	if strength > 0.0:
		time += delta
	elif time > 0.0:
		time = 0.0
		_voice.stop()
	_voice.volume_db = linear_to_db(maxf(strength * strength, 0.001)) - 5.0
	_mist -= delta
	if sounding and _mist < 0.0:
		_mist = 0.45
		_breathe()


## Rings of mist from the bell.
func _breathe() -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = bell * 0.62
	torus.outer_radius = bell * 0.86
	torus.rings = 14
	torus.ring_segments = 5
	ring.mesh = torus
	var air := RopeMesh.material(Color(0.86, 0.86, 0.98, 0.26), true)
	ring.material_override = air
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(ring)
	var way := (path[-1] - path[-2]).normalized()
	ring.position = path[-1]
	ring.basis = Basis(Quaternion(Vector3.UP, way))
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "position", path[-1] + way * (9.0 + bell * 4.0), 2.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(ring, "scale", Vector3(2.6, 1.6, 2.6), 2.6)
	tween.tween_property(air, "albedo_color:a", 0.0, 2.6)
	tween.chain().tween_callback(ring.queue_free)


func toggle() -> void:
	if trouble != Trouble.NONE or locked:
		return
	sounding = not sounding
	HarbourSounds.play(get_parent(), to_global(lever_at), "valve", 1.0 if sounding else 0.85, -2.0)
	if sounding:
		time = 0.0
		_voice.play()
		_mist = 0.8
	changed.emit()


func mend() -> void:
	trouble = Trouble.NONE
	_busy = false


# --- For Hands --------------------------------------------------------------------

func offer(hands: Hands) -> String:
	if locked or _busy:
		return ""
	match trouble:
		Trouble.NO_TONGUE:
			if hands.cargo and hands.cargo.kind == Cargo.Kind.TONGUE:
				return "E: fit the tongue"
			return "" if hands.cargo else "The wind goes straight through. Its tongue is gone."
		Trouble.BLOCKED:
			return "" if hands.cargo else "E: send the boy in" if hands.player.son.state == Son.State.CARRIED else "E: call the boy"
	return "" if hands.cargo else "E: close the valve" if sounding else "E: open the valve"


func use(hands: Hands) -> void:
	match trouble:
		Trouble.NO_TONGUE:
			if hands.cargo and hands.cargo.kind == Cargo.Kind.TONGUE:
				hands.give().queue_free()
				mend()
				HarbourSounds.play(get_parent(), to_global(lever_at), "anvil", 0.8)
				hands.player.jolted.emit(0.2)
		Trouble.BLOCKED:
			_busy = true
			boy_wanted.emit(self)
		_:
			toggle()


func spot() -> Vector3:
	return to_global(lever_at + Vector3.UP * 0.6)
