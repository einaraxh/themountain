class_name WallHoist
extends Node3D
## A basket and the crank that winds it. The crank stands at the upper or the lower end.
## With a brake it can only wind up: to let the basket down somebody has to hold the lever.

const SPEED := 2.6

var basket := WallBasket.new()
var crank := WallCrank.new()
## Only with a brake: the place for the boy.
var lever: LoadSeat

var _arm: Node3D


func build(low: Vector3, high: Vector3, crank_at: Vector3, rag: Color, start := 0.0) -> void:
	add_child(basket)
	basket.build(low, high, rag, start)
	crank.hoist = self
	crank.position = crank_at
	add_child(crank)


func add_brake(at: Vector3) -> void:
	var made := FacetBuilder.new(9)
	WallBasket._color(made, HighBasinLand.TIMBER)
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0.55)), Vector3(0.3, 0.7, 0.3))
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.0)), Vector3(0.7, 0.08, 0.7))
	lever = LoadSeat.new()
	lever.takes = LoadSeat.Takes.BOY
	lever.place = "on the brake lever"
	lever.position = at
	add_child(lever)
	WallBasket._show(made, lever)
	_arm = Node3D.new()
	_arm.position = Vector3(0, 0.55, 0.55)
	lever.add_child(_arm)
	var bar := FacetBuilder.new(10)
	WallBasket._color(bar, Color(0.82, 0.24, 0.16))
	bar.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, -0.45)), Vector3(0.12, 0.12, 1.1))
	WallBasket._show(bar, _arm)


func is_open() -> bool:
	return lever != null and lever.is_taken()


func _physics_process(delta: float) -> void:
	if lever == null:
		return
	_arm.rotation.x = lerpf(_arm.rotation.x, -0.25 if is_open() else 0.6, 1.0 - exp(-8.0 * delta))
	if is_open() and not basket.is_low():
		basket.set_share(basket.share - SPEED * 1.4 * delta / basket.length())
