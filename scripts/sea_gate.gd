class_name SeaGate
extends Node3D
## Two bronze doors, nearly eighty metres from top to bottom, with a bar for each horn across them.
## A thin line of morning shows between them from the start.

const HALF := HarbourLand.GATE_HALF
const TOP := 38.0
const BOTTOM := -40.0
const BARS: Array[float] = [17.0, -5.0, -17.5]
## Seconds from shut to open.
const OPENING := 17.0

@export var land: HarbourLand

## 0 is shut and 1 open.
var open := 0.0
var opening := false
var bodies: Array[RID] = []
var _doors: Array[Node3D] = []
var _bars: Array[Node3D] = []
var _drawn: Array[float] = [0.0, 0.0, 0.0]
var _wanted: Array[bool] = [false, false, false]
var _line := MeshInstance3D.new()
var _light := StandardMaterial3D.new()
var _glare := 0.0


func _ready() -> void:
	position.z = HarbourLand.GATE_Z
	for side: float in [-1.0, 1.0]:
		_doors.append(_door(side))
	for i in 3:
		_bars.append(_bar(i))
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.albedo_color = Color(1.0, 0.72, 0.45)
	_light.disable_fog = true
	var quad := BoxMesh.new()
	quad.size = Vector3(0.34, TOP - BOTTOM, 0.05)
	_line.mesh = quad
	_line.position = Vector3(0, (TOP + BOTTOM) / 2.0, -0.4)
	_line.material_override = _light
	_line.set_meta(&"no_look", true)
	add_child(_line)


func _door(side: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.position = Vector3(side * HALF, 0, 0)
	add_child(hinge)
	var s := PaintedBuilder.new(50)
	s.side_color = HarbourLand.BRONZE
	s.top_color = HarbourLand.VERDIGRIS
	s.texture_metres = 3.5
	var x := -side * HALF / 2.0
	var wide := HALF - 0.12
	s.box(Transform3D(Basis.IDENTITY, Vector3(x, (TOP + BOTTOM) / 2.0, 0)), Vector3(wide, TOP - BOTTOM, 1.2))
	# Raised work: a frame, and panels with a knot of squares in each.
	for k in 7:
		var y := BOTTOM + 5.0 + k * 11.4
		s.side_color = HarbourLand.VERDIGRIS
		s.box(Transform3D(Basis.IDENTITY, Vector3(x, y - 5.0, 0.75)), Vector3(wide, 0.7, 0.5))
		s.side_color = HarbourLand.BRONZE.lightened(0.1)
		for ring in 3:
			var r := 4.9 - ring * 1.55
			var turn := Basis(Vector3.BACK, PI / 4.0 if ring % 2 else 0.0)
			var here := Transform3D(turn, Vector3(x, y, 0.7 + ring * 0.08))
			r *= 0.76 if ring % 2 else 1.0
			for a: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				s.box(here * Transform3D(Basis.IDENTITY, Vector3(a.x * r, a.y * r, 0)), Vector3(0.5 if a.x != 0.0 else r * 2.0 + 0.5, 0.5 if a.y != 0.0 else r * 2.0 + 0.5, 0.4))
	s.side_color = HarbourLand.VERDIGRIS
	for edge: float in [-1.0, 1.0]:
		s.box(Transform3D(Basis.IDENTITY, Vector3(x + edge * (wide / 2.0 - 0.4), (TOP + BOTTOM) / 2.0, 0.75)), Vector3(0.8, TOP - BOTTOM, 0.5))
	s.finish(hinge, land.paint)
	bodies.append((hinge.get_node("Body") as StaticBody3D).get_rid())
	return hinge


func _bar(i: int) -> Node3D:
	var bar := Node3D.new()
	bar.position = Vector3(0, BARS[i], 2.4)
	add_child(bar)
	var s := PaintedBuilder.new(60 + i)
	s.side_color = Color(0.33, 0.34, 0.40)
	s.top_color = HarbourLand.SNOW
	s.texture_metres = 3.5
	s.box(Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(26.5, 3.2, 1.7))
	s.side_color = HarbourLand.BRONZE
	for x: float in [-10.5, -5.5, 5.5, 10.5]:
		s.box(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), Vector3(1.0, 3.7, 2.1))
	# As many studs as the horn's number.
	for k in i + 1:
		s.box(Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3((k - i / 2.0) * 3.0, 0, 1.0)), Vector3(1.7, 1.7, 0.7))
	s.finish(bar, land.paint)
	bodies.append((bar.get_node("Body") as StaticBody3D).get_rid())
	return bar


func draw_bar(i: int, away: bool) -> void:
	if _wanted[i] == away:
		return
	_wanted[i] = away
	HarbourSounds.play(get_parent(), to_global(_bars[i].position), "bar", 1.0 - i * 0.1, 4.0, 90.0)


func start_opening() -> void:
	opening = true
	HarbourSounds.play(get_parent(), global_position, "gate", 1.0, 6.0, 120.0)


func _physics_process(delta: float) -> void:
	for i in 3:
		_drawn[i] = move_toward(_drawn[i], 1.0 if _wanted[i] else 0.0, delta / 5.5)
		# Into its slot in the west, or the east for the middle one.
		var t := smoothstep(0.0, 1.0, _drawn[i])
		_bars[i].position.x = t * 28.0 * (1.0 if i == 1 else -1.0)
		_bars[i].position.y = BARS[i] + sin(_drawn[i] * 60.0) * 0.03 * sin(_drawn[i] * PI)
	if opening and open < 1.0:
		open = minf(open + delta / OPENING, 1.0)
	var swing := smoothstep(0.0, 1.0, open) * deg_to_rad(96.0)
	_doors[0].rotation.y = swing
	_doors[1].rotation.y = -swing
	_line.visible = open < 0.03
	_glare = lerpf(_glare, float(_wanted.count(true)), 1.0 - exp(-0.7 * delta))
	_light.albedo_color = Color(0.62, 0.36, 0.34).lerp(Color(1.0, 0.82, 0.56), _glare / 3.0)
	_line.scale.x = 0.5 + _glare * 0.5
