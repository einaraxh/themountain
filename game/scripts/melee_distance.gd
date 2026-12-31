extends RefCounted
## Horizontal clearance between the facing edges of two collision footprints.

const DWARF_RADIUS := 0.36


static func between(dwarf: CollisionObject3D, target: Node3D) -> float:
	var offset := (target.global_position - dwarf.global_position) * Vector3(1, 0, 1)
	var distance := offset.length()
	if is_zero_approx(distance):
		return 0.0
	var toward := offset / distance
	return maxf(distance - _extent(dwarf, toward) - _extent(target as CollisionObject3D, -toward), 0.0)


static func _extent(body: CollisionObject3D, toward: Vector3) -> float:
	if body == null:
		return 0.0
	var extent := 0.0
	for owner in body.get_shape_owners():
		if body.is_shape_owner_disabled(owner):
			continue
		var frame := body.global_transform * body.shape_owner_get_transform(owner)
		var axis := frame.basis.transposed() * toward
		var offset := (frame.origin - body.global_position).dot(toward)
		for slot in body.shape_owner_get_shape_count(owner):
			var shape := body.shape_owner_get_shape(owner, slot)
			extent = maxf(extent, offset + _support(shape, axis))
	return extent


static func _support(shape: Shape3D, axis: Vector3) -> float:
	if shape is SphereShape3D:
		return shape.radius * axis.length()
	if shape is CapsuleShape3D:
		return shape.radius * axis.length() + (shape.height * 0.5 - shape.radius) * absf(axis.y)
	if shape is CylinderShape3D:
		return shape.radius * Vector2(axis.x, axis.z).length() + shape.height * 0.5 * absf(axis.y)
	if shape is BoxShape3D:
		return (shape.size * 0.5).dot(axis.abs())
	if shape is ConvexPolygonShape3D:
		var edge := 0.0
		for point in shape.points:
			edge = maxf(edge, point.dot(axis))
		return edge
	return 0.0
