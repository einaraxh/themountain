class_name WallPlayer
extends Player
## The dwarf on the wall climb. The cog is too heavy to climb with, and a fall without rope
## ends on the ledge he fell from.

const FALL := 9.0


func _physics_process(delta: float) -> void:
	# Going down along a rope is no fall.
	fall_limit = FALL if state == State.AIR and harness == null else 200.0
	super(delta)


func _latch_on(wish: Vector3) -> bool:
	if back_load and not latch_target().is_empty():
		notice.emit("The cog is too heavy to climb with")
		return false
	return super(wish)


func _may_climb() -> bool:
	return back_load == null and super()


func _caught_by_rope() -> void:
	if back_load:
		respawn()
	else:
		super()
