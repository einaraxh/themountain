class_name WallCrank
extends Winch
## The crank of a WallHoist: W lowers the basket and S raises it.

var hoist: WallHoist


func _ready() -> void:
	add_to_group(&"usable")
	stand.position = Vector3(-0.75, 0, 0)
	add_child(stand)
	var post := FacetBuilder.new(3)
	WallBasket._color(post, HighBasinLand.TIMBER)
	post.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Vector3(0.34, 1.0, 0.34))
	WallBasket._show(post, self)
	_drum.position = Vector3(-0.24, 0.95, 0)
	add_child(_drum)
	var wheel := FacetBuilder.new(4)
	WallBasket._color(wheel, Color(0.82, 0.24, 0.16))
	for i in 3:
		wheel.box(Transform3D(Basis(Vector3.RIGHT, PI * i / 3.0), Vector3.ZERO), Vector3(0.1, 1.0, 0.1))
	WallBasket._show(wheel, _drum)
	var body := StaticBody3D.new()
	body.collision_layer = Cargo.SOLID
	body.add_to_group(&"no_climb")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(0.34, 1.4, 0.34)
	shape.position.y = 0.7
	body.add_child(shape)
	add_child(body)


func turn(way: float, delta: float) -> bool:
	if hoist.lever and (way > 0.0 or hoist.is_open()):
		return false
	var before := hoist.basket.share
	hoist.basket.set_share(before - way * WallHoist.SPEED * delta / hoist.basket.length())
	if hoist.basket.share != before:
		turned += delta * 5.0
		_drum.rotation.x -= way * delta * 5.0
	return false


func offer(hands: Hands) -> String:
	if hands.are_full():
		return ""
	if hoist.lever and hoist.is_open():
		return "The brake is open. The crank cannot hold it"
	if hoist.lever and hoist.basket.is_high():
		return "The crank only winds up. The brake lets it down"
	return "E: turn the crank"


func use(hands: Hands) -> void:
	if not hoist.is_open() and not (hoist.lever and hoist.basket.is_high()):
		hands.take_crank(self)


func spot() -> Vector3:
	return global_position + Vector3.UP * 0.6
