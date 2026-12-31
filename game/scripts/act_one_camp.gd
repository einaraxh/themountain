class_name ActOneCamp
extends Camp
## The same, in the look of the showroom.


func _build() -> void:
	add_child(TileKit.piece(func(w: ConceptWorks) -> void:
		w.glow = ConceptBuilder.new(1) # The flames are the camp's own, and come later.
		w.campfire()
		w.glow = ConceptBuilder.new(1)
		w.b.paint(ConceptWorks.HIDE)
		w.b.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.9, 0.05, -0.5)), Vector3(0.95, 0.14, 1.9))
		w.b.paint(ConceptWorks.HIDE.lightened(0.15))
		w.b.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(2.15, 0.17, -1.3)), Vector3(0.7, 0.18, 0.35)), Node3D.new()))
