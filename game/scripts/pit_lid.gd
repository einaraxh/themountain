extends "res://scripts/pit_load.gd"
## The lid of the hatch in the floor of the quarry: stone in an iron band. Only the crane lifts it.

const THIN := 0.28


func _ready() -> void:
	super()
	for part in get_children():
		if part is MeshInstance3D and part != _gap:
			part.queue_free()
	var b := Works.builder(Color(0.5, 0.5, 0.5), 8)
	b.paint(ConceptWorks.STONE, ConceptWorks.STONE_TOP)
	b.turned([Vector2(-THIN, 1.42), Vector2(THIN - 0.08, 1.42), Vector2(THIN, 1.3), Vector2(THIN, 0.0)] as Array[Vector2], 12)
	b.paint(ConceptWorks.IRON)
	b.wheel(Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO), 1.5, THIN * 1.5, 0.12, 12, 0)
	for turn: float in [0.0, PI / 2.0]:
		b.box(Transform3D(Basis(Vector3.UP, turn), Vector3.UP * (THIN + 0.02 + turn * 0.02)), Vector3(2.7, 0.1, 0.3))
	b.paint(ConceptWorks.RUST)
	b.wheel(Transform3D(Basis.IDENTITY, Vector3.UP * (THIN + 0.36)), 0.36, 0.1, 0.1, 8, 0)
	Works.show(self, b)
	(_shape.shape as CylinderShape3D).radius = 1.45
	(_shape.shape as CylinderShape3D).height = THIN * 2.0


func tall() -> float:
	return THIN


func title() -> String:
	return "lid"


func _is_up() -> bool:
	return false
