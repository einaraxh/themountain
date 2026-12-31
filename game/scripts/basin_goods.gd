class_name BasinGoods
extends RefCounted
## The small things of act 1: what they are called, how many he can carry and what they
## look like, in the world and in the pack.

const SCRAP := "iron scrap"
const PITONS := "pitons"
const PLANKS := "planks"
const BLADE := "saw blade"
const BOLTS := "bolts"

const MOST := {SCRAP: 60, PITONS: 6, PLANKS: 20, BLADE: 1, BOLTS: 20}

const RUST := Color(0.62, 0.36, 0.22)
const STEEL := Color(0.58, 0.60, 0.68)


static func has(title: String) -> bool:
	return MOST.has(title)


static func give(player: Player, title: String, amount: int) -> int:
	return player.pack.store(title, amount, MOST[title])


static func model(title: String) -> Node3D:
	var node := Node3D.new()
	var shape := builder(title)
	var part := MeshInstance3D.new()
	part.mesh = shape.to_mesh()
	part.material_override = shape.material()
	node.add_child(part)
	return node


static func builder(title: String) -> BasinBuilder:
	var made := BasinBuilder.new(4)
	match title:
		SCRAP:
			made.use(BasinPaint.PALE, RUST)
			made.box(Transform3D(Basis.from_euler(Vector3(0.2, 0.4, 0.1)), Vector3(0, 0.06, 0)), Vector3(0.5, 0.07, 0.26))
			made.use(BasinPaint.PALE, STEEL.darkened(0.25))
			made.box(Transform3D(Basis.from_euler(Vector3(-0.3, -0.7, 0.5)), Vector3(0.05, 0.17, 0.05)), Vector3(0.09, 0.42, 0.09))
			made.use(BasinPaint.PALE, RUST.lightened(0.15))
			made.box(Transform3D(Basis.from_euler(Vector3(0.5, 1.2, -0.4)), Vector3(-0.12, 0.16, -0.06)), Vector3(0.3, 0.05, 0.3))
		PITONS:
			made.use(BasinPaint.PALE, RUST.lerp(STEEL, 0.4))
			made.round_beam(Vector3(0, -0.36, 0), Vector3(0, 0.22, 0), 0.02, 0.07, 5)
			made.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.26, 0)), Vector3(0.24, 0.08, 0.24))
			for i in 8:
				var a := TAU * i / 8.0
				made.box(Transform3D(Basis(Vector3.BACK, a), Vector3(0.15 + cos(a) * 0.11, 0.1 + sin(a) * 0.11, 0)), Vector3(0.05, 0.1, 0.05))
		PLANKS:
			for i in 3:
				made.use(BasinPaint.WOOD, BasinBuildings.PLANK.lightened(0.07 * i))
				made.box(Transform3D(Basis(Vector3.UP, 0.12 * (i - 1)), Vector3(0, i * 0.11, 0)), Vector3(0.3, 0.09, 1.3))
		BLADE:
			blade(made, 0.6)
		BOLTS:
			for i in 3:
				var x := (i - 1) * 0.14
				made.use(BasinPaint.WOOD, BasinBuildings.PLANK)
				made.round_beam(Vector3(x, 0, 0.34), Vector3(x, 0, -0.3), 0.03, 0.03, 5)
				made.use(BasinPaint.PALE, STEEL)
				made.round_beam(Vector3(x, 0, -0.28), Vector3(x, 0, -0.5), 0.065, 0.005, 4)
				made.use(BasinPaint.PALE, Color(0.72, 0.2, 0.16))
				made.box(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0.27)), Vector3(0.12, 0.02, 0.14))
	return made


## A round blade with teeth, standing up, facing along X.
static func blade(into: BasinBuilder, radius: float) -> void:
	into.use(BasinPaint.PALE, STEEL, STEEL.lightened(0.15))
	const TEETH := 18
	for i in TEETH:
		var a := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / TEETH)
		var b := Vector3.UP.rotated(Vector3.RIGHT, TAU * (i + 1) / TEETH)
		for x: float in [-0.03, 0.03]:
			into.tri(Vector3(x, 0, 0), a * radius * 0.88 + Vector3.RIGHT * x, b * radius * 0.88 + Vector3.RIGHT * x, Vector3.RIGHT * x)
			into.tri(a * radius * 0.86 + Vector3.RIGHT * x, b * radius * 0.86 + Vector3.RIGHT * x, b * radius * 1.04, Vector3.RIGHT * x)
	into.use(BasinPaint.PALE, RUST)
	into.round_beam(Vector3(-0.07, 0, 0), Vector3(0.07, 0, 0), radius * 0.2, radius * 0.2, 8)
