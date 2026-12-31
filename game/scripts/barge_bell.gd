class_name BargeBell
extends Node3D
## A small bell at a berth. Whoever has lost the barge rings for it, and it comes.

var barge: CloudBarge
var dock := ""

signal rung(berth: Dictionary)


func _ready() -> void:
	add_to_group(&"usable")
	add_to_group(&"figures")
	var iron := CargoLift._plain(Drawbridge.IRON)
	CargoLift._part(self, Vector3(0, 0.85, 0), Vector3(0.14, 1.7, 0.14), CargoLift._plain(CloudBarge.WOOD))
	CargoLift._part(self, Vector3(0.2, 1.66, 0), Vector3(0.5, 0.08, 0.08), iron)
	CargoLift._part(self, Vector3(0.38, 1.42, 0), Vector3(0.24, 0.3, 0.24), CargoLift._plain(Color(0.80, 0.60, 0.28)))
	CargoLift._part(self, Vector3(0.38, 1.24, 0), Vector3(0.32, 0.07, 0.32), CargoLift._plain(Color(0.80, 0.60, 0.28)))


func _here() -> Dictionary:
	for berth in HarbourLand.BERTHS:
		if berth.dock == dock and berth.tide == barge.tide_step:
			return berth
	return {}


func offer(hands: Hands) -> String:
	if hands.cargo or barge.tide_way != 0 or barge.free_of_berths or barge.has_aboard(hands.player) or _here().is_empty() \
			or (barge.berth and barge.berth.dock == dock):
		return ""
	return "E: ring for the barge"


func use(_hands: Hands) -> void:
	HarbourSounds.play(get_parent(), global_position, "bell", 1.0, 0.0)
	rung.emit(_here())


func spot() -> Vector3:
	return global_position + Vector3.UP * 0.6
