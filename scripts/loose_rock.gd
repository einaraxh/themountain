@tool
class_name LooseRock
extends Node3D
## A weak stretch of the mountain that comes down if the dwarf stays too long or
## strikes badly. Place it against a wall with its blue (Z) arrow pointing out of the
## rock. When the game starts, it cuts its patch out of the rock that is there and fills
## the hole with loose stones that have the shape of the wall. The box shows its size in
## the editor. Only what you see is cut: rays still find the wall as it was.

enum State { SETTLED, FALLING, BARE, GROWING_BACK }

@export var size := Vector2(15.0, 6.0): set = _set_size
@export var shape_seed := 1

@export_group("Instability")
## Seconds on the rock until it comes down by itself.
@export var patience := 60.0
## Added by a glancing blow, a good one and a perfect one. 1 brings it down.
@export var blow_shakes: Array[float] = [0.3, 0.05, 0.0]
## Seconds to settle again once the dwarf has left.
@export var settle_time := 2.0

@export_group("Dust and debris")
## Falls per second on fresh rock, and just before it comes down. This is the only
## warning there is.
@export var first_falls := 0.4
@export var last_falls := 8.0
## This many times as often while the dwarf moves.
@export var moving_falls := 2.5

@export_group("Shifting stones")
## Stones that jump out of place per second, on fresh rock and just before it comes down.
@export var first_shifts := 0.15
@export var last_shifts := 5.0
## How far a stone jumps at most, in metres, and how far it tilts, in degrees.
@export var shift_distance := 0.16
@export var shift_tilt := 7.0

@export_group("Avalanche")
## Extra stones on top of the blocks of the wall itself.
@export var rubble := 60
## Width, in metres, of the stream in the middle, where rock scrapes down along the
## wall and takes ropes with it. Lines to the side of it are safer.
@export var stream := 5.0
## How hard it throws the dwarf outwards.
@export var throw_speed := 9.0
## The kick away from the wall at the start, in metres per second. After that the stones
## slide down an invisible smooth slope that lies over the mountain like shrink wrap.
@export var kick := 6.0
## How steeply that slope runs out over ledges: metres down for each metre out.
@export var wrap_slope := 1.2
## Seconds until the wall starts to grow back, and how long that takes.
@export var bare_time := 9.0
@export var grow_time := 4.0

## How much darker the loose stones are than the rock around them.
const DARKER := 0.16
const CELL := 1.45
const CORNERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
## How deep the hole is behind the stones, in metres.
const HOLE := 0.95
## Rock further than this behind the front of the wall is left alone.
const LAYER := 1.5
## Rays start this far out from the node, and reach this far in.
const RAY_FROM := 5.0
const RAY_REACH := 12.0
const GRAVITY := 20.0
const STONE_LIFE := 5.5
## The shrink wrap: how far it reaches past the sides of the patch and below its middle,
## the distance between its points, and how far it floats above the rock, in metres.
const WRAP_SIDE := 8.0
const WRAP_DOWN := 45.0
const WRAP_STEP := 1.0
const WRAP_GAP := 0.35

var state := State.SETTLED
## 0 is solid, 1 comes down. Only goes back to 0 once the dwarf is off the rock.
var instability := 0.0
## Of its dust and debris.
var rock_color := FacetBuilder.ROCK

var _player: Player
var _time := 0.0
var _next_fall := 0.0
var _next_shift := 0.0
var _dwarf_was := Vector3.ZERO
var _thrown := false
var _rng := RandomNumberGenerator.new()
## Each block and stone: node, home, velocity, spin, wait and whether it scrapes.
var _stones: Array[Dictionary] = []
## The pieces the patch is cut into, seen from the front: a convex outline each, and
## whether it is loose. The others stay part of the mountain.
var _cells: Array[Dictionary] = []
## How far out the shrink wrap is, row by row from the bottom up.
var _wrap := PackedFloat32Array()
var _wrap_size := Vector2i.ZERO
## Straight out from the wall, without up or down.
var _out := Vector3.BACK

static var _all: Array[LooseRock] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		_show_box()
		return
	_all.append(self)
	tree_exiting.connect(func() -> void: _all.erase(self))
	# Rays can only find the wall behind it once the physics has run.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_build()


## The loose rock that a ray hit, if it did.
static func of(hit: Dictionary) -> LooseRock:
	if not hit.is_empty():
		for rock in _all:
			if rock.holds(hit.position):
				return rock
	return null


## Whether the wall has come down here, and there is nothing to hold on to.
static func fallen_at(at: Vector3) -> bool:
	return _all.any(func(rock: LooseRock) -> bool: return rock.state != State.SETTLED and rock.holds(at))


## After the rock of the mountain itself was rebuilt.
static func cut_again() -> void:
	for rock in _all:
		rock._build()


## Whether a point is on one of the loose stones.
func holds(at: Vector3) -> bool:
	var there := to_local(at)
	if absf(there.z) > RAY_FROM or absf(there.x) > size.x or absf(there.y) > size.y:
		return false
	var flat := Vector2(there.x, there.y)
	for cell in _cells:
		if cell.loose and Geometry2D.is_point_in_polygon(flat, cell.outline):
			return true
	return false


# --- Getting unstable ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _stones.is_empty():
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
	_time += delta
	match state:
		State.SETTLED: _settled(delta)
		State.FALLING: _fall(delta)
		State.BARE:
			if _time >= bare_time:
				_go(State.GROWING_BACK)
		State.GROWING_BACK: _grow_back()


func _go(next: State) -> void:
	state = next
	_time = 0.0


func dwarf_is_on_it() -> bool:
	return _player.state in [Player.State.CLIMB, Player.State.SCRIPTED] and holds(_player.global_position)


func _settled(delta: float) -> void:
	var on_it := dwarf_is_on_it()
	var moving := on_it and _player.global_position.distance_to(_dwarf_was) > 0.4 * delta
	_dwarf_was = _player.global_position
	if on_it:
		_loosen(delta / patience)
	else:
		instability = maxf(instability - delta / settle_time, 0.0)
	if state != State.SETTLED:
		return
	_move_stones(on_it, delta)
	if instability <= 0.0:
		return
	_next_shift -= delta * lerpf(first_shifts, last_shifts, pow(instability, 1.4)) * (moving_falls if moving else 1.0)
	if _next_shift <= 0.0 and on_it:
		_next_shift = _rng.randf_range(0.6, 1.4)
		_shift_stone(moving or _rng.randf() < 0.5)
	_next_fall -= delta * lerpf(first_falls, last_falls, pow(instability, 1.4)) * (moving_falls if moving else 1.0)
	while _next_fall <= 0.0:
		_next_fall += _rng.randf_range(0.6, 1.4)
		_crumble(moving or _rng.randf() < 0.5)


## One stone snaps a little out of place, with some dust.
func _shift_stone(near_dwarf: bool) -> void:
	var dwarf := to_local(_player.global_position)
	var choice := {}
	for attempt in 12:
		var stone := _stones[_rng.randi() % _stones.size()]
		if stone.block:
			choice = stone
			if not near_dwarf or (stone.home as Vector3).distance_to(dwarf) < 3.5:
				break
	if choice.is_empty():
		return
	var strength := lerpf(0.25, 1.0, instability)
	var way := Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.8, 0.2), _rng.randf_range(0.2, 1.0))
	choice.shift = way * shift_distance * strength
	choice.tilt = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * deg_to_rad(shift_tilt) * strength
	Effects.dust(_stage(), to_global(choice.home + Vector3.BACK * 0.15), global_basis.z + Vector3.DOWN, 0.5 + instability * 0.6,
			rock_color.lightened(0.35))


## They jump to a new place in a blink, and sink back slowly once the dwarf is gone.
func _move_stones(on_it: bool, delta: float) -> void:
	var share := 1.0 - exp(-(35.0 if on_it else 4.0) * delta)
	for stone in _stones:
		if not stone.block:
			break
		if not on_it:
			stone.shift = Vector3.ZERO
			stone.tilt = Vector3.ZERO
		var node := stone.node as Node3D
		if node.position != stone.home + stone.shift or node.rotation != stone.tilt:
			node.position = node.position.lerp(stone.home + stone.shift, share)
			node.rotation = node.rotation.lerp(stone.tilt, share)
			if node.position.distance_to(stone.home + stone.shift) < 0.0005:
				node.position = stone.home + stone.shift
				node.rotation = stone.tilt


## A blow of the hammer somewhere on it. 0 is a glancing one, 2 a perfect one.
func take_blow(quality: int) -> void:
	if state != State.SETTLED:
		return
	for i: int in [6, 2, 0][quality]:
		_crumble(true)
	for i: int in [4, 1, 0][quality]:
		_shift_stone(true)
	_loosen(blow_shakes[quality])


func _loosen(amount: float) -> void:
	instability = minf(instability + amount, 1.0)
	if instability >= 1.0:
		_come_down()


## Dust and bits of rock fall out, near the dwarf or anywhere on the patch. More and
## bigger ones as it gets worse.
func _crumble(near_dwarf: bool) -> void:
	var at := Vector2(_rng.randf_range(-0.5, 0.5) * size.x, _rng.randf_range(-0.5, 0.5) * size.y)
	if near_dwarf:
		var dwarf := to_local(_player.global_position)
		at = Vector2(dwarf.x + _rng.randf_range(-1.8, 1.8), dwarf.y + _rng.randf_range(-0.9, 1.8))
	var hit := _wall_at(at.x, at.y)
	if hit.is_empty() or not holds(hit.position):
		return
	var from: Vector3 = hit.position + hit.normal * 0.1
	var out: Vector3 = hit.normal + Vector3.DOWN * 0.4
	Effects.dust(_stage(), from, out, 0.8 + instability * 1.2, rock_color.lightened(0.35))
	Effects.burst(_stage(), from, out, 3 + roundi(instability * 7), 1.6, 0.03 + instability * 0.06,
			rock_color.darkened(DARKER), 1.3)


# --- Coming down ---------------------------------------------------------------------

func _come_down() -> void:
	_go(State.FALLING)
	_thrown = false
	_player.hammer.cancel()
	for i in _stones.size():
		var stone := _stones[i]
		var scrapes := i % 2 == 0
		stone.wait = _rng.randf_range(0.0, 0.5) if stone.block else _rng.randf_range(0.0, 1.5)
		stone.scrapes = scrapes
		stone.spin = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
		# Clear of the wall, or it would start inside it.
		stone.at = to_global(stone.home + Vector3.BACK * 0.4)
		# Half of it leaps out into the air. The rest pours into the stream.
		var side: float = -clampf(stone.home.x / (size.x / 2.0), -1.0, 1.0) * 5.0 if scrapes else _rng.randf_range(-1.5, 1.5)
		stone.velocity = global_basis.x * side + Vector3.UP * _rng.randf_range(-1.0, 1.5) \
				+ _out * kick * (_rng.randf_range(0.1, 0.3) if scrapes else _rng.randf_range(0.5, 1.2))
		(stone.node as Node3D).visible = true
	for i in 14:
		var at := to_global(Vector3(_rng.randf_range(-0.5, 0.5) * size.x, _rng.randf_range(-0.5, 0.5) * size.y, 0.8))
		Effects.dust(_stage(), at, global_basis.z + Vector3.DOWN * 0.3, 4.0, rock_color.lightened(0.35))
	Effects.play(_stage(), global_position, Effects.boom(), 0.6, 4.0)
	Effects.play(_stage(), global_position, Effects.rumble(), 1.0, 8.0)
	_player.jolted.emit(1.0)
	var in_it := dwarf_is_on_it()
	# Every rope that lies on it goes with it.
	_break_ropes(holds)
	if in_it:
		_throw_dwarf()


func _throw_dwarf() -> void:
	if _thrown or _player.state in [Player.State.FLY, Player.State.WORK]:
		return
	_thrown = true
	_player.throw_off(_out * throw_speed + Vector3.UP * 3.0)
	_player.check_rope()


func _fall(delta: float) -> void:
	var frame := Engine.get_physics_frames()
	var deadly := PackedVector3Array()
	var moving := false
	for i in _stones.size():
		var stone := _stones[i]
		var node := stone.node as Node3D
		stone.wait -= delta
		if stone.wait > 0.0:
			moving = true
			continue
		if not node.visible:
			continue
		if stone.wait < -STONE_LIFE:
			node.visible = false
			continue
		moving = true
		stone.velocity += Vector3.DOWN * GRAVITY * delta
		if stone.scrapes: # Pours towards the middle, against the wall.
			var x: float = to_local(stone.at).x
			var sideways: float = stone.velocity.dot(global_basis.x)
			stone.velocity += global_basis.x * (clampf(-x, -1.0, 1.0) * 5.0 * float(absf(x) > stream / 2.0) - sideways) * minf(3.0 * delta, 1.0)
			stone.velocity -= global_basis.z * 5.0 * delta
		stone.at += stone.velocity * delta
		var there := to_local(stone.at)
		var surface := _wrap_at(there.x, there.y)
		if there.z < surface:
			there.z = surface
			stone.at = to_global(there)
			var normal := _wrap_normal(there.x, there.y)
			var blow: float = -stone.velocity.dot(normal)
			if blow > 0.0:
				stone.velocity += normal * blow * 1.2
			if blow > 3.0 and i % 5 == 0:
				Effects.play(_stage(), stone.at, Effects.crack(), _rng.randf_range(0.6, 1.2), -6.0)
				Effects.burst(_stage(), stone.at, normal, 8, 3.0, 0.06, rock_color.darkened(DARKER), 0.8)
		node.global_position = stone.at
		node.rotation += stone.spin * delta
		if i % 2 == frame % 2:
			deadly.append(stone.at)
	_player.jolted.emit(clampf(0.75 - _time * 0.2, 0.0, 0.75) if _player.global_position.distance_to(global_position) < 30.0 else 0.0)
	if not deadly.is_empty():
		_break_ropes(func(point: Vector3) -> bool: return _any_near(deadly, point, 0.6))
		if _player.state != Player.State.SCRIPTED and _any_near(deadly, _player.global_position, 0.95):
			_throw_dwarf()
	if not moving:
		_go(State.BARE)


static func _any_near(stones: PackedVector3Array, point: Vector3, reach: float) -> bool:
	for stone in stones:
		if stone.distance_squared_to(point) < reach * reach:
			return true
	return false


## Rope lines and ziplines alike.
func _break_ropes(hits: Callable) -> void:
	var broke := false
	for line: RopeBase in get_tree().get_nodes_in_group(&"rope_bases"):
		if is_instance_valid(line) and line.is_in_group(&"rope_bases") and line.break_where(hits):
			broke = true
			Effects.play(_stage(), line.end_position(), Effects.twang(), 0.7, 4.0)
	for zip: Zipline in get_tree().get_nodes_in_group(&"ziplines"):
		for i in 25:
			if zip.finished and hits.call(zip.point_at(i / 24.0)):
				broke = true
				if _player.zipline == zip:
					_player.throw_off(Vector3.ZERO)
				zip.take_down()
				Effects.play(_stage(), global_position, Effects.twang(), 0.6, 4.0)
				break
	if broke:
		_player.check_rope()


func _grow_back() -> void:
	var share := minf(_time / grow_time, 1.0)
	for i in _stones.size():
		var stone := _stones[i]
		if not stone.block:
			break
		var node := stone.node as Node3D
		# From the bottom up, one after the other.
		var own := clampf(share * 3.0 - 2.0 * (stone.home.y / size.y + 0.5), 0.0, 1.0)
		node.visible = own > 0.0
		node.transform = Transform3D(Basis.from_scale(Vector3.ONE * maxf(own, 0.01)), stone.home)
		stone.shift = Vector3.ZERO
		stone.tilt = Vector3.ZERO
	if share >= 1.0:
		instability = 0.0
		_go(State.SETTLED)


# --- Shrink wrap ---------------------------------------------------------------------

## Feels the mountain with rays, then lays a smooth surface over it that slopes out over
## every ledge below. Stones can only slide on that, so nothing gets stuck.
func _shrink_wrap() -> void:
	var space := get_world_3d().direct_space_state
	var dwarf := get_tree().get_first_node_in_group(&"player") as Player
	var width := ceili((size.x + 2.0 * WRAP_SIDE) / WRAP_STEP) + 1
	var height := ceili((size.y / 2.0 + 2.0 + WRAP_DOWN) / WRAP_STEP) + 1
	_wrap_size = Vector2i(width, height)
	_wrap.resize(width * height)
	var facing := Vector3.ZERO
	for row in height:
		for column in width:
			var x := column * WRAP_STEP - size.x / 2.0 - WRAP_SIDE
			var y := row * WRAP_STEP - WRAP_DOWN
			var from := to_global(Vector3(x, y, 20.0))
			var ray := PhysicsRayQueryParameters3D.create(from, from - global_basis.z * 32.0, 1)
			if dwarf:
				ray.exclude = [dwarf.get_rid()]
			var hit := space.intersect_ray(ray)
			# Where there is no mountain, the wrap lies far behind the wall.
			_wrap[row * width + column] = -12.0 if hit.is_empty() else to_local(hit.position).z
			if not hit.is_empty() and absf(x) < size.x / 2.0 and absf(y) < size.y / 2.0:
				facing += hit.normal
	facing.y = 0.0
	_out = facing.normalized() if facing.length() > 0.1 else global_basis.z

	# Whatever sticks out gets a ramp above it and to both sides.
	for row in range(1, height):
		for column in width:
			_raise(column, row, column, row - 1, WRAP_STEP / wrap_slope)
	for row in height:
		for column in range(1, width):
			_raise(column, row, column - 1, row, WRAP_STEP * 1.5)
		for column in range(width - 2, -1, -1):
			_raise(column, row, column + 1, row, WRAP_STEP * 1.5)
	for i in 2:
		_smooth_wrap()
	for i in _wrap.size():
		_wrap[i] += WRAP_GAP


func _raise(column: int, row: int, from_column: int, from_row: int, less: float) -> void:
	var i := row * _wrap_size.x + column
	_wrap[i] = maxf(_wrap[i], _wrap[from_row * _wrap_size.x + from_column] - less)


## Every point becomes the average of itself and its neighbours, but never sinks.
func _smooth_wrap() -> void:
	var before := _wrap.duplicate()
	for row in _wrap_size.y:
		for column in _wrap_size.x:
			var sum := 0.0
			for y in range(row - 1, row + 2):
				for x in range(column - 1, column + 2):
					sum += before[clampi(y, 0, _wrap_size.y - 1) * _wrap_size.x + clampi(x, 0, _wrap_size.x - 1)]
			var i := row * _wrap_size.x + column
			_wrap[i] = maxf(before[i], sum / 9.0)


## How far out from the node the wrap is at a point of the wall.
func _wrap_at(x: float, y: float) -> float:
	var column := clampf((x + size.x / 2.0 + WRAP_SIDE) / WRAP_STEP, 0.0, _wrap_size.x - 1.001)
	var row := clampf((y + WRAP_DOWN) / WRAP_STEP, 0.0, _wrap_size.y - 1.001)
	var i := int(row) * _wrap_size.x + int(column)
	var low := lerpf(_wrap[i], _wrap[i + 1], fposmod(column, 1.0))
	var high := lerpf(_wrap[i + _wrap_size.x], _wrap[i + _wrap_size.x + 1], fposmod(column, 1.0))
	return lerpf(low, high, fposmod(row, 1.0))


func _wrap_normal(x: float, y: float) -> Vector3:
	var across := _wrap_at(x + 0.5, y) - _wrap_at(x - 0.5, y)
	var upwards := _wrap_at(x, y + 0.5) - _wrap_at(x, y - 0.5)
	return (global_basis * Vector3(-across, -upwards, 1.0)).normalized()


# --- Shapes --------------------------------------------------------------------------

## Cuts the patch out of every rock surface it lies on, and makes the stones and the
## hole behind them.
func _build() -> void:
	for stone in _stones:
		stone.node.free()
	_stones.clear()
	if has_node(^"Hole"):
		get_node(^"Hole").free()
	_rng.seed = shape_seed
	_divide()
	var walls := _walls()
	# Which triangles lie in which cells, wall by wall.
	var cuts: Array[Dictionary] = []
	for wall in walls:
		cuts.append(_find_cuts(wall))
	for i in walls.size():
		_remove_from(walls[i], cuts[i])
	_make_hole()
	for cell in _cells:
		if cell.loose:
			_add_block(cell)
	_add_rubble()
	_shrink_wrap()


## Lays an uneven grid over the patch. The corners and some of the edge are left out,
## which gives it a ragged outline.
func _divide() -> void:
	_cells.clear()
	var columns := maxi(3, roundi(size.x / CELL))
	var rows := maxi(3, roundi(size.y / CELL))
	var grid := {}
	for row in rows + 1:
		for column in columns + 1:
			grid[Vector2i(column, row)] = Vector2(
					(float(column) / columns - 0.5 + _rng.randf_range(-0.36, 0.36) / columns) * size.x,
					(float(row) / rows - 0.5 + _rng.randf_range(-0.36, 0.36) / rows) * size.y)
	for row in rows:
		for column in columns:
			var at_side := column == 0 or column == columns - 1
			var at_end := row == 0 or row == rows - 1
			var left_out := at_side and at_end or (at_side or at_end) and _rng.randf() < 0.22
			var c := PackedVector2Array()
			for step in CORNERS:
				c.append(grid[Vector2i(column, row) + step])
			# Some are split in two, and so are those with a dent.
			if not _bulges(c[0], c[1], c[2]) or not _bulges(c[2], c[3], c[0]):
				_add_cell([c[0], c[1], c[3]], left_out)
				_add_cell([c[1], c[2], c[3]], left_out)
			elif not _bulges(c[1], c[2], c[3]) or not _bulges(c[3], c[0], c[1]) or _rng.randf() < 0.3:
				_add_cell([c[0], c[1], c[2]], left_out)
				_add_cell([c[0], c[2], c[3]], left_out)
			else:
				_add_cell(c, left_out)


static func _bulges(a: Vector2, b: Vector2, c: Vector2) -> bool:
	return (b - a).cross(c - b) > 0.01


## `faces` are the parts of the wall in it: points, normal and colour.
func _add_cell(outline: PackedVector2Array, left_out: bool) -> void:
	var box := Rect2(outline[0], Vector2.ZERO)
	for corner in outline:
		box = box.expand(corner)
	_cells.append({"outline": outline, "box": box, "loose": not left_out, "faces": []})


## The meshes of all rock that the patch lies on.
func _walls() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for cell in _cells:
		var middle: Vector2 = cell.box.get_center()
		var hit := _wall_at(middle.x, middle.y)
		if hit.is_empty() or (hit.collider as Node).name != &"Generated":
			cell.loose = false
			continue
		var mesh := (hit.collider as Node).get_child(0) as MeshInstance3D
		if not mesh in found:
			found.append(mesh)
	return found


## Looks up which triangles of a wall lie in which cells: index of the first corner of
## the triangle, then the cells. Cells with ground to stand on stay solid.
func _find_cuts(wall: MeshInstance3D) -> Dictionary:
	var arrays := wall.mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var here := global_transform.affine_inverse() * wall.global_transform
	var cuts := {}
	for i in range(0, corners.size(), 3):
		var triangle := PackedVector3Array([here * corners[i], here * corners[i + 1], here * corners[i + 2]])
		var normal := (here.basis * normals[i]).normalized()
		var walkable := normal.y > Player.WALKABLE_Y
		var box := AABB(triangle[0], Vector3.ZERO).expand(triangle[1]).expand(triangle[2])
		if normal.z < 0.03 and not walkable or box.position.z > RAY_FROM or box.end.z < RAY_FROM - RAY_REACH:
			continue
		var flat := Rect2(box.position.x, box.position.y, box.size.x, box.size.y).grow(0.001)
		for cell in _cells:
			if not flat.intersects(cell.box):
				continue
			var part := triangle
			for edge in cell.outline.size():
				part = _clip(part, cell.outline[edge], cell.outline[(edge + 1) % cell.outline.size()], 1.0)
			if part.size() < 3:
				continue
			var middle := Vector3.ZERO
			for point in part:
				middle += point / part.size()
			var front := _wall_at(middle.x, middle.y)
			var behind: float = 0.0 if front.is_empty() else to_local(front.position).z - middle.z
			if walkable:
				cell.loose = cell.loose and behind > LAYER * 2.0
			elif behind < LAYER:
				cell.faces.append({"points": part, "normal": normal, "color": colors[i]})
				cuts.get_or_add(i, []).append(cell)
	return cuts


func _remove_from(wall: MeshInstance3D, cuts: Dictionary) -> void:
	var arrays := wall.mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var here := global_transform.affine_inverse() * wall.global_transform
	var back := here.affine_inverse()
	var rest := FacetBuilder.new(0)
	for i in range(0, corners.size(), 3):
		var parts: Array[PackedVector3Array] = [corners.slice(i, i + 3)]
		var cells: Array = cuts.get(i, []).filter(func(cell: Dictionary) -> bool: return cell.loose)
		if not cells.is_empty():
			parts = [here * parts[0]]
			for cell: Dictionary in cells:
				parts = _outside(parts, cell.outline)
			for k in parts.size():
				parts[k] = back * parts[k]
		for part in parts:
			rest.face(part, normals[i], colors[i])
	wall.mesh = rest.to_mesh()


## What is left of some flat pieces after a convex outline is taken out of them.
static func _outside(parts: Array[PackedVector3Array], outline: PackedVector2Array) -> Array[PackedVector3Array]:
	var left: Array[PackedVector3Array] = []
	for part in parts:
		var inside := part
		for edge in outline.size():
			var a := outline[edge]
			var b := outline[(edge + 1) % outline.size()]
			var beyond := _clip(inside, a, b, -1.0)
			if beyond.size() >= 3:
				left.append(beyond)
			inside = _clip(inside, a, b, 1.0)
			if inside.size() < 3:
				break
	return left


## The part of a flat piece on one side of the line from a to b, seen from the front:
## its left side with 1, its right with -1.
static func _clip(piece: PackedVector3Array, a: Vector2, b: Vector2, side: float) -> PackedVector3Array:
	var kept := PackedVector3Array()
	var along := (b - a).normalized() * side
	for i in piece.size():
		var from := piece[i]
		var to := piece[(i + 1) % piece.size()]
		var d := along.cross(Vector2(from.x, from.y) - a)
		var e := along.cross(Vector2(to.x, to.y) - a)
		if d >= 0.0:
			kept.append(from)
		if (d > 0.0 and e < 0.0) or (d < 0.0 and e > 0.0):
			kept.append(from.lerp(to, d / (d - e)))
	return kept


## What the rock wall is like behind a point of the patch, in metres from its middle.
func _wall_at(x: float, y: float) -> Dictionary:
	var from := to_global(Vector3(x, y, RAY_FROM))
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from - global_basis.z * RAY_REACH, 1))


## The rough hole behind the stones. It comes up to the surface at the edge of the patch.
func _make_hole() -> void:
	var rim: Array[PackedVector2Array] = []
	var seen := {}
	for cell in _cells:
		for i in cell.outline.size():
			var a: Vector2 = cell.outline[i]
			var b: Vector2 = cell.outline[(i + 1) % cell.outline.size()]
			var edge := [a, b] if a < b else [b, a]
			seen[edge] = seen.get(edge, 0) + int(cell.loose)
	for edge: Array in seen:
		if seen[edge] == 1:
			rim.append(PackedVector2Array(edge))
	var builder := FacetBuilder.new(shape_seed)
	builder.side_color = FacetBuilder.ROCK.darkened(0.5)
	builder.top_color = builder.side_color
	for cell in _cells:
		if not cell.loose:
			continue
		for face: Dictionary in cell.faces:
			var deep := PackedVector3Array()
			for point: Vector3 in face.points:
				var flat := Vector2(point.x, point.y)
				var to_rim := HOLE
				for edge in rim:
					to_rim = minf(to_rim, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, edge[0], edge[1])))
				# The same roughness for everyone who asks about the same spot.
				var rough := 0.75 + 0.5 * absf(sin(snappedf(point.x, 0.01) * 12.9 + snappedf(point.y, 0.01) * 78.2))
				deep.append(point + Vector3.FORWARD * minf(to_rim * 2.0, HOLE) * rough)
			for i in range(1, deep.size() - 1):
				builder.tri(deep[0], deep[i], deep[i + 1], Vector3.BACK)
	var hole := MeshInstance3D.new()
	hole.name = "Hole"
	hole.mesh = builder.to_mesh()
	hole.material_override = builder.material()
	# It lies inside the rock that rays find, so its light is worked out in front of it.
	hole.set_meta(&"light_from", global_basis.z * 1.3)
	add_child(hole)


## One stone: its front is the piece of wall that was cut out, only darker. It narrows
## towards the back.
func _add_block(cell: Dictionary) -> void:
	var middle := Vector3.ZERO
	var count := 0
	for face: Dictionary in cell.faces:
		for point: Vector3 in face.points:
			middle += point
			count += 1
	if count == 0:
		return
	middle /= count
	var builder := FacetBuilder.new(_rng.randi())
	builder.side_color = FacetBuilder.ROCK.darkened(0.35)
	builder.top_color = builder.side_color
	var tone := DARKER + _rng.randf_range(-0.04, 0.06)
	var inward := Vector3.FORWARD * _rng.randf_range(0.4, 0.75)
	# Just small enough to leave a thin crack.
	var front := func(point: Vector3) -> Vector3: return (point - middle) * 0.975
	var back := func(point: Vector3) -> Vector3: return (point - middle) * 0.72 + inward
	for face: Dictionary in cell.faces:
		var points: PackedVector3Array = face.points
		var near := PackedVector3Array()
		var far := PackedVector3Array()
		for point in points:
			near.append(front.call(point))
			far.append(back.call(point))
		builder.face(near, face.normal, (face.color as Color).darkened(tone))
		far.reverse()
		builder.face(far, -face.normal, builder.side_color)
		for i in points.size():
			var p := points[i]
			var q := points[(i + 1) % points.size()]
			for k in cell.outline.size():
				var a: Vector2 = cell.outline[k]
				var along: Vector2 = (cell.outline[(k + 1) % cell.outline.size()] - a).normalized()
				if absf(along.cross(Vector2(p.x, p.y) - a)) < 0.002 and absf(along.cross(Vector2(q.x, q.y) - a)) < 0.002:
					builder.quad(front.call(p), front.call(q), back.call(q), back.call(p), Vector3(along.y, -along.x, 0.0))
					break
	_add_stone(builder.to_mesh(), middle, true).material_override = builder.material()


func _add_rubble() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = FacetBuilder.ROCK.darkened(DARKER)
	paint.roughness = 1.0
	var shapes: Array[Mesh] = []
	for i in 4:
		var stone := SphereMesh.new()
		stone.radial_segments = 5
		stone.rings = 2
		stone.radius = 0.16 + 0.07 * i
		stone.height = stone.radius * 1.5
		shapes.append(stone)
	var blocks := _stones.size()
	for i in rubble if blocks > 0 else 0:
		# Just in front of one of the blocks, or it would start inside the wall.
		var home: Vector3 = _stones[_rng.randi() % blocks].home
		home += Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.6), 0.4)
		_add_stone(shapes[i % 4], home, false).material_override = paint


func _add_stone(mesh: Mesh, home: Vector3, block: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Stone%d" % _stones.size() # The same every time, to find its baked light again.
	node.mesh = mesh
	node.position = home
	node.visible = block
	# Its back sits inside the rock, but has to look right in the open too.
	node.set_meta(&"light_from", global_basis.z * 0.9)
	add_child(node)
	_stones.append({"node": node, "home": home, "block": block, "velocity": Vector3.ZERO, "spin": Vector3.ZERO,
			"wait": 0.0, "scrapes": false, "at": Vector3.ZERO, "shift": Vector3.ZERO, "tilt": Vector3.ZERO})
	return node


func _stage() -> Node3D:
	return _player.get_parent() as Node3D


func _set_size(v: Vector2) -> void:
	size = v
	if Engine.is_editor_hint() and is_node_ready():
		_show_box()


func _show_box() -> void:
	var box := get_node_or_null(^"Box") as MeshInstance3D
	if box == null:
		box = MeshInstance3D.new()
		box.name = "Box"
		box.mesh = BoxMesh.new()
		box.material_override = RopeMesh.material(Color(1.0, 0.6, 0.3, 0.3), true)
		add_child(box, false, Node.INTERNAL_MODE_BACK)
	(box.mesh as BoxMesh).size = Vector3(size.x, size.y, 3.0)
