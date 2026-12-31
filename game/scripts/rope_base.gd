class_name RopeBase
extends Node3D
## The anchor where a climbing route starts. Holds the thick rope and every nail (a piton,
## to the player) that has been hammered in from here. The dwarf puts them up himself, or
## place one against the rock with its blue (Z) arrow pointing away from it. An anchor at
## the far end finishes it.

## This much rope reaches from the nearest anchor, along lines that split off too. It is
## what limits how far you get.
@export var rope_length := 30.0
## Longest and shortest stretch between two nails. The longest is what the dwarf's Tether
## and the hammer's Marker Reach add up to, and a little extra for bends in the rock.
@export var longest_span := 6.0
@export var shortest_span := 1.2
## How much the rope hangs, as a share of the span.
@export_range(0.0, 0.2) var sag := 0.04
@export var rope_radius := 0.055
## The anchor at the far end has to be at least this far from the first one.
@export var finish_distance := 4.0
## Whether this first anchor is a clamp on the edge of a ledge, instead of a plate on a wall.
@export var ledge := false

## The points of a rope are never further apart than this along the rock.
const SPACING := 0.22
## This close to a ring it leaves the rock.
const LIFTS_OFF := 0.55
## Room between the rope and the rock, so that small bends do not swallow it.
const CLEAR := 0.012
const HEMP := Color(0.78, 0.62, 0.38)
const IRON := AnchorPost.IRON
## Where the rope runs through the ring of a nail that is all the way in, seen from the
## nail: Y points out of the rock and Z up.
const NAIL_RING := Vector3(0.0, 0.53, -0.2)
const NAIL_EYE := Vector3(0.0, 0.45, -0.1)

## Routes survive walking into the mine and back.
static var _built := {}
## The ones that the dwarf put up himself, by scene: their names and places.
static var _placed := {}
static var _count := 0
## Properties of every anchor he puts up, for places where he has worse or better gear.
static var gear := {}

## Each nail: position, normal, offset (metres of rope from the base), post, the place of
## the anchor that ends the line, or null, and joint, or null. With a joint the line ends in
## the ring of another one's nail or anchor: its `line` and `index`.
var nails: Array[Dictionary] = []
## Lines that end here in the ring of a nail or anchor: their `line`, and the `index` here.
var joined: Array[Dictionary] = []
## Lines that split off here, by the point they start from: 0 is the anchor, 1 the first nail.
var branches := {}
## A line that ends in an anchor or another line cannot be extended.
var finished: bool:
	get: return not nails.is_empty() and (nails[-1].post != null or nails[-1].joint != null)

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
## The rock behind every point of the rope, where the dwarf climbs along it.
var _rock := PackedVector3Array()
var _offsets := PackedFloat32Array()
var _span_starts: Array[int] = []
## A joint from before a trip to the mine, until the other line is back too: the other
## line's key, and the index there.
var _awaited := []
var _meshes: Array[Array] = []

@onready var anchor: Marker3D = $Anchor
@onready var coil: Node3D = $Coil


func _ready() -> void:
	add_to_group(&"rope_bases")
	_points = [anchor.global_position]
	_normals = [global_basis.z.normalized()]
	_rock = [_points[0] - _normals[0] * (AnchorPost.FROM_ROCK - rope_radius)]
	var post := get_node_or_null(^"Post") as AnchorPost
	if post:
		post.ledge = ledge
	_offsets = [0.0]
	var saved: Dictionary = _built.get(_key(), {})
	if not saved.is_empty():
		# The rock needs a moment before rays can find it, loose rock a little longer.
		for i in 4:
			await get_tree().physics_frame
		for nail: Array in saved.nails:
			_add(nail[0], nail[1], nail[2])
		_awaited = saved.joint
		for index: int in saved.branches:
			_split(index)
		_join_again()


static func forget_all() -> void:
	_built.clear()
	_placed.clear()


## Puts up a new anchor to start a line from.
static func place(stage: Node3D, at: Dictionary) -> RopeBase:
	_count += 1
	var title := "Anchor%d" % _count
	if not _placed.has(stage.scene_file_path):
		_placed[stage.scene_file_path] = {}
	_placed[stage.scene_file_path][title] = at
	return _put(stage, title, at)


## The dwarf's own anchors, when he comes back to a place.
static func restore(stage: Node3D) -> void:
	var here: Dictionary = _placed.get(stage.scene_file_path, {})
	for title: String in here:
		_put(stage, title, here[title])


static func _put(stage: Node3D, title: String, post: Dictionary) -> RopeBase:
	var base := (load("res://scenes/rope_base.tscn") as PackedScene).instantiate() as RopeBase
	base.name = title
	base.transform = post.at
	base.ledge = post.ledge
	for property: String in gear:
		base.set(property, gear[property])
	stage.add_child(base)
	return base


func is_own_work() -> bool:
	return _placed.get(get_parent().scene_file_path, {}).has(String(name))


## Only for one that the dwarf put up, with no line on it.
func take_away() -> void:
	(_placed[get_parent().scene_file_path] as Dictionary).erase(String(name))
	_built.erase(_key())
	remove_from_group(&"rope_bases")
	queue_free()


# --- Building ------------------------------------------------------------------

func used() -> float:
	return _offsets[-1]


## Its own nails and anchors, without those that belong to another line.
func own_points() -> Array:
	return range(int(self is Branch), nails.size() + int(joint().is_empty()))


## Where it ends in another line. Empty if it does not.
func joint() -> Dictionary:
	return nails[-1].joint if not nails.is_empty() and nails[-1].joint != null else {}


## The base is 0, the first nail 1 and so on.
func hook_point(index: int) -> Vector3:
	index = mini(index, nails.size())
	return nails[index - 1].position if index > 0 else anchor.global_position


## Whether that one is an anchor, where the dwarf can get on and off.
func is_anchor(index: int) -> bool:
	if index > 0 and index == nails.size() and not joint().is_empty():
		return joint().line.is_anchor(joint().index)
	return index == 0 or (finished and index == nails.size())


## The place of an anchor, see AnchorPost.
func post_of(index: int) -> Dictionary:
	if index > 0 and not joint().is_empty():
		return joint().line.post_of(joint().index)
	return nails[-1].post if index > 0 else {"at": global_transform, "ledge": ledge}


## What the player looks at to pick one.
func handle_of(index: int) -> Vector3:
	return AnchorPost.handle_of(post_of(index)) if is_anchor(index) else hook_point(index)


## How far along the rope a point is.
func offset_of(index: int) -> float:
	index = mini(index, nails.size())
	return nails[index - 1].offset if index > 0 else 0.0


## Rope from a point to the nearest anchor, whichever way that is, over other lines too.
func rope_to_anchor(index: int) -> float:
	var away := {settled(self, index): 0.0}
	var done := {}
	while not away.is_empty():
		var here: Array = away.keys()[0]
		for point: Array in away:
			if away[point] < away[here]:
				here = point
		var so_far: float = away[here]
		if here[0].is_anchor(here[1]):
			return so_far
		away.erase(here)
		done[here] = true
		for next: Array in here[0].next_to(here[1]):
			var point := [next[0], next[1]]
			if not done.has(point):
				away[point] = minf(away.get(point, INF), so_far + next[2])
	return INF


## The start of a branch and a joint are really points of another line. This is the line
## and the index that a point belongs to.
static func settled(line: RopeBase, index: int) -> Array:
	index = mini(index, line.nails.size())
	while true:
		if line is Branch and index == 0:
			index = (line as Branch).index
			line = (line as Branch).line
		elif index > 0 and index == line.nails.size() and not line.joint().is_empty():
			var there := line.joint()
			line = there.line
			index = there.index
		else:
			break
	return [line, index]


## What a stretch of rope leads to from one of its own points: line, index and length.
func next_to(index: int) -> Array:
	var found := []
	for other: int in [index - 1, index + 1]:
		if other >= 0 and other <= nails.size():
			found.append(settled(self, other) + [absf(offset_of(other) - offset_of(index))])
	if branches.has(index) and not branches[index].nails.is_empty():
		found.append(settled(branches[index], 1) + [branches[index].offset_of(1)])
	for end in joined:
		if end.index == index:
			var last: int = end.line.nails.size()
			found.append(settled(end.line, last - 1) + [end.line.used() - end.line.offset_of(last - 1)])
	return found


## How much rope there is to go on with from a point.
func left(index := nails.size()) -> float:
	return rope_length - rope_to_anchor(index)


## The line that everything else splits off from.
func root() -> RopeBase:
	return self


func end_position() -> Vector3:
	return _points[-1]


## Whether a nail from this point makes the line longer. Otherwise it splits off a new one.
func goes_on_from(index: int) -> bool:
	return index == nails.size() and not finished


func can_build_from(index: int) -> bool:
	return goes_on_from(index) or not branches.has(index)


## The line that the next nail from this point belongs to: this one or a new branch.
func line_from(index: int) -> RopeBase:
	return self if goes_on_from(index) else _split(index)


func _split(index: int) -> Branch:
	var branch := Branch.new(self, index)
	branches[index] = branch
	add_child(branch)
	_remember()
	return branch


## Takes away a line that split off, once its last nail is gone.
func drop(branch: Branch) -> void:
	branches.erase(branch.index)
	branch.tear_down()
	_remember()


## Empty when a nail can go here, otherwise the reason why not. Joining something that is
## already there may be a shorter stretch.
func why_not(span: Dictionary, index := nails.size(), joining := false) -> String:
	var straight := point_at(offset_of(index)).distance_to(span.points[-1])
	if straight < shortest_span and not joining:
		return "too close to the last one"
	if straight > longest_span:
		return "too far from the last one"
	if span.length > left(index):
		return "not enough rope left"
	if span.blocked:
		return "rock in the way"
	return ""


## The path the rope would take from one of the points. It lies on the rock, with a little
## slack that hangs down along it, and only lifts off near the rings at both ends.
func plan(to: Vector3, normal: Vector3, to_anchor := false, index := nails.size()) -> Dictionary:
	var from := point_at(offset_of(index))
	var from_normal := normal_at(offset_of(index))
	var from_rock := rock_at(offset_of(index))
	var ring := to if to_anchor else ring_of(to, normal)
	var to_rock := to - normal * (AnchorPost.FROM_ROCK - rope_radius) if to_anchor else to + normal * rope_radius
	var result := {"points": PackedVector3Array(), "normals": PackedVector3Array(), "rock": PackedVector3Array(), "length": 0.0, "blocked": false}

	# First halfway between the rings, then halfway between those, and so on. Each point
	# starts out close to the rock, however much it bends on the way.
	var path: Array[Dictionary] = [{"at": from_rock, "out": from_normal}, {"at": to_rock, "out": normal}]
	while path.size() < 65:
		var finer: Array[Dictionary] = [path[0]]
		var longest := 0.0
		for i in range(1, path.size()):
			var middle := _between(path[i - 1], path[i])
			result.blocked = result.blocked or middle.boulder
			finer.append_array([middle, path[i]])
			longest = maxf(longest, maxf(path[i - 1].at.distance_to(middle.at), path[i].at.distance_to(middle.at)))
		path = finer
		if longest < SPACING:
			break

	var last := path.size() - 1
	var slack := from.distance_to(ring) * sag * 4.0
	var previous := from
	for i in range(1, last + 1):
		var t := float(i) / last
		var n: Vector3 = path[i].out
		var rock: Vector3 = path[i].at
		if i < last:
			n = (path[i - 1].out + n + path[i + 1].out).normalized()
			var down := Vector3.DOWN.slide(n)
			var lower := _on_rock(rock + down * slack * t * (1.0 - t), n, 0.8)
			if not lower.is_empty() and lower.position.distance_to(rock) < 1.0:
				rock = lower.position + lower.normal * (rope_radius + CLEAR)
		var near_from := pow(1.0 - minf(rock.distance_to(from_rock) / LIFTS_OFF, 1.0), 2.0)
		var near_to := pow(1.0 - minf(rock.distance_to(to_rock) / LIFTS_OFF, 1.0), 2.0)
		var p := ring if i == last else rock + (from - from_rock) * near_from + (ring - to_rock) * near_to
		result.points.append(p)
		result.normals.append(n)
		result.rock.append(rock)
		result.length += previous.distance_to(p)
		previous = p
	return result


## The rock halfway between two points on it: `at`, which way is `out`, and whether that is
## a `boulder`.
func _between(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Vector3 = a.out + b.out
	out = out.normalized() if out.length() > 0.05 else a.out
	var middle: Vector3 = (a.at + b.at) / 2.0
	var hit := _on_rock(middle, out, 0.8 + a.at.distance_to(b.at) * 0.4)
	if hit.is_empty():
		return {"at": middle, "out": out, "boulder": false}
	return {"at": hit.position + hit.normal * (rope_radius + CLEAR), "out": (out + hit.normal).normalized(), "boulder": Boulder.of(hit) != null}


## The rock behind a place near it, seen from `above` it.
func _on_rock(at: Vector3, out: Vector3, above: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at + out * above, at - out * 2.2, 1)
	ray.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return {} if hit.is_empty() or hit.collider is Player else hit


func add_nail(at: Vector3, normal: Vector3) -> void:
	_add(at, normal, null)


## Ends the line in the ring of a nail or anchor that is already there.
func join(line: RopeBase, index: int) -> void:
	if line.is_anchor(index):
		var post := line.post_of(index)
		_add(post.at.origin, post.at.basis.z, null, {"line": line, "index": index})
	else:
		var nail := line.nails[index - 1]
		_add(nail.position, nail.normal, null, {"line": line, "index": index})
	line.joined.append({"line": self, "index": index})


## Whether a line ends at one of its points.
func has_joined(index: int) -> bool:
	return joined.any(func(end: Dictionary) -> bool: return end.index == index)


## The other line may take a moment to come back.
func _join_again() -> void:
	for i in 60:
		if _awaited.is_empty():
			return
		for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
			if line._key() == _awaited[0] and line.nails.size() >= _awaited[1]:
				var index: int = _awaited[1]
				_awaited = []
				join(line, index)
				return
		await get_tree().physics_frame
	_awaited = []
	_after_losing()


## An anchor finishes the line.
func add_anchor(post: Dictionary) -> void:
	_add(post.at.origin, post.at.basis.z, post)


func _add(at: Vector3, normal: Vector3, post: Variant, into: Variant = null) -> void:
	var span := plan(at, normal, post != null or (into != null and into.line.is_anchor(into.index)))
	_span_starts.append(_points.size())
	var line := PackedVector3Array([_points[-1]])
	for i in span.points.size():
		_offsets.append(_offsets[-1] + _points[-1].distance_to(span.points[i]))
		_points.append(span.points[i])
		_normals.append(span.normals[i])
		_rock.append(span.rock[i])
		line.append(span.points[i])
	nails.append({"position": at, "normal": normal, "offset": _offsets[-1], "post": post, "joint": into})
	_meshes.append([_add_mesh(RopeMesh.tube(line, rope_radius, 6), HEMP)])
	if into == null:
		_meshes[-1].append(_add_nail_mesh(at, normal) if post == null else _add_post(post))
	for index in [nails.size() - 1, nails.size()]:
		_turn_ring(index)
	_remember()


## Whether an anchor here would be far enough from the one that a line from this point
## started at.
func can_end_at(at: Vector3, index := nails.size(), least := finish_distance) -> bool:
	return at.distance_to(root().global_position) > least \
			and (not is_anchor(index) or at.distance_to(hook_point(index)) > least)


func remove_last_nail() -> void:
	if nails.is_empty():
		return
	for node in _take_off_last():
		node.queue_free()
	_after_losing()


## Returns the meshes that belonged to it, so that they can fall or disappear.
func _take_off_last() -> Array:
	# Lines that end here lose their last stretch.
	for end in joined.duplicate():
		if end.index == nails.size():
			for node: MeshInstance3D in end.line._take_off_last():
				end.line._let_fall(node)
			end.line._after_losing()
	var into := joint()
	if not into.is_empty():
		into.line.joined = into.line.joined.filter(func(end: Dictionary) -> bool: return end.line != self)
	if branches.has(nails.size()):
		branches[nails.size()].tear_down()
		branches.erase(nails.size())
	nails.pop_back()
	var start: int = _span_starts.pop_back()
	_points.resize(start)
	_normals.resize(start)
	_rock.resize(start)
	_offsets.resize(start)
	return _meshes.pop_back()


func _after_losing() -> void:
	if self is Branch and nails.is_empty():
		(self as Branch).line.drop(self as Branch)
	else:
		_remember()


# --- Splitting and breaking --------------------------------------------------------

## The other ways he can go this close along the rope, where lines split off or end: the
## `line`, the `offset` to go on from there, and which `way` it leads.
func turn_offs(offset: float, reach: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for index: int in branches:
		var branch: Branch = branches[index]
		if absf(offset_of(index) - offset) < reach and not branch.nails.is_empty():
			found.append({"line": branch, "offset": 0.5, "way": branch.tangent_at(0.4)})
	for end in joined:
		if absf(offset_of(end.index) - offset) < reach:
			var length: float = end.line.used()
			found.append({"line": end.line, "offset": length - 0.5, "way": -end.line.tangent_at(length - 0.4)})
	return found


## Snaps where `hits` says so for a point of the rope. Everything from that stretch on
## comes down, lines that split off too. True if it broke.
func break_where(hits: Callable) -> bool:
	for i in range(1, _points.size()):
		if hits.call(_rock[i]):
			var last_whole := 0
			while last_whole + 1 < _span_starts.size() and _span_starts[last_whole + 1] <= i:
				last_whole += 1
			while nails.size() > last_whole:
				for node: MeshInstance3D in _take_off_last():
					_let_fall(node)
			_after_losing()
			return true
	return false


func _let_fall(node: MeshInstance3D) -> void:
	node.reparent(get_tree().current_scene)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "global_position", node.global_position + Vector3.DOWN * 40.0, 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(node.queue_free)


func _remember() -> void:
	var into := joint()
	var whole := nails.filter(func(nail: Dictionary) -> bool: return nail.joint == null)
	_built[_key()] = {"nails": whole.map(func(nail: Dictionary) -> Array: return [nail.position, nail.normal, nail.post]),
			"branches": branches.keys(), "joint": _awaited if into.is_empty() else [into.line._key(), into.index]}
	coil.scale = Vector3.ONE * lerpf(0.45, 1.0, clampf(1.0 - used() / rope_length, 0.0, 1.0))


func _key() -> String:
	return "%s/%s" % [owner.scene_file_path if owner else "", name]


# --- Following the rope ----------------------------------------------------------

## How many metres along the rope is closest to a position.
func nearest_offset(at: Vector3) -> float:
	var best := 0.0
	var best_distance := at.distance_squared_to(_points[0])
	for i in range(1, _points.size()):
		var p := Geometry3D.get_closest_point_to_segment(at, _points[i - 1], _points[i])
		var d := at.distance_squared_to(p)
		if d < best_distance:
			best_distance = d
			best = _offsets[i - 1] + _points[i - 1].distance_to(p)
	return best


func point_at(offset: float) -> Vector3:
	var i := _segment(offset)
	return _points[i - 1].lerp(_points[i], _share(i, offset)) if i > 0 else _points[0]


func normal_at(offset: float) -> Vector3:
	var i := _segment(offset)
	return _normals[i - 1].lerp(_normals[i], _share(i, offset)).normalized() if i > 0 else _normals[0]


## Where the rock is behind that point of the rope. The rope itself hangs a little off it.
func rock_at(offset: float) -> Vector3:
	var i := _segment(offset)
	return _rock[i - 1].lerp(_rock[i], _share(i, offset)) if i > 0 else _rock[0]


func tangent_at(offset: float) -> Vector3:
	# Measured over a stretch, so small facets do not make it jitter.
	var ahead := point_at(minf(offset + 0.4, used()))
	var behind := point_at(maxf(offset - 0.4, 0.0))
	return (ahead - behind).normalized()


func distance_to(at: Vector3) -> float:
	return at.distance_to(point_at(nearest_offset(at)))


func _segment(offset: float) -> int:
	if _points.size() < 2:
		return 0
	return clampi(_offsets.bsearch(offset), 1, _points.size() - 1)


func _share(i: int, offset: float) -> float:
	return clampf((offset - _offsets[i - 1]) / maxf(_offsets[i] - _offsets[i - 1], 0.001), 0.0, 1.0)


# --- Looks -----------------------------------------------------------------------

func _add_mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = RopeMesh.material(color)
	node.top_level = true
	add_child(node)
	node.global_transform = Transform3D.IDENTITY
	return node


func _add_post(place_of: Dictionary) -> MeshInstance3D:
	var post := AnchorPost.new()
	post.ledge = place_of.ledge
	post.top_level = true
	add_child(post)
	post.global_transform = place_of.at
	return post


func _add_nail_mesh(at: Vector3, normal: Vector3) -> MeshInstance3D:
	var node := _add_mesh(nail_mesh(), IRON)
	node.global_transform = nail_transform(at, normal, 1.0)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.1
	torus.outer_radius = 0.15
	torus.rings = 12
	torus.ring_segments = 5
	ring.mesh = torus
	ring.material_override = RopeMesh.material(Color(0.62, 0.64, 0.7))
	ring.name = "Ring"
	node.add_child(ring)
	return node


## Turns the ring of a nail so that the rope runs through it, and it hangs in the eye.
func _turn_ring(index: int) -> void:
	if index < 1 or is_anchor(index) or _meshes[index - 1].size() < 2:
		return
	var node: MeshInstance3D = _meshes[index - 1][1]
	var place_of := nail_transform(nails[index - 1].position, nails[index - 1].normal, 1.0)
	var centre := place_of * NAIL_RING
	var up := (place_of * NAIL_EYE - centre).normalized()
	var axis := tangent_at(offset_of(index)).slide(up)
	axis = axis.normalized() if axis.length() > 0.1 else place_of.basis.x
	(node.get_node(^"Ring") as Node3D).global_transform = Transform3D(Basis(up, axis, up.cross(axis)), centre)


## Where the rope goes through the ring of a nail here.
static func ring_of(at: Vector3, normal: Vector3) -> Vector3:
	return nail_transform(at, normal, 1.0) * NAIL_RING


static func nail_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.045
	shaft.bottom_radius = 0.015
	shaft.height = 0.5
	shaft.radial_segments = 6
	shaft.rings = 0
	tool.append_from(shaft, 0, Transform3D(Basis.IDENTITY, Vector3.UP * 0.25))
	var head := CylinderMesh.new()
	head.top_radius = 0.1
	head.bottom_radius = 0.1
	head.height = 0.05
	head.radial_segments = 6
	head.rings = 0
	tool.append_from(head, 0, Transform3D(Basis.IDENTITY, Vector3.UP * 0.5))
	# The eye, under the head.
	var eye := TorusMesh.new()
	eye.inner_radius = 0.045
	eye.outer_radius = 0.095
	eye.rings = 10
	eye.ring_segments = 4
	tool.append_from(eye, 0, Transform3D(Basis(Vector3.BACK, PI / 2), NAIL_EYE))
	return tool.commit()


## `sunk` goes from 0 (just held against the rock) to 1 (driven home).
static func nail_transform(at: Vector3, normal: Vector3, sunk: float) -> Transform3D:
	var up := (normal + Vector3.UP * 0.25).normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var turned := Basis(side, up, side.cross(up))
	return Transform3D(turned, at - up * lerpf(0.05, 0.34, sunk))
