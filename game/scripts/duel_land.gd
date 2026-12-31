class_name DuelLand
extends Node3D
## The yard of the duel: flat and open in the middle, one smooth round wall, and ledges that
## he can jump or pull himself up on. All of that is maps/duel_yard.tscn, made with the map
## tools. This adds the trees behind the wall.

## The top of the wall.
const WALL := 8.0
## Where everybody has trodden the grass away.
const EARTH := Color(0.47, 0.41, 0.32)
const NEEDLES := Color(0.20, 0.34, 0.24)

var _rng := RandomNumberGenerator.new()

@onready var map: PlatformMap = $Map


func _ready() -> void:
	_rng.seed = 11
	(map.get_node(^"Worn") as MapPlatform).material = MapPlatform.matte(EARTH, EARTH)
	var wood := FacetBuilder.new(5)
	_trees(wood)
	var trees := Node3D.new()
	trees.name = "Trees"
	add_child(trees)
	wood.commit(trees)


## On top of each group of ledges, where the silk spiders sit.
func perches() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for mark: Node3D in map.get_node(^"Perches").get_children():
		found.append(mark.global_position)
	return found


func _trees(into: FacetBuilder) -> void:
	for i in 15:
		var a := TAU * i / 15.0 + _rng.randf_range(-0.12, 0.12)
		var foot := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(23.0, 27.0) + Vector3.UP * WALL
		var tall := _rng.randf_range(6.0, 9.5)
		into.side_color = NEEDLES
		into.top_color = NEEDLES
		for tier in 3:
			var low := foot + Vector3.UP * tall * tier * 0.27
			var wide := tall * (0.28 - 0.07 * tier)
			for side in 7:
				var b := TAU * side / 7.0
				var c := TAU * (side + 1) / 7.0
				into.tri(low + Vector3(cos(b), 0, sin(b)) * wide, low + Vector3(cos(c), 0, sin(c)) * wide,
						low + Vector3.UP * tall * 0.46, Vector3(cos(b), 0.3, sin(b)))
