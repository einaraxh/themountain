extends Tool
## What he holds when the chosen slot has food in it. A click eats one.

const Food := preload("res://scripts/food.gd")

## Seconds between two bites.
const PAUSE := 0.7
const REST := Vector3(0.42, 0.02, -0.22)

var food := ""
var _model: Node3D
var _wait := 0.0
var _bite := 0.0


func _init() -> void:
	title = "Food"
	position = REST


func hold(what: String) -> void:
	if what == food:
		return
	food = what
	if _model:
		_model.queue_free()
	_model = Food.model(food)
	_model.scale = Vector3.ONE * 1.15
	add_child(_model)


func _physics_process(delta: float) -> void:
	_wait -= delta
	_bite = move_toward(_bite, 0.0, delta / 0.35)
	# Up to his mouth and back.
	position = REST + Vector3(-0.22, 0.34, 0.0) * sin(_bite * PI)
	if not equipped:
		return
	var no := player.why_not_eat(food)
	prompt = no if no else "Click: eat"


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"fire") or _wait > 0.0 or player.hands.are_full():
		return
	if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if player.eat(food):
		_wait = PAUSE
		_bite = 1.0
