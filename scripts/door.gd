class_name Door
extends Area3D
## Walk into it to go to another scene.

@export_file("*.tscn") var scene := ""
## Name of the marker under "Arrivals" in that scene.
@export var marker := &""


func _ready() -> void:
	body_entered.connect(func(body: Node3D) -> void:
		if body is Player:
			(owner as Segment).travel(scene, marker))
