@tool
extends Node3D
## Put this under a platform, and its top need not be level any more:
## - Under it, add a marker with map_height_target.gd for each part that is to have another height. It
##   fades softly into the rest. So one layer can rise a lot over a long way, without more layers.
## - With Roll, it goes up and down in long soft hills, but not by the river, ramps, climbs and bridges.
## - With Follows, the platform lies on another one and goes up and down with it, always Rest higher.
##
## The platform's Top is then only the highest it gets, and is set by itself. MapPlatform finds this by
## its method. For a height along a line instead, see map_rise.gd.

const Heights := preload("res://map_tools/map_land_heights.gd")
const Target := preload("res://map_tools/map_height_target.gd")

## The level away from all targets. With Follows: metres above the platform that it follows.
@export var rest := 0.0
## The platform whose top it goes along with. Not one that follows this one.
@export_node_path("CSGPolygon3D") var follows: NodePath
## Metres up or down at most, and metres from one hill to the next. Targets go before it.
@export_range(0.0, 15.0, 0.5) var roll := 0.0
@export_range(20.0, 200.0, 5.0) var roll_length := 80.0

const Calm := preload("res://map_tools/map_calm.gd")
## What the grid was last made from, and the grid itself: it is asked for all the time in the editor.
var _made_of := 0
var _shares := PackedFloat32Array()


func heights() -> Heights:
	var found := Heights.new()
	found.rest = rest
	var base := _base()
	if base:
		found.under = base._find_rise()
		if found.under == null:
			found.rest += base.top
	var place := (get_parent() as Node3D).transform * transform
	for one in get_children():
		if one is Target and one.visible:
			var spot: Vector3 = place * one.position
			found.add(Vector2(spot.x, spot.z), one.full, one.fade, spot.y)
	if roll > 0.0 and get_parent().get_parent() is PlatformMap:
		_roll(found)
	found.close()
	return found


func _roll(found: Heights) -> void:
	var one := get_parent() as MapPlatform
	var box := Rect2(one.polygon[0] + one._at(), Vector2.ZERO)
	for p in one.polygon:
		box = box.expand(p + one._at())
	box = box.grow(found.cell)
	found.roll = roll
	found.noise = FastNoiseLite.new()
	found.noise.seed = 7
	found.noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	found.noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	found.noise.frequency = 0.6 / roll_length
	found.corner = box.position
	found.wide = ceili(box.size.x / found.cell) + 1
	var calm: Calm = Calm.of(one.get_parent())
	var from := [box, calm.spots, calm.reaches].hash()
	if from != _made_of:
		_made_of = from
		# A new one: heights that are still in use elsewhere hold on to the old.
		_shares = PackedFloat32Array()
		for z in ceili(box.size.y / found.cell) + 1:
			for x in found.wide:
				_shares.append(calm.share(box.position + Vector2(x, z) * found.cell))
	found.shares = _shares


func _base() -> MapPlatform:
	var one: MapPlatform = get_node_or_null(follows) as MapPlatform if not follows.is_empty() else null
	# Never round in a ring.
	var next := one
	for step in 8:
		if next == null:
			return one
		if next == get_parent():
			return null
		var its: Node = null
		for child in next.get_children():
			if child.get_script() == get_script():
				its = child
		next = its.get_node_or_null(its.follows) as MapPlatform if its and not its.follows.is_empty() else null
	return null


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if get_parent() is MapPlatform else PackedStringArray(["It belongs under the platform whose top it shapes."])
