class_name MapLedge
extends RefCounted
## A stretch of a platform's edge where it drops off, all of it in one category of MapHeights. Found by PlatformMap, never made by hand.

var platform: MapPlatform
## On the map. Along a ramp it follows the slope.
var points: PackedVector3Array
var category := 0
## The largest and the smallest drop along it, in metres.
var drop := 0.0
var least := INF


func _init(of: MapPlatform, from: Vector3, kind: int) -> void:
	platform = of
	category = kind
	points = PackedVector3Array([from])
