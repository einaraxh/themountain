class_name Choppable
extends Node3D
## Something that comes apart under the axe: a key log, a web, a tree. The axe marks it
## like an enemy.

signal chopped
signal cut(from: Vector3)

@export var full_health := 15
@export var chips := Color(0.72, 0.56, 0.36)
@export var soft := false

var health := 0
var extra_height := 0.0
## The part that shivers when it is hit.
var shaky: Node3D


func _ready() -> void:
	health = full_health
	add_to_group(&"choppable")


func take_hit(from: Vector3, damage: int, _knockback: float, _swing := 0.0, _kind := 0) -> void:
	if health <= 0:
		return
	health -= damage
	var stage := get_tree().current_scene as Node3D
	var at := global_position + Vector3.UP * 0.4
	Effects.burst(stage, at, from - global_position, 12, 3.4, 0.07, chips, 0.8)
	Effects.play(stage, at, Effects.swish() if soft else Effects.crack(), 0.7 if soft else 1.1, 0.0)
	if shaky:
		var home := shaky.position
		var shiver := create_tween()
		shiver.tween_property(shaky, "position", home + (global_position - from).normalized() * 0.07, 0.04)
		shiver.tween_property(shaky, "position", home, 0.12)
	chopped.emit()
	if health <= 0:
		remove_from_group(&"choppable")
		remove_from_group(&"enemies")
		_come_apart(from)
		cut.emit(from)


func _come_apart(_from: Vector3) -> void:
	pass
