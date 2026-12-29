@tool
class_name CaveRoom
extends Node3D
## A room, for a CaveMap, in three sections. The middle has upright walls, like a cylinder, and is where
## he walks, jumps and climbs. The roof closes over it. The bottom is either covered with a flat floor,
## at the low end of the middle, or cut open into a pit that goes on down into the dark.
##
## Move and turn it like anything else. This node is the centre of the middle section. Let several
## overlap for one irregular hall: they melt together. Where a floor ends at a pit, put a CaveBrink under
## the room that has the floor.

## FLOOR gets a flat floor, that tunnels, drops and overlapping rooms join. PIT has no bottom to speak
## of. BULGE only makes another room larger, and shares its floor.
enum Kind { FLOOR, PIT, BULGE }

@export var kind := Kind.FLOOR
## Full width and depth in metres, seen from above.
@export var size := Vector2(30, 30)
## Height of the upright part of the walls.
@export var middle := 12.0
## Height of the roof above that.
@export var roof := 7.0
## How far the bottom curves down below the middle.
@export var base := 4.0
## How far a pit goes straight down below the middle.
@export var abyss := 45.0

@export_group("Irregular (stage 2)")
## How far its outline strays from an even oval, in metres: mostly inwards, and half as far outwards.
## Beside drops, ledges and brinks it keeps to the oval.
@export_range(0.0, 10.0, 0.1) var uneven := 0.0
## How far the rock bulges in and out, as in a CaveTunnel but in larger pieces. It stays smooth
## beside climbs and ledges.
@export_range(0.0, 3.0, 0.05) var roughness := 0.0
## Niches in the walls: how many all the way round.
@export_range(0, 12) var niches := 0
## Loose rocks along the walls, where it has a floor. 1 is a fair amount.
@export_range(0.0, 3.0, 0.1) var rubble := 0.0
## Another number is another room of the same size.
@export var chance := 1

## Places on the map where the walls have to be where the oval says, told by the map.
var exact := PackedVector3Array()

## Metres inside its own outline where the floors of tunnels meet its floor.
const DOOR := 0.5


## Where the middle section begins: the level of the floor.
func low() -> float:
	return position.y - middle / 2.0


func high() -> float:
	return position.y + middle / 2.0


func half() -> Vector2:
	return (size / 2.0).max(Vector2.ONE)


func _turn() -> Basis:
	return Basis(Vector3.UP, rotation.y)


## Whether a place on the map is inside it, as seen from above.
func covers(p: Vector3) -> bool:
	var q := (p - position) * _turn()
	return (Vector2(q.x, q.z) / (_wide() * _share(q) - Vector2.ONE * DOOR)).length() < 1.0 and p.y > low() - base and p.y < high() + roof


func hollow() -> CaveShape.Hollow:
	var made := CaveShape.Hollow.new()
	made.turn = _turn()
	var wide := _wide()
	made.lobes = _lobes()
	made.floor_from = 0.0 if kind == Kind.FLOOR else -INF
	if roughness > 0.0:
		made.roughen(roughness, chance, _large())
	made.upright = Vector2(-middle / 2.0 - (abyss if kind == Kind.PIT else 0.0), middle / 2.0)
	made.roof = maxf(roof, 1.0)
	if kind == Kind.PIT:
		made.dark_from = low() - 2.0
	var its := Vector3(wide.x, maxf(base, 1.0), wide.y)
	made.add(position, position, its, its)
	return made


## Half its size where the outline strays the most outwards.
func _wide() -> Vector2:
	var wide := half()
	return wide * (1.0 + uneven * 0.5 / minf(wide.x, wide.y))


func _share(q: Vector3) -> float:
	if uneven <= 0.0:
		return 1.0
	var made := CaveShape.Hollow.new()
	made.lobes = _lobes()
	return made.share(q.x, q.z)


## Slabs grow with the room, or they would look like gravel on its walls.
func _large() -> float:
	return clampf(minf(half().x, half().y) / 9.0, 1.3, 2.4)


var _made_for := 0
var _made_lobes := PackedFloat32Array()

## The share of _wide in every direction.
func _lobes() -> PackedFloat32Array:
	const MANY := 96
	if uneven <= 0.0:
		return PackedFloat32Array()
	var key := [transform, size, uneven, chance, exact].hash()
	if key == _made_for:
		return _made_lobes
	_made_for = key
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(chance * 6700417)
	var waves: Array[Vector3] = []
	# Large bays first, then smaller ones, none of them evenly round.
	for one: Vector2 in [Vector2(2, 0.5), Vector2(3, 0.7), Vector2(5, 0.55), Vector2(7, 0.4)]:
		waves.append(Vector3(one.x, one.y * dice.randf_range(0.6, 1.2), dice.randf() * TAU))
	var wide := half()
	var least := minf(wide.x, wide.y)
	var kept := PackedVector2Array()
	for p in exact:
		var q := (p - position) * _turn()
		# Only those that stand by the walls.
		if (Vector2(q.x, q.z) / wide).length() > 0.45:
			kept.append(Vector2(q.x, q.z))
	_made_lobes.clear()
	for i in MANY:
		var turned := TAU * i / MANY
		var sum := 0.0
		for wave in waves:
			sum += sin(turned * wave.x + wave.z) * wave.y
		var off := clampf(sum * 0.75 - 0.25, -1.0, 0.5)
		var way := Vector2.from_angle(turned)
		var free := 1.0
		for p in kept:
			var far := absf(way.angle_to(p)) * p.length()
			free = minf(free, smoothstep(2.0, 9.0, far))
		_made_lobes.append((1.0 + uneven * off * free / least) / (1.0 + uneven * 0.5 / least))
	return _made_lobes


## Hollows in its walls, away from everything that has its place there.
func niche_hollow() -> CaveShape.Hollow:
	var made := CaveShape.Hollow.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(chance * 104729)
	for i in niches:
		var turned := TAU * (i + dice.randf_range(0.1, 0.9)) / niches
		var way := Vector3(cos(turned), 0.0, sin(turned))
		var at := way * Vector3(_wide().x, 0.0, _wide().y) * _share(way)
		var deep := dice.randf_range(1.8, 2.8)
		var its := Vector3(deep, dice.randf_range(1.8, 3.4), deep) * Vector3(1.4, 1.0, 1.4)
		var up := middle * dice.randf_range(-0.45, 0.45)
		var where := position + _turn() * (at - at.normalized() * 1.5) + Vector3.UP * up
		if Array(exact).all(func(p: Vector3) -> bool: return Vector2(p.x - where.x, p.z - where.z).length() > 8.0):
			made.add(where, where, its, its)
	if roughness > 0.0:
		made.roughen(roughness, chance, _large())
	return made


func brinks() -> Array[CaveBrink]:
	var found: Array[CaveBrink] = []
	for one in get_children():
		if one is CaveBrink and one.visible and one.curve and one.curve.point_count > 1:
			found.append(one)
	return found


func state() -> Array:
	var found := [transform, kind, size, middle, roof, base, abyss, uneven, roughness, niches, rubble, chance]
	for one in brinks():
		found.append(one.state())
	return found
