extends RefCounted
## Finds a route to a rear quarter without cutting through the target's melee space.

const ARC_RADIUS := 2.9
const REAR_DISTANCE := 2.4
const CLEARANCE := 1.9
const WORLD := 1 | 4 | 8


static func route(actor: Spider, target: Player, center: Vector3, back: Vector3, side: int) -> PackedVector3Array:
	var start := actor.global_position
	var out := start - center
	out.y = 0.0
	if out.length_squared() < 0.01:
		return PackedVector3Array()

	var rear := back.rotated(Vector3.UP, side * 0.48)
	var shoulder := back.rotated(Vector3.UP, side * PI / 2.0)
	var bearings: Array[Vector3] = [rear]
	if out.normalized().dot(shoulder) < 0.25 and out.normalized().dot(back) < 0.45:
		bearings.push_front(shoulder)

	var goals := PackedVector3Array()
	var radial := out.normalized()
	if absf(out.length() - ARC_RADIUS) > 0.35:
		goals.append(center + radial * ARC_RADIUS)
	for bearing in bearings:
		var angle := radial.signed_angle_to(bearing, Vector3.UP)
		var count := ceili(absf(angle) / (PI / 4.0))
		for i in range(1, count + 1):
			goals.append(center + radial.rotated(Vector3.UP, angle * i / count) * ARC_RADIUS)
		radial = bearing
	goals.append(center + rear * REAR_DISTANCE)

	var map := actor.get_world_3d().navigation_map
	var nav := actor.finds_paths and NavigationServer3D.map_get_iteration_id(map) > 0 \
			and NavigationServer3D.map_get_closest_point_owner(map, start).is_valid()
	var path := PackedVector3Array()
	var from := start
	for goal in goals:
		var leg := _nav_leg(map, from, goal) if nav else _ground_leg(actor, target, from, goal)
		if leg.is_empty():
			return PackedVector3Array()
		for at in leg:
			var allowed := minf(Spider._flat_between(from, center), CLEARANCE)
			var nearest := Geometry3D.get_closest_point_to_segment(
					Vector3(center.x, 0, center.z), Vector3(from.x, 0, from.z), Vector3(at.x, 0, at.z))
			if Spider._flat_between(nearest, center) < allowed - 0.05 \
					or Spider._flat_between(at, actor.home) > actor.leash:
				return PackedVector3Array()
			if from.distance_squared_to(at) > 0.01:
				path.append(at)
			from = at
	return path


static func _nav_leg(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if not path.is_empty() and Spider._flat_between(path[-1], to) < 0.55 \
			and absf(path[-1].y - to.y) < 1.0:
		return path
	return PackedVector3Array()


static func _ground_leg(actor: Spider, target: Player, from: Vector3, to: Vector3) -> PackedVector3Array:
	var space := actor.get_world_3d().direct_space_state
	var exclude: Array[RID] = [actor.get_rid(), target.get_rid()]
	var count := maxi(ceili(Spider._flat_between(from, to) / 0.55), 1)
	var path := PackedVector3Array()
	var last := from
	for i in range(1, count + 1):
		var at := from.lerp(to, float(i) / count)
		at.y = last.y
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				at + Vector3.UP * 0.45, at - Vector3.UP * 0.65, WORLD, exclude))
		if ground.is_empty() or (ground.normal as Vector3).y < 0.55:
			return PackedVector3Array()
		at.y = (ground.position as Vector3).y
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				last + Vector3.UP * 0.28, at + Vector3.UP * 0.28, WORLD, exclude))
		if not wall.is_empty():
			return PackedVector3Array()
		path.append(at)
		last = at
	return path
