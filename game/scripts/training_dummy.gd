extends CharacterBody3D
## An indestructible target that recoils when hit.

@export_range(0.5, 2.0) var size_multiplier := 1.0

var extra_height := 0.0
var _reaction: Tween

@onready var _model: Node3D = $Model


func _enter_tree() -> void:
	var hit_shape: CollisionShape3D = $HitShape
	var capsule := hit_shape.shape.duplicate() as CapsuleShape3D
	capsule.height *= size_multiplier
	capsule.radius *= size_multiplier
	hit_shape.shape = capsule
	hit_shape.position.y = capsule.height * 0.5
	$Model.scale = Vector3.ONE * size_multiplier
	$ContactShadow.size = 1.5 * size_multiplier
	extra_height = 1.62 * size_multiplier - 1.25


func _physics_process(delta: float) -> void:
	velocity = Vector3.UP * velocity.y + get_gravity() * delta
	move_and_slide()


func take_hit(_from: Vector3, damage: int, _knockback: float, _swing := 0.0, _kind := Splatter.Kind.CHOP) -> void:
	if damage <= 0:
		return
	if _reaction:
		_reaction.kill()
	_model.rotation.x = -0.16
	_reaction = create_tween()
	_reaction.tween_property(_model, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
