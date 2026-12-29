@tool
class_name MapStream
extends Path3D
## A river or stream, painted on the ground along a line. It follows slopes and falls down walls by
## itself. Drag its points in the editor, from where it comes to where it goes; their height means
## nothing. One in each map.
##
## With a Depth it is more than paint in stage 2 of a map with a MapShape: it gets a bed (RiverBed)
## and flat water (RiverWater). It should cross edges about straight on.

## What the shader has room for.
const MOST := 128

@export_range(0.5, 30.0, 0.5) var width := 6.0:
	set(value):
		width = value
		if is_node_ready():
			_paint()

## How deep its bed is in stage 2, in metres. 0 leaves it as paint on the ground.
@export_range(0.0, 3.0, 0.1) var depth := 0.0

var _water := MeshInstance3D.new()
var _uphill := Vector2.INF


func _ready() -> void:
	_water.set_meta(&"no_look", true)
	add_child(_water, false, INTERNAL_MODE_BACK)
	curve_changed.connect(_paint)
	# After the slopes, which are laid at the same moments.
	_map().ready.connect(_lay)
	_map().changed.connect(_lay)
	_map().switched.connect(_lay)


func _map() -> PlatformMap:
	return get_parent() as PlatformMap


func _paint() -> void:
	_map().paint_stream()


func _lay() -> void:
	var bed := _map().river
	_water.mesh = null
	_uphill = Vector2.INF
	if bed:
		var water := RiverWater.new(_map(), bed)
		_water.mesh = water.mesh()
		_water.layers = PlatformMap.PAINTED_LAYER if _map().is_finished() else 1
		_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _map().is_finished() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_uphill = water.uphill
		# It is made in the map's own places.
		_water.transform = transform.affine_inverse()
	_paint()
	update_configuration_warnings()


func give_to(paint: ShaderMaterial) -> void:
	# Where there is water, there is no need for paint.
	paint.set_shader_parameter(&"stream_points", 0 if _map().river else MOST)
	if _map().river:
		return
	var line := PackedVector2Array()
	var long := curve.get_baked_length()
	for i in MOST:
		# The paint goes by where things are in the world, and a map can stand beside another.
		var p := global_transform * curve.sample_baked(long * i / (MOST - 1.0))
		line.append(Vector2(p.x, p.z))
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	box = box.grow(width)
	paint.set_shader_parameter(&"stream", line)
	paint.set_shader_parameter(&"stream_half_width", width / 2.0)
	paint.set_shader_parameter(&"stream_box", Vector4(box.position.x, box.position.y, box.end.x, box.end.y))


func _get_configuration_warnings() -> PackedStringArray:
	if _uphill == Vector2.INF:
		return PackedStringArray()
	return PackedStringArray(["The river runs uphill at X %d, Z %d. Lead it round, or turn its line the other way." % [roundi(_uphill.x), roundi(_uphill.y)]])
