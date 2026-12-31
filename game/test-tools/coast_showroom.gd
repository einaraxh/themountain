extends SceneTree
## Run with godot --headless --path . -s res://test-tools/coast_showroom.gd

var space: PhysicsDirectSpaceState3D
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [current_scene.player.get_rid()]))


func _run() -> void:
	change_scene_to_file("res://scenes/coast_showroom.tscn")
	await scene_changed
	await physics_frame
	await physics_frame
	space = current_scene.get_world_3d().direct_space_state
	var map: PlatformMap = current_scene.get_node("Land/Map")
	_check(map.get_node("River")._water.mesh.get_surface_count() > 0, "Missing river water")
	for board: PlatformMap in [map, current_scene.get_node("Land/Layers")]:
		_check(board.get_node("RuleMarks").faults.is_empty(), "Clearance fault on %s" % board.name)
		for area in board.areas():
			_grade(area)
		for z in [-26, 6]:
			_bridge(board, z)
		_bridge_landings(board)
		_beach(board.position.x)
		_features(board)
		_bluff_rules(board)
	_check(current_scene.get_node("Land").get_children().any(func(child: Node) -> bool: return child is LayerLooseRock), "Brittle wall has no breakable rock")
	_cave(current_scene.get_node("LayersCave/Cave"))
	_cave(current_scene.get_node("ShapedCave/Cave"))
	_ground_pin()
	_false_baselines(map)
	print("Coast showroom ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)


func _ground_pin() -> void:
	for x in range(-10, 11):
		for z in range(-10, 11):
			var p := Vector3(-56.4 + x * 0.1, 43, 29.3 + z * 0.1)
			var hit := _ray(p, p - Vector3.UP * 6)
			if hit.is_empty() or absf(hit.position.y - 40.0) > 0.02:
				_check(false, "Missing ground near the reported pin at %s" % p)
				return


func _false_baselines(map: PlatformMap) -> void:
	var lines := MapCrossing.find(map)
	var pins := {
		"Carved ramp lip": Vector3(91.0, 45.9, -114.5),
		"RightBank bridge landing": Vector3(211.4, 59.9, -1.0),
	}
	for name: String in pins:
		var target: Vector3 = pins[name] - map.global_position
		var distance := INF
		for line in lines:
			for i in range(1, line.size()):
				var nearest := Geometry3D.get_closest_point_to_segment(target, line[i - 1], line[i])
				distance = minf(distance, target.distance_to(nearest))
		_check(distance > 0.45, "Unexpected black baseline near " + name)


func _cave(cave: CaveMap) -> void:
	_check(not cave.skin.rim.is_empty() and not cave.floors.is_empty(), "Missing cave geometry")
	var at := cave.global_position
	for i in range(-8, 41):
		var p := at + Vector3(0, 3.0, -i * 0.25)
		var floor_hit := _ray(p, p - Vector3.UP * 5)
		_check(not floor_hit.is_empty() and absf(floor_hit.position.y - at.y) < 0.45, "Cave floor seam or step at %s" % p)
	var outside := at + Vector3(0, 1.2, 1)
	_check(_ray(outside, outside + Vector3.FORWARD * 4).is_empty(), "Cave opening is blocked")
	_check(not _ray(outside + Vector3.RIGHT * 8, outside + Vector3.RIGHT * 8 + Vector3.FORWARD * 4).is_empty(), "Missing wall next to cave")


## Reproduce the reported bluff on its own. There is only one possible
## wall base here, at the ground. A line at the varying lip is a false positive.
func _bluff_rules(board: PlatformMap) -> void:
	var probe := PlatformMap.new()
	probe.stage = board.stage
	probe.spacing = board.spacing
	probe.add_child(board.get_node("Shape").duplicate(Node.DUPLICATE_SCRIPTS))
	var ground := MapPlatform.new()
	ground.top = 40
	ground.foot = 36
	ground.roundness = 0.0
	ground.polygon = PackedVector2Array([Vector2(-186, -60), Vector2(-82, -60), Vector2(-82, 18), Vector2(-186, 18)])
	probe.add_child(ground)
	var west := board.get_node("WestBluff").duplicate(Node.DUPLICATE_SCRIPTS) as MapPlatform
	west.out_of_bounds_top = false
	west.get_node("Land/Peak").fade = 36
	probe.add_child(west)
	root.add_child(probe)
	var faults := MapRules.check(probe)
	_check(faults.any(func(f: MapRules.Fault) -> bool: return f.why.contains("WestBluff top")), "Steep bluff went unmarked")
	west.out_of_bounds_top = true
	_check(MapRules.check(probe).is_empty(), "Out-of-bounds top was marked")
	if probe.stage == 2:
		var lines := MapCrossing.find(probe)
		_check(not lines.is_empty(), "Missing bluff baseline")
		for line in lines:
			for point in line:
				if absf(point.y - ground.top) > 0.1:
					_check(false, "False baseline on bluff at %s" % point)
					break
	probe.free()


func _grade(area: MapArea) -> void:
	# The top comes first in the collision shape, before walls and hidden skirts.
	var faces: PackedVector3Array = area.body.get_child(0).shape.get_faces()
	var angle := 0.0
	for i in range(0, area.made.faces.size(), 3):
		var normal := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		if normal.length() > 0.4 and normal.y > 0.0001:
			angle = maxf(angle, rad_to_deg(normal.angle_to(Vector3.UP)))
	print(area.get_path(), " steepest face ", angle)
	_check(angle > 0.0 and angle <= MapArea.STEEPEST, "Check grade on %s" % area.name)


func _bridge(board: PlatformMap, z: int) -> void:
	var x := board.position.x
	var at := Vector3(x, 43, z)
	var bed := _ray(at, Vector3(x, 30, z))
	var roof := _ray(at, Vector3(x, 70, z))
	_check(not bed.is_empty() and not roof.is_empty(), "Missing bed or arch at %s" % at)
	if board.stage == 2 and not bed.is_empty():
		_check(is_equal_approx(bed.position.y, 39.4), "Wrong river depth at %s" % at)
	for i in range(-40, 41):
		var p := Vector3(x + i * 0.5, 70, z)
		_check(not _ray(p, p - Vector3.UP * 24).is_empty(), "Span gap at %s" % p)


func _bridge_landings(board: PlatformMap) -> void:
	var bridge: MapPlatform = board.get_node("NaturalBridge")
	var ledges := board.ledges()
	for side in [0, 1]:
		var edge: PackedVector2Array = bridge.rise.from if side == 0 else bridge.rise.to
		var opposite: PackedVector2Array = bridge.rise.to if side == 0 else bridge.rise.from
		var bank: MapPlatform = board.get_node("LeftBank" if side == 0 else "RightBank")
		for end in [0, -1]:
			var p := edge[end]
			var corner := Vector3(p.x, bridge.level(p), p.y)
			for platform in [bridge, bank]:
				var found := ledges.any(func(ledge: MapLedge) -> bool:
					return ledge.platform == platform and (ledge.points[0].distance_to(corner) < 0.035 or ledge.points[-1].distance_to(corner) < 0.035)
				)
				_check(found, "%s ledge misses bridge corner %s" % [platform.name, corner])
		var inward: Vector2 = bridge.rise.root_direction(edge, opposite)
		for i in range(1, edge.size()):
			var p := (edge[i - 1] + edge[i]) * 0.5
			for offset in [-0.1, 0.0, 0.1]:
				var spot: Vector2 = p + inward * offset
				var above := board.position + Vector3(spot.x, bridge.level(p) + 2.0, spot.y)
				var hit := _ray(above, above - Vector3.UP * 4.0)
				_check(not hit.is_empty(), "Missing deck at landing %s" % above)


func _features(board: PlatformMap) -> void:
	var shaped := board.stage == 2
	_check(board.slopes().smoothed == shaped and board.slopes().slopes.size() == 1, "Missing river slope")
	_check(board.ledges().any(func(edge: MapLedge) -> bool: return edge.category == MapHeights.SMOOTH), "Missing purple ledge")
	_check(board.get_node("Beach").kind == MapPlatform.Kind.SAND, "Missing sand")
	for name in ["Step", "Jump", "Grab", "Layer", "Cliff"]:
		var block: MapPlatform = board.get_node(name)
		var center := block.bounds().get_center()
		var p := Vector3(board.position.x + center.x, 55, center.y)
		var hit := _ray(p, p - Vector3.UP * 20)
		_check(not hit.is_empty() and absf(hit.position.y - block.top) < 0.1, "Wrong height on " + name)
	for name in ["Winding", "Carved"]:
		var ramp: MapRamp = board.get_node(name + "/Ramp")
		_check(ramp.carved_in == (name == "Carved") and ramp.cuts.size() > 5 and not ramp.folded, "Invalid " + name)
		for cut in ramp.cuts:
			if cut.t < 0.0:
				continue
			var mid: Vector2 = (cut.inner + cut.outer) * 0.5
			var p := Vector3(board.position.x + mid.x, 52, mid.y)
			var hit := _ray(p, p - Vector3.UP * 18)
			_check(not hit.is_empty() and absf(hit.position.y - cut.height) < 0.3, "Ramp mismatch at %s" % p)
	if shaped:
		print("River falls ", board.river.falls)
		_check(board.river.falls.size() == 2, "Expected two waterfalls")
		var prior := 44.0
		for z in range(-83, -57):
			var y := board.ground(0, z)
			_check(y <= prior + 0.01 and prior - y < 0.65, "Broken stream at %d" % z)
			prior = y
	else:
		_check(is_equal_approx(board.ground(0, -77), 42.0), "Missing stream half layer")


func _beach(x: float) -> void:
	for edge in [-187.2, 63.2]:
		var outside := Vector3(x + edge, 43, 45)
		_check(_ray(outside, outside - Vector3.UP * 8).is_empty(), "Beach outside map at %s" % outside)
	for offset in range(-184, 61, 2):
		if abs(offset - 4) < 8:
			continue # The river channel continues into the sea.
		for i in 40:
			var p := Vector3(x + offset, 43, 38 + i * 0.5)
			var hit := _ray(p, p - Vector3.UP * 8)
			if hit.is_empty() or (p.z < 55 and hit.position.y < 39.749):
				_check(false, "Missing or submerged beach at %s" % p)
				break
