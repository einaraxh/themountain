extends HookLoad
## The water wheel of the line lift, or the boulder. Down in the quarry only the crane can lift them.
## Up on the bluff he carries the wheel himself.

const Works := preload("res://scripts/quarry_works.gd")
const WIDE := 1.75
const THICK := 0.45


## Lying down. Its axle is Y.
static func wheel(parent: Node3D) -> void:
	Works.wheel(parent, WIDE, THICK * 2.0, Color(0, 0, 0, 0), 10)


func _ready() -> void:
	super()
	if boulder:
		var b := Works.builder(Color(0.5, 0.5, 0.5), 5)
		b.use(TilePaint.STONE, Color(1.05, 1.0, 0.95))
		b.stone(Vector3.ZERO, Vector3.ONE * RADIUS * 1.06, 16)
		(get_child(0) as MeshInstance3D).queue_free()
		Works.show(self, b)
		return
	for part in get_children():
		if part is MeshInstance3D and part != _gap:
			part.queue_free()
	wheel(self)
	(_shape.shape as CylinderShape3D).radius = WIDE - 0.1
	(_shape.shape as CylinderShape3D).height = THICK * 2.0


func tall() -> float:
	return super() if boulder else THICK


func title() -> String:
	return "boulder" if boulder else "wheel"


func offer(hands: Hands) -> String:
	if stuck or hands.are_full():
		return ""
	return "E: lift the wheel" if _is_up() else "Too heavy. It takes the crane"


func use(hands: Hands) -> void:
	if _is_up():
		quarry.took(self)
		hands.pick_up(self)


func _is_up() -> bool:
	return not boulder and global_position.y > 35.0


## The tooth is left out in this version, so it has nothing to be mended with.
func mend(_value := true) -> void:
	mended = false
	_gap.hide()
