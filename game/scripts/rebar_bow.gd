class_name RebarBow
extends Crossbow
## The crossbow of the duel: heavy, slow, and shooting lengths of rusty rebar (rebar.gd).
## What a bolt does is up to whom it hits, in their `take_bolt()`.


func _init() -> void:
	super()
	shot_range = 24.0
	alone_time = 3.6
	helped_time = 2.6
	reload_time = alone_time
	recoil = 3.0
	air_recoil = 5.0
	air_lift = 1.5
	view_kick = 2.4
	ready_time = 1.2


func _looks() -> Node3D:
	var node := Node3D.new()
	var made := BasinBuilder.new(2).use(BasinPaint.WOOD, Color(0.40, 0.26, 0.17))
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.01, -0.12)), Vector3(0.12, 0.12, 0.98))
	made.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.09, 0.34)), Vector3(0.10, 0.20, 0.28))
	var iron := Color(0.36, 0.33, 0.32)
	made.use(BasinPaint.PALE, iron)
	# Iron bands round the stock, and a rail for the bolt.
	for z: float in [-0.5, -0.22, 0.1]:
		made.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.01, z)), Vector3(0.14, 0.14, 0.045))
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(side * 0.04, 0.06, 0.2), Vector3(side * 0.04, 0.06, -0.62), 0.02, 0.03)
		# The bow is two leaf springs on top of each other.
		made.use(BasinPaint.PALE, iron.darkened(0.1))
		made.beam(Vector3(0, 0.03, -0.55), Vector3(side * 0.34, 0.03, -0.47), 0.09, 0.07)
		made.beam(Vector3(side * 0.34, 0.03, -0.47), Vector3(side * 0.58, 0.03, -0.27), 0.07, 0.05)
		made.beam(Vector3(0, 0.03, -0.49), Vector3(side * 0.28, 0.03, -0.43), 0.08, 0.05)
		made.use(BasinPaint.PALE, Color(0.62, 0.62, 0.64))
		made.beam(Vector3(side * 0.57, 0.04, -0.27), Vector3(0, 0.07, 0.12), 0.026)
		made.use(BasinPaint.PALE, iron)
		# A crank on each side.
		made.beam(Vector3(side * 0.06, -0.02, 0.16), Vector3(side * 0.15, -0.02, 0.16), 0.045)
		made.beam(Vector3(side * 0.15, -0.02, 0.16), Vector3(side * 0.15, 0.10, 0.22), 0.03)
	var part := MeshInstance3D.new()
	part.mesh = made.to_mesh()
	part.material_override = made.material()
	node.add_child(part)
	return node


func _new_bolt() -> MeshInstance3D:
	return Rebar.shape()


## Not one that already hangs on a wall, or sits on his head.
func _enemies_in_range() -> Array[Node3D]:
	return super().filter(func(enemy: Node3D) -> bool:
		return not (enemy is DuelSpider and (enemy as DuelSpider).is_pinned()) and not (enemy is Spiderling and (enemy as Spiderling).is_riding()))


func _shoot() -> void:
	var forward := aim_direction()
	_kick_back(forward)
	var stage := player.get_parent() as Node3D
	var from := muzzle.global_position
	Effects.play(stage, from, Effects.twang(), 0.8, 5.0)
	Effects.play(stage, from, DuelSounds.thud(), 1.5, 0.0)
	Effects.play(stage, from, Effects.whip_heavy(), 1.5, -2.0)
	Effects.dust(stage, from, forward, 0.3, Color(0.7, 0.66, 0.6))
	Rebar.shoot(player, from, target.global_position + Vector3.UP * 0.35 if target else _aimed_at(), target)
	target = null
