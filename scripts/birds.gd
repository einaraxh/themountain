extends Node3D
## A few crows circling over the ravine. Only for show.

@export var count := 6
@export var circle := 17.0

var _birds: Array[Node3D] = []


func _ready() -> void:
	var black := CargoLift._plain(Color(0.10, 0.11, 0.16))
	for i in count:
		var bird := Node3D.new()
		add_child(bird)
		CargoLift._part(bird, Vector3.ZERO, Vector3(0.16, 0.14, 0.7), black)
		for side: float in [-1.0, 1.0]:
			var wing := Node3D.new()
			bird.add_child(wing)
			CargoLift._part(wing, Vector3(side * 0.5, 0, 0), Vector3(0.95, 0.04, 0.34), black)
		_birds.append(bird)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for i in count:
		var angle := now * (0.32 + 0.03 * i) + i * 2.4
		var wide := circle + 5.0 * sin(i * 1.9)
		var bird := _birds[i]
		bird.position = Vector3(cos(angle) * wide * 1.5, sin(now * 0.4 + i) * 2.0 + i * 1.3, sin(angle) * wide)
		bird.rotation = Vector3(0, -angle, 0.35)
		# Flaps in bursts and glides in between.
		var flap := sin(now * 11.0 + i) * smoothstep(-0.2, 0.4, sin(now * 0.7 + i * 2.0))
		bird.get_child(1).rotation.z = -0.15 - flap * 0.6
		bird.get_child(2).rotation.z = 0.15 + flap * 0.6
