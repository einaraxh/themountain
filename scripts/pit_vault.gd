extends Node3D
## The hidden chamber of the quarry. A hatch in the floor of the pit has a lid that only the crane can
## lift. Below lies what the clan left when they nailed the water shut: a carved wall that tells why,
## and the balm they put in their beards against the fire.
##
## The chamber itself stands inside the bluff, far from the hatch, where nobody sees it from outside.
## He goes in and out behind a black picture, as by every ladder of the game.

const Works := preload("res://scripts/quarry_works.gd")
const Lid := preload("res://scripts/pit_lid.gd")

const HATCH := Vector3(7.9, 0, 5.2)
const RIM := 0.34
## Its inside: width, height and length.
const ROOM := Vector3(10.0, 4.6, 12.0)
const WARM := Color(1.0, 0.62, 0.28)

## The middle of the chamber's floor.
@export var place := Vector3(-40, 6, 30)

var quarry: Node3D
var lid: HookLoad
var has_balm := false

var _room := StaticBody3D.new()
var _jar := Node3D.new()
var _lamps: Array[OmniLight3D] = []
var _time := 0.0


func _ready() -> void:
	_build_hatch()
	_build_room()


func _process(delta: float) -> void:
	_time += delta
	for i in _lamps.size():
		_lamps[i].light_energy = 3.2 + 0.35 * sin(_time * (5.1 + i)) + 0.2 * sin(_time * (12.7 + 2.0 * i))


func is_open() -> bool:
	return quarry.pit_crane.held == lid or Vector2(lid.global_position.x - HATCH.x, lid.global_position.z - HATCH.z).length() > 1.6


func _build_hatch() -> void:
	var hole := HookWorks.drum(self, HATCH + Vector3.UP * 0.05, 1.3, 0.1, Color(0.04, 0.04, 0.05), 12)
	hole.set_meta(&"no_look", true)
	Works.built(self, Transform3D(Basis.IDENTITY, HATCH), func(works: ConceptWorks) -> void:
		works.b.paint(ConceptWorks.STONE, ConceptWorks.STONE_TOP)
		for i in 9:
			works.b.box(Transform3D(Basis(Vector3.UP, TAU * i / 9.0), Basis(Vector3.UP, TAU * i / 9.0) * Vector3(0, RIM / 2.0 - 0.1, 1.55)), Vector3(1.08, RIM + 0.2, 0.62))
		works.b.paint(ConceptWorks.TIMBER)
		for x: float in [-0.35, 0.35]:
			works.b.timber(Vector3(x, 0.0, -1.0), Vector3(x, 0.32, -1.15), 0.12)
		, true)
	lid = Lid.new()
	lid.quarry = quarry
	lid.home = HATCH + Vector3.UP * (RIM + Lid.THIN + 0.01)
	lid.position = lid.home
	quarry.add_child.call_deferred(lid)
	quarry.loads.append(lid)
	Handle.make(self, HATCH + Vector3.UP * 0.6, func(_hands: Hands) -> String: return "E: climb down the hatch" if is_open() else "Too heavy. It takes the crane", _go.bind(true))


func _go(hands: Hands, down: bool) -> void:
	var to := Transform3D(Basis(Vector3.UP, 0.0), place + Vector3(0, 1.0, ROOM.z / 2.0 - 2.4)) if down else Transform3D(Basis.IDENTITY, HATCH + Vector3(1.2, 1.1, 2.4))
	hands.empty()
	Effects.play(quarry, quarry.player.global_position, Effects.bonk(), 0.7, 0.0)
	quarry._put_back(func() -> void:
		quarry.player.place(to)
		quarry.player.visual.rotation.y = 0.0
		quarry.rig.snap_behind()
		if down and not has_balm:
			quarry.hud.say("The clan was here", 3.0))


# --- The chamber --------------------------------------------------------------------------------------

func _build_room() -> void:
	_room.position = place
	_room.add_to_group(&"no_climb")
	add_child(_room)
	var b := TileBuilder.new(12)
	var glow := ConceptBuilder.new(12)
	var works := ConceptWorks.new(b, glow)
	b.wobble = 0.05
	var half := ROOM / 2.0
	for side: float in [-1.0, 1.0]:
		b.use(TilePaint.DARK_ROCK, Color(1.25, 1.2, 1.15))
		b.box(Transform3D(Basis.IDENTITY, Vector3(side * (half.x + 0.5), half.y, 0)), Vector3(1.0, ROOM.y + 2.0, ROOM.z + 2.0))
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, half.y, side * (half.z + 0.5))), Vector3(ROOM.x, ROOM.y + 2.0, 1.0))
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, ROOM.y + 0.5, 0)), Vector3(ROOM.x, 1.0, ROOM.z))
	# A floor of slabs, and pillars that carry beams of stone.
	b.paint(ConceptWorks.STONE.darkened(0.25))
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)), Vector3(ROOM.x, 1.0, ROOM.z))
	for i in 5:
		for j in 6:
			b.paint(ConceptWorks.STONE.darkened([0.0, 0.06, 0.12][(i * 2 + j * 5) % 3]))
			b.box(Transform3D(Basis.IDENTITY, Vector3((i - 2) * 2.0, -0.1, (j - 2.5) * 2.0)), Vector3(1.94, 0.2 + 0.02 * ((i + j) % 2), 1.94))
	b.paint(ConceptWorks.STONE, ConceptWorks.STONE_TOP)
	for z: float in [-3.4, 2.2]:
		for side: float in [-1.0, 1.0]:
			works.pillar(Vector3(side * 4.4, 0, z), 0.95, 1.1, 3.8, -side * 0.25)
		works.lintel(Vector3(0, 4.15, z), 9.6, 0.8, 1.1)
	_carve(b, half)
	# Barrels, a bench, tools and stone that never got up.
	var barrel := func(foot: Vector3) -> void:
		b.frame = Transform3D(Basis(Vector3.UP, foot.x * 3.0), foot)
		b.paint(ConceptWorks.TIMBER)
		b.turned([Vector2(0, 0.0), Vector2(0, 0.42), Vector2(0.55, 0.54), Vector2(1.1, 0.42), Vector2(1.1, 0.0)] as Array[Vector2], 10)
		b.paint(ConceptWorks.IRON)
		for y: float in [0.22, 0.88]:
			b.turned([Vector2(y - 0.05, 0.4), Vector2(y - 0.05, 0.52), Vector2(y + 0.05, 0.52), Vector2(y + 0.05, 0.4)] as Array[Vector2], 10)
		b.frame = Transform3D.IDENTITY
	for foot: Vector3 in [Vector3(-3.9, 0, 0.2), Vector3(-4.0, 0, -1.1), Vector3(-2.9, 0, -0.5), Vector3(3.9, 0, 4.6)]:
		barrel.call(foot)
	b.frame = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(3.8, 0, -0.6))
	works.workbench()
	b.frame = Transform3D.IDENTITY
	b.paint(ConceptWorks.STONE, ConceptWorks.STONE_TOP)
	for one: Array in [[Vector3(-3.6, 0.45, 4.4), Vector3(1.6, 0.9, 1.2)], [Vector3(-3.7, 1.25, 4.5), Vector3(1.1, 0.7, 0.9)]]:
		b.box(Transform3D(Basis(Vector3.UP, 0.12 * one[0].y), one[0]), one[1])
	# The way out.
	b.paint(ConceptWorks.TIMBER)
	for x: float in [-0.4, 0.4]:
		b.timber(Vector3(x, 0, half.z - 0.9), Vector3(x, ROOM.y, half.z - 0.35), 0.14)
	for i in 9:
		b.timber(Vector3(-0.4, 0.4 + i * 0.48, half.z - 0.85 + i * 0.056), Vector3(0.4, 0.4 + i * 0.48, half.z - 0.85 + i * 0.056), 0.1)
	# The altar with the jar.
	b.paint(ConceptWorks.STONE, ConceptWorks.STONE_TOP)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.4, -4.3)), Vector3(1.5, 0.8, 0.9))
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.88, -4.3)), Vector3(1.9, 0.18, 1.2))
	for lamp: Vector3 in [Vector3(-2.7, 3.7, -3.4), Vector3(2.7, 3.7, -3.4), Vector3(0, 3.7, 2.2)]:
		works.lantern(lamp)
		var light := OmniLight3D.new()
		light.position = lamp + Vector3(0, -0.6, 0.0)
		light.light_color = WARM
		light.omni_range = 9.0
		light.omni_attenuation = 1.2
		light.light_specular = 0.0
		_room.add_child(light)
		_lamps.append(light)
	b.fill(_room)
	_room.add_child(TileKit._lamps(glow))
	_jar.position = Vector3(0, 0.97, -4.3)
	_room.add_child(_jar)
	var jar := Works.builder(ConceptWorks.TIMBER, 3)
	jar.use(TilePaint.BONE, Color(0.95, 0.62, 0.4))
	jar.turned([Vector2(0, 0.0), Vector2(0, 0.16), Vector2(0.2, 0.27), Vector2(0.4, 0.17), Vector2(0.46, 0.21), Vector2(0.5, 0.0)] as Array[Vector2], 9)
	jar.paint(ConceptWorks.ROPE)
	jar.turned([Vector2(0.36, 0.1), Vector2(0.36, 0.2), Vector2(0.42, 0.2), Vector2(0.42, 0.1)] as Array[Vector2], 9)
	Works.show(_jar, jar)
	Handle.make(_room, Vector3(0, 1.0, -3.9), _offer_balm, _take_balm)
	Handle.make(_room, Vector3(0, 0.9, half.z - 1.3), func(_hands: Hands) -> String: return "E: climb up", _go.bind(false))
	# The shade of a closed room, once rays can find its walls.
	for i in 3:
		await get_tree().physics_frame
	b.shade(get_world_3d().direct_space_state)


func _offer_balm(_hands: Hands) -> String:
	return "E: rub the balm into his beard" if not has_balm else "E: look at the carving"


func _take_balm(_hands: Hands) -> void:
	if has_balm:
		quarry.hud.title("They dug too deep, and it was warm", "So they shut the water in, and let the pit drown it", 6.0)
		return
	has_balm = true
	_jar.hide()
	quarry.snake.damage *= 0.5
	Effects.play(quarry, _jar.global_position, Effects.click(), 0.6, 4.0)
	Effects.burst(quarry, _jar.global_position + Vector3.UP * 0.4, Vector3.UP, 14, 2.5, 0.05, Color(1.0, 0.8, 0.5), 0.6)
	quarry.hud.title("Beard balm of the quarrymen", "Fire does him half the harm", 5.0)


## The story on the end wall, in raised stone: the pit, the snake in it with embers for a belly, the
## clan round the edge, and the two wheels in chains.
func _carve(b: TileBuilder, half: Vector3) -> void:
	var wall := -half.z
	b.paint(ConceptWorks.STONE.darkened(0.3))
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.35, wall + 0.05)), Vector3(8.0, 3.3, 0.14))
	b.paint(ConceptWorks.STONE_TOP)
	var last := Vector3.INF
	for i in 27:
		var t := i / 26.0
		var spot := Vector3(-2.6 + 5.0 * t, 1.55 + 0.42 * sin(t * TAU * 1.75) + 0.9 * t * t, wall + 0.17)
		if last != Vector3.INF:
			b.paint(ConceptWorks.STONE_TOP)
			b.bar(last, spot, PackedVector2Array([Vector2(-0.17, -0.17), Vector2(0.17, -0.17), Vector2(0.17, 0.17), Vector2(-0.17, 0.17)]))
			if i % 2:
				b.paint(ConceptWorks.RED)
				b.box(Transform3D(Basis.IDENTITY, spot + Vector3(0, 0, 0.18)), Vector3(0.12, 0.12, 0.06))
		last = spot
	b.paint(ConceptWorks.STONE_TOP)
	b.box(Transform3D(Basis(Vector3.BACK, -0.2), last + Vector3(0.3, 0, 0)), Vector3(0.75, 0.42, 0.3))
	b.paint(ConceptWorks.RED)
	b.box(Transform3D(Basis.IDENTITY, last + Vector3(0.35, 0.06, 0.16)), Vector3(0.14, 0.1, 0.06))
	for side: float in [-1.0, 1.0]:
		# A wheel, its chain, and three of the clan with hammers.
		b.paint(ConceptWorks.STONE_TOP)
		b.wheel(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(side * 3.2, 2.75, wall + 0.17)), 0.52, 0.12, 0.1, 10, 3)
		b.paint(ConceptWorks.IRON)
		for i in 5:
			b.box(Transform3D(Basis(Vector3.BACK, 0.5 * (i % 2)), Vector3(side * (2.55 - i * 0.2), 3.1 + i * 0.13, wall + 0.17)), Vector3(0.18, 0.08, 0.1))
		for i in 3:
			var foot := Vector3(side * (0.55 + i * 0.6), 3.12 + 0.02 * i, wall + 0.17)
			b.paint(ConceptWorks.STONE_TOP)
			b.box(Transform3D(Basis.IDENTITY, foot + Vector3(0, 0.16, 0)), Vector3(0.26, 0.32, 0.12))
			b.box(Transform3D(Basis.IDENTITY, foot + Vector3(0, 0.41, 0)), Vector3(0.18, 0.17, 0.12))
			b.bar(foot + Vector3(side * 0.12, 0.2, 0), foot + Vector3(side * 0.32, 0.55, 0), PackedVector2Array([Vector2(-0.03, -0.05), Vector2(0.03, -0.05), Vector2(0.03, 0.05), Vector2(-0.03, 0.05)]))
