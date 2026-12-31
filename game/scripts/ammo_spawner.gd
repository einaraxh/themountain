class_name AmmoSpawner
extends Node3D
## Puts ammo at the markers under it, a few at a time. When one is taken, another
## appears a little later at some other marker.

## How many lie around at once.
@export var at_once := 4
@export var respawn_seconds := 8.0
@export var shells := 4
@export var powder := 2

var _next_kind := AmmoPickup.Kind.SHELLS
var _last_spot: Node3D


func _ready() -> void:
	for i in at_once:
		_place()


func _place() -> void:
	var free: Array[Node3D] = []
	for spot: Node3D in get_children():
		if spot is Marker3D and spot.get_child_count() == 0 and spot != _last_spot:
			free.append(spot)
	if free.is_empty():
		return
	var spot: Node3D = free.pick_random()
	var pickup := AmmoPickup.new()
	pickup.kind = _next_kind
	pickup.amount = shells if _next_kind == AmmoPickup.Kind.SHELLS else powder
	_next_kind = AmmoPickup.Kind.POWDER if _next_kind == AmmoPickup.Kind.SHELLS else AmmoPickup.Kind.SHELLS
	pickup.taken.connect(_on_taken.bind(spot, pickup.kind))
	spot.add_child(pickup)


func _on_taken(spot: Node3D, kind: AmmoPickup.Kind) -> void:
	_last_spot = spot
	await get_tree().create_timer(respawn_seconds, false).timeout
	if is_inside_tree():
		_next_kind = kind # As many of each sort as before.
		_place()
