extends "res://scripts/shore.gd"
## The round quarry, a concept of its shape: everything stands where it belongs, as after the water
## has gone, and nothing works. Only the plant follows him with its head, and G draws the line from
## its mouth to the dwarf. T puts him down at the next place, since the way round is broken now.

## Metres from the middle, height, and degrees from east by south. The crane stands in the north.
const BOOM_HEIGHT := 46.0
const WATER := 11.6
const SNOUT := 2.4
const DYNAMITE := 63.0

const WOOD := Color(0.45, 0.32, 0.2)
const IRON := Color(0.33, 0.33, 0.36)
const ROCK := Color(0.42, 0.40, 0.38)
const BLUE := Color(0.25, 0.45, 0.8)
const RED := Color(0.78, 0.24, 0.18)
const GREEN := Color(0.33, 0.47, 0.22)
const SEEN := Color(1.0, 0.12, 0.08)
const HIDDEN := Color(0.75, 0.78, 0.8)

## Where T goes: angle, metres from the middle, height, name.
var stops := [
	[90.0, 33.0, 12.0, "The way in"],
	[199.4, 18.0, 12.0, "Lower ledge, west: here he boards the crane"],
	[170.0, 21.5, 20.0, "Upper ledge, west"],
	[41.5, 18.0, 20.0, "The elevator, risen to the upper ledge"],
	[15.0, 18.0, 12.0, "Lower ledge, east, by the freight lift"],
	[262.0, 23.0, 36.0, "The rim, by the crane"],
	[312.0, 26.0, 36.0, "Foot of the boulder's cliff"],
	[55.0, 11.0, 0.7, "The bottom of the pit"],
]

## How tall the plant is, up to the middle of its head.
var neck := 13.6
var crane := Vector3(0, 36, -27)
var hook := at(199.4, 18.0, BOOM_HEIGHT)
var line_lift := at(327.0, 34.0, 36.0)
var line_shown := true
## Whether nothing stands between the plant and the dwarf.
var in_sight := false

var _stop := 0
var _head := Node3D.new()
var _line: MeshInstance3D
var _end: MeshInstance3D
var _stem: StaticBody3D
var _paint := StandardMaterial3D.new()


static func at(angle: float, out: float, height: float) -> Vector3:
	return Vector3(cos(deg_to_rad(angle)) * out, height, sin(deg_to_rad(angle)) * out)


## Turned so that its Z points out from the middle.
static func _turned(angle: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(90.0 - angle))


func _ready() -> void:
	super()
	_build_plant()
	_build_crane()
	_build_water()
	_build_decks()
	_build_loads()
	_build_line_lift()
	_build_guides()
	hud.say("G: the plant's line of sight     T: next place     Tab: see it from outside", 7.0)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.physical_keycode == KEY_G:
			line_shown = not line_shown
			return
		if key.physical_keycode == KEY_T and not _outside:
			_stop = (_stop + 1) % stops.size()
			go_to(_stop)
			return
	super(event)


func go_to(stop: int) -> void:
	var to: Array = stops[stop]
	var place := at(to[0], to[1], to[2] + 1.0)
	# Looking at the plant.
	var turn := atan2(place.x, place.z)
	player.place(Transform3D(Basis(Vector3.UP, turn), place))
	player.visual.rotation.y = turn
	rig.snap_behind()
	hud.say(to[3], 3.0)


func _physics_process(delta: float) -> void:
	super(delta)
	_look_at_him()


## The line ends where it meets rock, or at his chest.
func _look_at_him() -> void:
	var goal := player.global_position
	var way := (goal - _head.global_position).normalized()
	if absf(way.y) < 0.98:
		_head.basis = Basis.looking_at(way)
	var mouth := _head.global_position + way * SNOUT
	var ray := PhysicsRayQueryParameters3D.create(mouth, goal, 1, [player.get_rid(), _stem.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	in_sight = hit.is_empty()
	_line.visible = line_shown
	_end.visible = line_shown
	var end: Vector3 = goal if in_sight else hit.position
	_paint.albedo_color = SEEN if in_sight else HIDDEN
	HookWorks.stretch(_line, mouth, end, 0.09)
	_end.position = end


func _build_plant() -> void:
	_stem = HookWorks.block(self, Vector3(0, neck / 2.0, 0), Vector3(0.7, neck, 0.7), GREEN.darkened(0.2))
	HookWorks.drum(self, Vector3(0, 0.15, 0), 3.0, 0.3, Color(0.22, 0.17, 0.13), 10)
	for i in 7:
		var turn := Basis(Vector3.UP, TAU * i / 7.0)
		var leaf := HookWorks.box(self, turn * Vector3(0, 1.3, 2.0), Vector3(0.9, 0.18, 4.0), GREEN.darkened(0.15 * (i % 2)))
		leaf.basis = turn * Basis(Vector3.RIGHT, -0.5)
	_head.position = Vector3(0, neck, 0)
	add_child(_head)
	HookWorks.box(_head, Vector3.ZERO, Vector3(2.3, 2.1, 2.5), Color(0.62, 0.24, 0.42))
	HookWorks.box(_head, Vector3(0, 0, -1.8), Vector3(0.9, 0.9, 1.2), Color(0.85, 0.75, 0.35))
	_line = HookWorks.box(self, Vector3.ZERO, Vector3.ONE, SEEN)
	_end = HookWorks.box(self, Vector3.ZERO, Vector3.ONE * 0.35, SEEN)
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line.material_override = _paint
	_end.material_override = _paint


## Its boom is as long as from the mast to the plant, so its hook goes from the one lower ledge, over
## the plant, to the other.
func _build_crane() -> void:
	var top := Vector3(crane.x, BOOM_HEIGHT, crane.z)
	HookWorks.block(self, crane + Vector3(0, 0.4, 0), Vector3(5, 0.8, 5), ROCK)
	HookWorks.block(self, crane + Vector3(0, 5.5, 0), Vector3(1.1, 11, 1.1), WOOD)
	HookWorks.beam(self, top - (hook - top) * 0.25, hook, 0.7, WOOD)
	HookWorks.beam(self, crane + Vector3.UP * 13.0, top.lerp(hook, 0.75), 0.15, IRON)
	HookWorks.beam(self, crane + Vector3.UP * 13.0, top - (hook - top) * 0.25, 0.15, IRON)
	HookWorks.beam(self, crane + Vector3.UP * 9.0, crane + Vector3.UP * 13.2, 0.5, WOOD)
	HookWorks.box(self, top - (hook - top) * 0.22 + Vector3.DOWN * 1.2, Vector3(2.2, 2.2, 2.2), ROCK)
	HookWorks.beam(self, hook, hook + Vector3.DOWN * (BOOM_HEIGHT - 17.6), 0.12, IRON)
	HookWorks.box(self, Vector3(hook.x, 17.4, hook.z), Vector3(0.8, 0.5, 0.8), Color(0.85, 0.65, 0.2))
	# Gnorp's seat, with levers.
	HookWorks.block(self, crane + Vector3(2.6, 0.5, 3.0), Vector3(1.2, 1.0, 1.2), WOOD)
	for x: float in [2.2, 3.0]:
		HookWorks.beam(self, crane + Vector3(x, 1.0, 4.0), crane + Vector3(x, 1.9, 4.3), 0.12, IRON)


## The fall, the funnel turned to blue, and the two wheels.
func _build_water() -> void:
	var funnel := at(243.0, 17.8, 27.0)
	HookWorks.box(self, at(243.0, 28.0, 36.1), Vector3(3.0, 0.15, 16.5), Color(0.35, 0.58, 0.72)).basis = _turned(243.0)
	HookWorks.fall(self, at(243.0, 19.6, 36.1), funnel + Vector3.UP * 0.6, 2.6)
	HookWorks.beam(self, at(243.0, 21.0, 26.0), funnel + Vector3.DOWN * 0.6, 0.6, WOOD)
	HookWorks.box(self, funnel, Vector3(3.2, 1.2, 2.4), WOOD).basis = _turned(243.0)
	for side: Array in [[257.0, BLUE], [228.0, RED]]:
		var wheel := Node3D.new()
		wheel.transform = Transform3D(_turned(side[0]) * Basis(Vector3.RIGHT, PI / 2.0), at(side[0], 18.6, 20.5))
		add_child(wheel)
		HookWorks.cog(wheel, 2.6, 1.0, side[1])
	var blue := at(257.0, 18.2, 23.2)
	HookWorks.beam(self, funnel, at(254.0, 17.9, 25.2), 0.8, BLUE)
	HookWorks.fall(self, at(254.0, 17.9, 25.2), blue, 1.6)
	HookWorks.beam(self, at(257.0, 19.6, 20.5), at(257.0, 19.6, 36.4), 0.3, BLUE)
	HookWorks.beam(self, at(257.0, 19.6, 36.4), crane + Vector3(-1.5, 0.6, 1.5), 0.3, BLUE)
	# Behind the crane and the cliff to the freight lift.
	var shaft := [at(228.0, 19.6, 20.5), at(228.0, 19.6, 37.6), at(236.0, 33.0, 37.6), at(270.0, 34.0, 37.6), at(306.0, 33.0, 37.6), at(334.0, 20.5, 41.5)]
	for i in range(1, shaft.size()):
		HookWorks.beam(self, shaft[i - 1], shaft[i], 0.3, RED)


## The buoy has gone down and the elevator up, with one cable between them. And the freight lift.
func _build_decks() -> void:
	var buoy := at(138.5, 18.0, 4.0)
	var lift := at(41.5, 18.0, 20.0)
	for one: Array in [[buoy, 138.5, Color(0.8, 0.5, 0.2)], [lift, 41.5, WOOD]]:
		var deck := HookWorks.deck(self, one[0], Vector2(4.2, 3.6), one[2])
		deck.basis = _turned(one[1])
		var wheel := at(one[1], 18.0, 30.0)
		HookWorks.beam(self, wheel, at(one[1], 24.5, 30.0), 0.5, WOOD)
		HookWorks.beam(self, one[0], wheel, 0.12, IRON)
	for x: float in [-1.2, 1.2]:
		HookWorks.drum(self, buoy + _turned(138.5) * Vector3(x, -1.0, 0), 0.7, 0.9, Color(0.8, 0.5, 0.2), 8)
	HookWorks.beam(self, at(138.5, 18.0, 30.0), at(41.5, 18.0, 30.0), 0.12, IRON)
	var side := _turned(340.6)
	var freight := HookWorks.deck(self, at(340.6, 17.6, 12.0), Vector2(4.2, 4.2), RED)
	freight.basis = side
	for x: float in [-2.3, 2.3]:
		HookWorks.beam(self, at(340.6, 19.4, 5.0) + side.x * x, at(340.6, 19.4, 42.0) + side.x * x, 0.35, IRON)
	HookWorks.beam(self, at(340.6, 19.4, 41.5) - side.x * 2.6, at(340.6, 19.4, 41.5) + side.x * 2.6, 0.5, RED)
	HookWorks.beam(self, at(340.6, 17.6, 12.0), at(340.6, 17.6, 41.5), 0.12, IRON)
	HookWorks.beam(self, at(340.6, 17.6, 41.5), at(340.6, 19.4, 41.5), 0.3, IRON)
	# The flanges that the bolt goes through.
	var axle := Node3D.new()
	axle.transform = Transform3D(side * Basis(Vector3.FORWARD, PI / 2.0), at(340.6, 19.4, 41.5) + side.x * 2.6)
	add_child(axle)
	HookWorks.cog(axle, 1.3, 0.3, RED)


## The boulder up on its cliff, the cracked foot of the cliff, the dynamite, and the broken cog.
func _build_loads() -> void:
	var boulder := StaticBody3D.new()
	boulder.position = at(295.0, 22.6, 49.7)
	boulder.add_to_group(&"no_climb")
	var round_shape := CollisionShape3D.new()
	round_shape.shape = SphereShape3D.new()
	(round_shape.shape as SphereShape3D).radius = 1.8
	boulder.add_child(round_shape)
	var ball := SphereMesh.new()
	ball.radius = 1.9
	ball.height = 3.8
	ball.radial_segments = 8
	ball.rings = 4
	HookWorks._put(boulder, ball, Vector3.ZERO, ROCK.lightened(0.15))
	add_child(boulder)
	# Where it lies in the crane's reach afterwards: low rocks that stop it.
	for angle: float in [-1.0, 18.0]:
		HookWorks.block(self, at(angle, 6.6, 0.4), Vector3(1.6, 1.4, 1.6), ROCK)
	var hole := at(308.4, 24.8, 37.4)
	for i in 5:
		HookWorks.beam(self, hole, hole + _turned(308.4) * Vector3(-0.1, [1.6, 2.8, -1.0, 2.2, 0.4][i], [-2.6, 0.6, 2.4, 2.4, -3.2][i]), 0.22, Color(0.12, 0.1, 0.1))
	HookWorks.box(self, hole, Vector3(0.9, 0.9, 0.9), RED)
	HookWorks.block(self, at(DYNAMITE, 22.0, 20.4), Vector3(1.6, 0.8, 1.1), WOOD).basis = _turned(DYNAMITE)
	for x: float in [-0.35, 0.0, 0.35]:
		HookWorks.drum(self, at(DYNAMITE, 22.0, 21.4) + _turned(DYNAMITE).x * x, 0.17, 1.2, RED, 8)
	var cog := Node3D.new()
	cog.position = crane + Basis(Vector3.UP, deg_to_rad(-19.5)) * Vector3(0, 0, 27.0)
	cog.position.y = 0.9
	cog.rotation.x = 0.12
	add_child(cog)
	HookWorks.cog(cog, 1.4, 0.5, Color(0.6, 0.42, 0.25), 11)


func _build_line_lift() -> void:
	var foot := line_lift
	HookWorks.block(self, foot + Vector3(0, 0.4, 0), Vector3(6, 0.8, 4), ROCK)
	for x: float in [-2.6, 2.6]:
		HookWorks.block(self, foot + Vector3(x, 3.5, 0), Vector3(0.7, 7, 0.7), WOOD)
	HookWorks.box(self, foot + Vector3(0, 7.2, 0), Vector3(7, 0.7, 1.0), WOOD)
	HookWorks.beam(self, foot + Vector3(0, 7.8, 0), foot + Vector3(0, 34, -40), 0.2, IRON)


## Seen from outside, with the names (L): the way the boulder falls, the way the hook goes, and how
## high the water stands when the pit is full.
func _build_guides() -> void:
	var fall := [at(295.0, 22.6, 49.7), at(295.0, 18.2, 47.0), at(295.0, 17.0, 5.2), at(318.0, 12.0, 2.8), at(350.5, 9.1, 2.0)]
	for i in range(1, fall.size()):
		_dots(fall[i - 1], fall[i], Color(1.0, 0.75, 0.2))
	var last := Vector3.INF
	for k in 27:
		var spot := crane + Basis(Vector3.UP, deg_to_rad(-39.0 + 3.0 * k)) * Vector3(0, 0, 27.0)
		spot.y = 14.0
		if last != Vector3.INF:
			_dots(last, spot, Color(0.4, 0.75, 1.0))
		last = spot
	for k in 72:
		_dot(at(k * 5.0, 15.6, WATER), Color(0.25, 0.55, 0.95))


func _dots(from: Vector3, to: Vector3, color: Color) -> void:
	var many := maxi(roundi(from.distance_to(to) / 1.4), 1)
	for i in many:
		_dot(from.lerp(to, (i + 0.5) / many), color)


func _dot(spot: Vector3, color: Color) -> void:
	var dot := HookWorks.box(_names, spot, Vector3.ONE * 0.32, color)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.material_override = paint
