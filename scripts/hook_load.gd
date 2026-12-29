class_name HookLoad
extends Cargo
## A load of the second class: the broken cog, or the boulder. Both hands are full with it. He walks
## with it over his head, or holds on to it under the crane. It never rolls or falls over by itself.

const RADIUS := 1.5
## Half its height.
const TALL := {false: 0.35, true: 1.5}

var boulder := false
## The cog only: whether the new tooth is in.
var mended := false
## Nobody can take it: it is rolling, falling, on its way up, or built in.
var stuck := false
## Where it lies: "" or what the quarry has said, such as "lift" or "burrow".
var place := ""
var quarry: Node3D
var home := Vector3.ZERO
## While it rolls or falls.
var motion: Tween

var _gap: MeshInstance3D
var _shape := CollisionShape3D.new()


static func new_load(is_boulder: bool, of: Node3D, at: Vector3) -> HookLoad:
	var one := HookLoad.new()
	one.boulder = is_boulder
	one.quarry = of
	one.home = at
	one.position = at
	return one


func _ready() -> void:
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if boulder:
		var ball := MeshInstance3D.new()
		ball.mesh = lump(7, Vector3.ONE * RADIUS * 1.75)
		ball.material_override = MapPlatform.matte(Color(0.55, 0.5, 0.46), Color(0.46, 0.42, 0.39))
		ball.set_meta(&"no_look", true)
		add_child(ball)
		_shape.shape = SphereShape3D.new()
		(_shape.shape as SphereShape3D).radius = RADIUS
	else:
		HookWorks.cog(self, RADIUS, 0.5, Color(0.72, 0.5, 0.29), 11)
		_gap = HookWorks.box(self, Vector3(RADIUS, 0, 0), Vector3(0.55, 0.5, 0.42), Color(0.95, 0.78, 0.45))
		_gap.hide()
		_shape.shape = CylinderShape3D.new()
		(_shape.shape as CylinderShape3D).radius = RADIUS
		(_shape.shape as CylinderShape3D).height = 0.7
	add_child(_shape)
	add_to_group(&"usable")
	be_solid(true)


func _integrate_forces(_state: PhysicsDirectBodyState3D) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass


func be_solid(value: bool) -> void:
	collision_layer = SOLID if value else 0
	collision_mask = 0


func tall() -> float:
	return TALL[boulder]


func title() -> String:
	return "boulder" if boulder else "cog"


func mend(value := true) -> void:
	mended = value
	_gap.visible = value


## Back where it was at the start.
func go_home() -> void:
	if motion:
		motion.kill()
	reparent(quarry)
	global_transform = Transform3D(Basis.IDENTITY, home)
	place = ""
	stuck = false
	be_solid(true)
	if not boulder:
		mend(false)


func offer(hands: Hands) -> String:
	if stuck or hands.are_full():
		return ""
	if not boulder and not mended:
		return "E: fit the new tooth"
	return "E: lift the %s" % title()


func use(hands: Hands) -> void:
	if not boulder and not mended:
		mend()
		Effects.play(quarry, global_position, Effects.clang(), 1.3, 4.0)
		hands.player.notice.emit("The cog is whole again")
	else:
		quarry.took(self)
		hands.pick_up(self)


## A new movement of its own. The one before it is over.
func moving() -> Tween:
	if motion:
		motion.kill()
	motion = create_tween()
	return motion


func settle_in(holder: Node3D, _at: Vector3, _lying := false) -> void:
	be_solid(false)
	reparent(holder)
	moving().tween_property(self, "transform", Transform3D(Basis.IDENTITY, Vector3.UP * (1.05 + tall())), 0.2)


func has_room(_at: Vector3, _upright: bool) -> bool:
	return true


## Put down by hand, on level ground close to him where there is room.
func break_loose(_stage: Node3D, _at: Vector3, _speed: Vector3) -> void:
	var player: Player = quarry.player
	var ahead := -player.visual.global_basis.z
	var feet := player.global_position + Vector3.DOWN * Player.HALF_HEIGHT
	var found := feet + ahead * 0.4
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
		var hit := under(player.global_position + ahead.rotated(Vector3.UP, turn) * (RADIUS + 0.55) + Vector3.UP, 3.0)
		if hit and absf(hit.position.y - feet.y) < 0.6 and hit.normal.y > 0.9 and fits(hit.position + Vector3.UP * (tall() + 0.08)):
			found = hit.position
			break
	if motion:
		motion.kill()
	reparent(quarry)
	lie_at(found)
	quarry.landed(self)


func lie_at(ground: Vector3) -> void:
	global_transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * tall())
	be_solid(true)


func under(from: Vector3, deep: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * deep, 1 | SOLID, [get_rid(), quarry.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray)


## Whether it would touch anything with its middle here.
func fits(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape.shape
	query.transform.origin = at
	query.collision_mask = 1 | SOLID
	query.exclude = [get_rid(), quarry.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## The side of it that he stands at.
func spot() -> Vector3:
	return global_position.move_toward(Vector3(quarry.player.global_position.x, global_position.y, quarry.player.global_position.z), RADIUS * 0.7)
