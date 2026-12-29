class_name MapGreen
extends Node3D
## The greenery of stage 3: groves of birch, spruce and oak with bushes round them, ferns, flowers
## and tufts. It grows by itself on grass, denser in some places and not at all in others. MapFinish
## makes it, and Greenery on the map's Shape says how much there is.
##
## Trees keep away from edges, walls, climbs, ramps, paths and water, so that no way is blocked and
## every edge can be seen. Their trunks can't be climbed. Nothing else here is in his way.
##
## The plants are those of act 1 (ActOneGreen), each drawn once and shown in many places.

## Metres between places where there can be a tree, and between trees at least.
const TREES_EVERY := 3.0
const APART := 3.4
## How wide groves and clearings are, in metres, and how much of the land is groves.
const GROVE := 30.0
const DENSE := Vector2(0.05, 0.5)
const MOST_TREES := 0.75
## Metres that have to be free round a tree, a bush and what is smaller.
const TREE_CLEAR := 2.6
const BUSH_CLEAR := 1.3
const CLEAR := 0.35
## The ground round it may be this much higher or lower, so far out.
const TREE_LEVEL := Vector2(3.2, 1.2)
const BUSH_LEVEL := Vector2(1.2, 0.5)
const LEVEL := Vector2(0.45, 0.25)
## Metres between places for the small ones, and between bushes in the open.
const SMALL_EVERY := 1.5
const LONE_BUSH := 0.012
## Leaves closer to the camera than this are left out, so that he can be seen among trees.
const SEE_THROUGH := 4.6
const SIZES := {
	"birch": Vector2(0.75, 1.1), "spruce": Vector2(0.75, 1.15), "oak": Vector2(0.7, 0.95), "bush": Vector2(0.55, 1.05),
	"fern": Vector2(0.7, 1.05), "flowers": Vector2(0.9, 1.1), "tuft": Vector2(0.7, 1.3),
}

static var _paint: ShaderMaterial

var _map: PlatformMap
var _form: MapShape
var _all: Array[MapPlatform] = []
## Asked for how far a place on the ground is from what has to stay free, in metres.
var _clear: Callable
var _dice := RandomNumberGenerator.new()
var _groves := FastNoiseLite.new()
## {what: [Transform3D, ...]}, as ActOneGreen wants them.
var _plants := {}
var _trees := PackedVector2Array()


func _init(map: PlatformMap = null, clear := Callable()) -> void:
	_map = map
	_clear = clear


func _ready() -> void:
	_form = _map.shape()
	_all = _map.platforms()
	_dice.seed = _form.chance + 5
	_groves.seed = _form.chance + 11
	_groves.frequency = 1.0 / GROVE
	_groves.fractal_octaves = 2
	var box := Rect2()
	for one in _all:
		if one.solid:
			box = one.bounds() if not box.has_area() else box.merge(one.bounds())
	_each_place(box, TREES_EVERY, _try_tree)
	for tree in _trees:
		_surround(tree)
	_each_place(box, SMALL_EVERY, _try_small)
	ActOneGreen.grow(self, _plants)
	for node in get_children():
		if node is GeometryInstance3D:
			MapFinish._dress(node)
			if not (node.name.begins_with("tuft") or node.name.begins_with("flowers") or node.name.begins_with("fern")):
				node.material_override = paint()


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = MapFinish.paint().duplicate()
		_paint.set_shader_parameter(&"clear_near", SEE_THROUGH)
	return _paint


func _each_place(box: Rect2, every: float, put: Callable) -> void:
	for x in floori(box.size.x / every):
		for z in floori(box.size.y / every):
			put.call(box.position + (Vector2(x, z) + Vector2(_dice.randf(), _dice.randf())) * every)


func _grove_at(p: Vector2) -> float:
	return smoothstep(DENSE.x, DENSE.y, _groves.get_noise_2dv(p) * 1.6)


func _try_tree(p: Vector2) -> void:
	if _dice.randf() > _grove_at(p) * MOST_TREES * _form.greenery:
		return
	for other in _trees:
		if other.distance_to(p) < APART:
			return
	if not _is_free(p, TREE_CLEAR, TREE_LEVEL):
		return
	# Each kind keeps to its own parts, with some others among them.
	var part := _groves.get_noise_2d(p.x * 0.7 + 500.0, p.y * 0.7) + _dice.randf_range(-0.12, 0.12)
	_put("spruce" if part > 0.14 else "oak" if part < -0.3 else "birch", p, 0.0)
	_trees.append(p)


## Bushes and ferns at the foot of a tree.
func _surround(tree: Vector2) -> void:
	for n in _dice.randi_range(0, 2):
		var p := tree + Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(0.9, 2.3)
		if _is_free(p, BUSH_CLEAR, BUSH_LEVEL):
			_put("bush", p)
	for n in _dice.randi_range(1, 3):
		var p := tree + Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(0.8, 2.8)
		if _is_free(p, CLEAR, LEVEL):
			_put("fern", p)


func _try_small(p: Vector2) -> void:
	var many := _form.greenery
	var luck := _dice.randf()
	if luck < LONE_BUSH * many:
		if _is_free(p, BUSH_CLEAR, BUSH_LEVEL):
			_put("bush", p)
		return
	var flowers := smoothstep(0.25, 0.5, _groves.get_noise_2d(p.x * 2.4 - 300.0, p.y * 2.4) * 1.6) * 0.45 * many
	var tufts := (0.04 + 0.22 * smoothstep(0.0, 0.5, _groves.get_noise_2d(p.x * 2.0, p.y * 2.0 + 300.0) * 1.6)) * many
	var ferns := _grove_at(p) * 0.12 * many
	luck = _dice.randf()
	var what := "flowers" if luck < flowers else "tuft" if luck < flowers + tufts else "fern" if luck < flowers + tufts + ferns else ""
	if what and _is_free(p, CLEAR, LEVEL):
		_put(what, p)


func _put(what: String, p: Vector2, deep := 0.04) -> void:
	var sizes: Vector2 = SIZES[what]
	var at := Transform3D(Basis(Vector3.UP, _dice.randf() * TAU).scaled(Vector3.ONE * _dice.randf_range(sizes.x, sizes.y)), Vector3(p.x, _map.ground(p.x, p.y) - deep, p.y))
	_plants.get_or_add(what, []).append(at)


## Whether it is grass, level and free all round a place.
func _is_free(p: Vector2, clear: float, level: Vector2) -> bool:
	var ground := _map.ground(p.x, p.y)
	if ground == -INF:
		return false
	var top: MapPlatform = null
	var highest := -INF
	for one in _all:
		var its := one.height_at(p.x, p.y) if one.solid else -INF
		if its > highest:
			highest = its
			top = one
	if top == null or top.kind != MapPlatform.Kind.GRASS or _clear.call(p, ground - _form.lift(p.x, p.y)) < clear:
		return false
	for n in 8 if clear > CLEAR else 4:
		var by := p + Vector2.from_angle(TAU * n / (8.0 if clear > CLEAR else 4.0)) * level.x
		if absf(_map.ground(by.x, by.y) - ground) > level.y:
			return false
	return true
