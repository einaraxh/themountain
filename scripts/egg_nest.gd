class_name EggNest
extends Node3D
## The small eggs of a place: where they can lie, which places are empty, and what comes out.

signal hatched(at: Vector3, away: Vector3)

## Places on the ground. Medium spiders lay new eggs where one is gone.
var spots: Array[Vector3] = []
## Which cluster each place belongs to. Without it every place is on its own.
var clusters := PackedInt32Array()
var player: Player
## The eggs hatch by themselves, one after the other.
var ripe := false
## Seconds in between.
var ripe_every := 2.6
var _ripe_left := 4.0
var _eggs: Array[SmallEgg] = []


func _init(who: Player, places: Array[Vector3], of := PackedInt32Array()) -> void:
	player = who
	spots = places
	clusters = of
	_eggs.resize(places.size())


func _physics_process(delta: float) -> void:
	if not ripe:
		_ripe_left = ripe_every
		return
	_ripe_left -= delta
	if _ripe_left > 0.0:
		return
	_ripe_left = ripe_every
	var whole := range(spots.size()).filter(func(i: int) -> bool: return not is_empty(i) and _eggs[i].is_whole())
	if not whole.is_empty():
		var egg := _eggs[whole.pick_random()]
		egg.crack(egg.global_position + Vector3.DOWN)


func is_empty(spot: int) -> bool:
	return not is_instance_valid(_eggs[spot]) or _eggs[spot].is_queued_for_deletion()


func count() -> int:
	return range(spots.size()).filter(func(i: int) -> bool: return not is_empty(i)).size()


## Fills up to that many, one cluster after the other, not right beside him.
func fill(number: int) -> void:
	var free := range(spots.size()).filter(func(i: int) -> bool:
		return is_empty(i) and spots[i].distance_to(player.global_position) > 2.5)
	var turns := {}
	for i: int in free:
		turns.get_or_add(clusters[i] if i < clusters.size() else -1 - i, randf())
	free.sort_custom(func(a: int, b: int) -> bool:
		var one: float = turns[clusters[a] if a < clusters.size() else -1 - a]
		var other: float = turns[clusters[b] if b < clusters.size() else -1 - b]
		return one < other or (one == other and a < b))
	for i in mini(number - count(), free.size()):
		lay(free[i])


func lay(spot: int) -> void:
	if not is_empty(spot):
		return
	var egg := SmallEgg.new()
	egg.player = player
	egg.position = spots[spot]
	egg.hatched.connect(hatched.emit)
	add_child(egg)
	_eggs[spot] = egg


func clear() -> void:
	for i in spots.size():
		if not is_empty(i):
			_eggs[i].queue_free()


## The nearest empty place that is at least `away` from him, or -1.
func empty_spot(from: Vector3, him: Vector3, away: float) -> int:
	var best := -1
	for i in spots.size():
		if is_empty(i) and spots[i].distance_to(him) > away \
				and (best < 0 or spots[i].distance_to(from) < spots[best].distance_to(from)):
			best = i
	return best


func crush(at: Vector3, radius: float) -> void:
	for i in spots.size():
		if not is_empty(i) and _eggs[i].is_whole() and _eggs[i].global_position.distance_to(at) < radius + 0.25:
			_eggs[i].crack(at)
