class_name Grudge
extends Node
## The meter he fills by fighting well. When it is full he may spend all of it on one
## execution. It drains slowly once he has not hit anything for a while, but a full one keeps.

signal filled

@export_range(0.0, 1.0) var from_front := 0.09
## From behind, or while it lies on its back.
@export_range(0.0, 1.0) var from_behind := 0.22
@export_range(0.0, 1.0) var small_ones := 0.04
## Seconds without a hit before it starts to drain, and how much goes each second.
@export var keeps := 6.0
@export_range(0.0, 1.0) var drain := 0.03

## 0 to 1.
var amount := 0.0
var _since := 100.0


func _init(axe: Axe) -> void:
	axe.landing.connect(_on_landing)


func is_full() -> bool:
	return amount >= 1.0


func add(share: float) -> void:
	var before := amount
	amount = minf(amount + share, 1.0)
	_since = 0.0
	if amount >= 1.0 and before < 1.0:
		filled.emit()


func spend() -> void:
	amount = 0.0


func _physics_process(delta: float) -> void:
	_since += delta
	if _since > keeps and not is_full():
		amount = maxf(amount - drain * delta, 0.0)


func _on_landing(enemy: Node3D) -> void:
	if not enemy.is_in_group(&"enemies"):
		return
	var spider := enemy as DuelSpider
	var brood := enemy as BroodSpider
	if brood and brood.is_guarded(brood.prey.global_position):
		return
	if spider == null or spider.full_health <= 1:
		add(small_ones)
	elif spider.is_behind(spider.prey.global_position) or spider.mode == DuelSpider.Mode.FLIPPED:
		add(from_behind)
	else:
		add(from_front)
