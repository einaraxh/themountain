class_name Furnace
extends Node3D
## Takes iron ore, by hand or straight from the cart at the end of the track.

@export var cart: Cart

signal fed

var _said_stone := false


func _ready() -> void:
	add_to_group(&"usable")
	var rock := FacetBuilder.new(9)
	rock.side_color = Color(0.36, 0.38, 0.47)
	rock.top_color = Color(0.45, 0.46, 0.54)
	rock.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), Vector3(4.2, 0.7, 3.2))
	for x: float in [-1.25, 1.25]:
		rock.box(Transform3D(Basis.IDENTITY, Vector3(x, 1.5, 0)), Vector3(1.0, 2.2, 2.6))
	rock.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.5, -0.6)), Vector3(1.8, 2.2, 1.4))
	rock.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.9, 0)), Vector3(3.5, 0.8, 2.6))
	rock.box(Transform3D(Basis.IDENTITY, Vector3(0, 3.7, -0.2)), Vector3(2.4, 1.0, 1.9))
	rock.box(Transform3D(Basis.IDENTITY, Vector3(0, 5.2, -0.3)), Vector3(1.4, 2.4, 1.3))
	rock.commit(self, 1)
	add_to_group(&"no_climb")
	_smoke()


func _smoke() -> void:
	var smoke := CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radial_segments = 6
	puff.rings = 3
	smoke.mesh = puff
	smoke.material_override = RopeMesh.material(Color(0.80, 0.83, 0.90, 0.35), true)
	smoke.amount = 14
	smoke.lifetime = 5.0
	smoke.direction = Vector3.UP
	smoke.spread = 8.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.6
	smoke.gravity = Vector3(0.35, 0.1, 0.1)
	var grow := Curve.new()
	grow.max_value = 2.0
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(0.7, 1.7))
	grow.add_point(Vector2(1, 0.0))
	smoke.scale_amount_curve = grow
	smoke.position = Vector3(0, 6.5, -0.3)
	add_child(smoke)


func mouth() -> Vector3:
	return to_global(Vector3(0, 1.4, 0.6))


func _physics_process(_delta: float) -> void:
	if cart.falling or cart.cargo.is_empty() or cart.at > Cart.HALF + 0.5 or absf(cart.speed) > 0.6:
		return
	var ore := cart.unload(Cargo.Kind.IRON)
	for i in ore.size():
		_swallow(ore[i], 0.2 * i)
	if ore.is_empty() and not _said_stone:
		_said_stone = true
		cart.track.land.said.emit("Stone does not melt. Take it out from the side of the cart.")


func _swallow(thing: Cargo, wait: float) -> void:
	var stage := get_parent() as Node3D
	thing.reparent(stage)
	var from := thing.global_position
	var fly := thing.create_tween()
	fly.tween_interval(maxf(wait, 0.01))
	fly.tween_method(func(t: float) -> void:
		thing.global_position = from.lerp(mouth(), t) + Vector3.UP * sin(t * PI) * 1.2, 0.0, 1.0, 0.45)
	fly.tween_callback(func() -> void:
		Effects.burst(stage, mouth(), global_basis.z + Vector3.UP, 16, 6.0, 0.05, Color(1.0, 0.6, 0.2), 0.7)
		Effects.play(stage, mouth(), Effects.boom(), 1.5, -6.0)
		thing.queue_free()
		fed.emit())


func offer(hands: Hands) -> String:
	if hands.cargo == null:
		return ""
	return "E: into the furnace" if hands.cargo.kind == Cargo.Kind.IRON else ""


func use(hands: Hands) -> void:
	var thing := hands.give()
	thing.settle_in(get_parent(), thing.global_position)
	_swallow(thing, 0.2)


func spot() -> Vector3:
	return to_global(Vector3(0, 0.7, 1.7))
