class_name WallWalk
extends RefCounted
## Crawling on rock and timber, for any spider. It keeps track of which way is out of the
## wall and which way the spider is heading, and moves it one step at a time. It is the
## crawling of the older sawmill spiders (mill_spider.gd), on its own.

const HOLDS := 5

var normal := Vector3.BACK
var ahead := Vector3.UP

var _spider: Node3D


func _init(spider: Node3D, at: Vector3, out: Vector3) -> void:
	_spider = spider
	normal = out
	spider.global_position = at + out * 0.05
	ahead = Vector3.UP.rotated(normal, randf_range(-1.5, 1.5)).slide(normal).normalized()


## The nearest wall from there, going that way. Empty if there is none it can hold on to.
static func find(space: PhysicsDirectSpaceState3D, from: Vector3, way: Vector3, reach: float) -> Dictionary:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * reach, HOLDS))
	return hit if hit and absf(hit.normal.y) < 0.6 else {}


## Round inner corners and over uneven rock. False at an edge, where it turns back.
func step(length: float) -> bool:
	var space := _spider.get_world_3d().direct_space_state
	var from := _spider.global_position + normal * 0.45
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * (length + 0.5), HOLDS))
	if hit.is_empty():
		var over := from + ahead * length
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over - normal * 1.6, HOLDS))
	if hit.is_empty() or absf(hit.normal.y) > 0.6:
		ahead = -ahead
		return false
	_spider.global_position = hit.position + hit.normal * 0.05
	normal = hit.normal
	head(ahead)
	return true


func head(way: Vector3) -> void:
	way = way.slide(normal)
	ahead = way.normalized() if way.length() > 0.05 else Vector3.UP.slide(normal).normalized()


## Turns its looks along the wall.
func face(visual: Node3D, size: float, share: float) -> void:
	visual.basis = visual.basis.orthonormalized().slerp(Basis.looking_at(ahead, normal), share).scaled(Vector3.ONE * size)
