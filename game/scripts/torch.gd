extends Node3D
## A torch that stands or hangs where the dwarf put it, and burns until he takes it back.
## The rock gets its light from torch_cave.gd, whoever stands near it from torch_baker.gd.

const Shape := preload("res://scripts/torch_shape.gd")
const SIGHT := Vector2i(64, 32)
## Farther than any torch shines.
const FAR := 40.0

## How far it shines, in metres.
var reach := 14.0
var light_color := Color(1.0, 0.66, 0.34)
var on_wall := false
## What it sees around it: 1 / the distance to the rock, by direction.
var sight: Image

var _flame := Marker3D.new()
## For the looks that are not painted.
var _light := OmniLight3D.new()
var _own := randf() * 100.0

signal taken(torch: Node3D)


## Where one stands or hangs, for a place on the rock.
static func pose(at: Vector3, normal: Vector3) -> Transform3D:
	if normal.y > Player.WALKABLE_Y:
		return Transform3D(Basis.IDENTITY, at)
	var out := Vector3(normal.x, 0, normal.z).normalized()
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at)


## Its parts, for itself and for the outline.
static func build(under: Node3D, wall: bool, look: Material = null) -> Node3D:
	var stick := Node3D.new()
	under.add_child(stick)
	if wall:
		var ring := Vector3(0, 0.06, 0.26)
		Shape.bracket(under, ring, look)
		# Leans out from the rock, through the ring.
		stick.basis = Basis(Vector3.RIGHT, 0.42)
		stick.position = ring - stick.basis.y * 0.22
	else:
		Shape.stones(under, look)
		stick.scale = Vector3(1.0, 1.35, 1.0) # Planted a bit into the ground, and longer.
	Shape.stick(stick, look)
	return stick


func _ready() -> void:
	add_to_group(&"torches")
	add_to_group(&"usable")
	add_to_group(&"moving_lights")
	var stick := build(self, on_wall)
	var fire := Node3D.new()
	stick.add_child(fire)
	fire.scale = Vector3.ONE / stick.scale
	fire.position.y = Shape.LENGTH * (1.0 - 1.0 / stick.scale.y)
	Shape.fire(fire)
	_flame.position.y = Shape.FIRE + 0.08
	stick.add_child(_flame)
	_light.light_color = light_color
	_light.light_energy = 2.6
	_light.omni_range = reach
	var look := Look.running()
	fit_look(look != null and look.is_painted())
	_look_around()
	BasinSounds.hum(self, _flame.position, "fire", -14.0, 2.0, 12.0)


## The same as for the lantern: painted looks have no lights of their own.
func fit_look(painted: bool) -> void:
	if painted and _light.get_parent():
		_flame.remove_child(_light)
	elif not painted and _light.get_parent() == null:
		_flame.add_child(_light)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_light) and _light.get_parent() == null:
		_light.free()


func flame() -> Vector3:
	return _flame.global_position


## A calm fire: the edge of its light moves a little, a few times a second.
func reach_now() -> float:
	var t := floorf(Time.get_ticks_msec() / 110.0) * 0.11 + _own
	return reach * (1.0 + 0.012 * sin(t * 5.1) + 0.010 * sin(t * 8.7 + 1.3))


## Rays to every side, once: the rock never moves.
func _look_around() -> void:
	sight = Image.create_empty(SIGHT.x, SIGHT.y, false, Image.FORMAT_RH)
	var space := get_world_3d().direct_space_state
	var from := flame()
	var ray := PhysicsRayQueryParameters3D.create(from, from, 1)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player:
		ray.exclude = [player.get_rid()]
	for y in SIGHT.y:
		var down := PI * (y + 0.5) / SIGHT.y
		for x in SIGHT.x:
			var turn := TAU * (x + 0.5) / SIGHT.x
			ray.to = from + Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn)) * FAR
			var hit := space.intersect_ray(ray)
			sight.set_pixel(x, y, Color(1.0 / maxf(from.distance_to(hit.position) if hit else FAR, 0.05), 0, 0))


# --- For his hands --------------------------------------------------------------------

func spot() -> Vector3:
	return global_position


func offer(_hands: Hands) -> String:
	return "E: take the torch"


func use(_hands: Hands) -> void:
	taken.emit(self)
	Effects.play(get_parent(), global_position, Effects.swish(), 0.8, -4.0)
	queue_free()
	remove_from_group(&"torches")
	remove_from_group(&"usable")
