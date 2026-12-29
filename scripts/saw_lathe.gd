@tool
class_name SawLathe
extends Node3D
## The wood on the lathe, as many thin slices with a radius each. It lies along X, with its
## middle at this node, and the tool comes from +Z. A template inside the machine stops the tool
## at the finished shape, so nothing can be spoiled.

const S := preload("res://scripts/saw_shapes.gd")
const SLICES := 50
const LONG := S.STUMP
const THIN := LONG / SLICES
## Half the width of the tool, and how round its tip is.
const NOSE := 0.07
const ROUND := 4.0
## Close enough to the finished shape.
const DONE := 0.03
## How much wood goes in a second at the very most.
const RATE := 0.125
## So far ahead of the tool his hand has to be for a pressure of 1, and at the most.
const LEAD := 0.17
const FARTHEST := 0.32
## The tool through the air, in metres a second.
const FAST := 3.0

## Where the tip of the tool is: along the wood, and out from its middle.
var tip := Vector2(0.75, 1.05)
## Where the hand wants it.
var hand := tip
var pressure := 0.0
var spin := 0.0

var _wood := PackedFloat32Array()
var _goal := PackedFloat32Array()
## Where the tool has to be to get that far in: beside the rim that is a little away from it.
var _from := PackedFloat32Array()
var _bark := 0.0
var _mesh := MultiMesh.new()
var _turning := Node3D.new()
var _shown := MultiMeshInstance3D.new()


func _ready() -> void:
	var stand := Node3D.new()
	stand.basis = S.ALONG_X
	add_child(stand)
	stand.add_child(_turning)
	var outline := PackedFloat32Array()
	outline.resize(14)
	outline.fill(1.0)
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.use_colors = true
	_mesh.mesh = S.ring(outline, 0.0, THIN)
	_mesh.instance_count = SLICES
	var matte := StandardMaterial3D.new()
	matte.vertex_color_use_as_albedo = true
	matte.vertex_color_is_srgb = true
	matte.roughness = 1.0
	matte.metallic_specular = 0.0
	_shown.multimesh = _mesh
	_shown.material_override = matte
	_shown.custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
	_shown.set_meta(&"no_look", true)
	_turning.add_child(_shown)
	hide()


func load_wood(radius: float, goods: Dictionary) -> void:
	_bark = radius
	_wood.resize(SLICES)
	_wood.fill(radius)
	_goal.resize(SLICES)
	_from.resize(SLICES)
	var wish := PackedFloat32Array()
	for i in SLICES:
		wish.append(goods.tip if absf(_along(i)) <= goods.rim else goods.core)
	# The tool is round and has a width, so it can't get all the way into a corner.
	_goal.fill(9.0)
	for i in SLICES:
		var stop := _stop(wish, _along(i))
		for k in _under(_along(i)):
			var depth := stop + _rounding(_along(k) - _along(i))
			if depth < _goal[k]:
				_goal[k] = depth
				_from[k] = _along(i)
	tip = Vector2(0.7, radius + 0.2)
	hand = tip
	pressure = 0.0
	_draw_wood()
	show()


## One moment of work. Returns how much wood went.
func work(strain: SawStrain, delta: float) -> float:
	hand.x = clampf(hand.x, -LONG * 0.62, LONG * 0.72)
	hand.y = clampf(hand.y, 0.1, 1.15)
	hand = tip + (hand - tip).limit_length(FARTHEST)
	pressure = (hand - tip).length() / LEAD
	var may := RATE * strain.bite(pressure) * delta
	var left := may
	tip.y = move_toward(tip.y, maxf(hand.y, tip.y), FAST * delta)
	# Along the wood, in small steps, as far as what is in the way can be cut.
	var free := FAST * delta
	while free > 0.0 and tip.x != hand.x and left > 0.0:
		var next := Vector2(move_toward(tip.x, hand.x, minf(THIN * 0.5, free)), tip.y)
		next.y = maxf(next.y, _stop(_goal, next.x))
		free -= THIN * 0.5
		var gone := _cut(next, left)
		left -= gone
		if left <= 0.0:
			break
		tip = next
	# And into it.
	var deepest := maxf(maxf(hand.y, _stop(_goal, tip.x)), tip.y - FAST * delta)
	if deepest < tip.y and left > 0.0:
		if _would_take(Vector2(tip.x, deepest)) > left:
			var high := tip.y
			for i in 9:
				var middle := (deepest + high) / 2.0
				if _would_take(Vector2(tip.x, middle)) > left:
					deepest = middle
				else:
					high = middle
			tip.y = high
			_cut(tip, left)
			left = 0.0
		else:
			tip.y = deepest
			left -= _cut(tip, left)
	# A thin shaving is easy, however far away the hand is.
	strain.step(pressure * ((may - left) / may if may > 0.0 else 0.0), delta)
	return may - left


func is_done() -> bool:
	for i in SLICES:
		if _wood[i] - _goal[i] > DONE:
			return false
	return true


## The last bit of bark and all the small grooves.
func smooth() -> void:
	_wood = _goal.duplicate()
	_draw_wood()


## Where to put the tool next, for somebody who works by himself.
func thickest() -> float:
	var most := -9.0
	var place := tip.x
	for i in SLICES:
		var left := _wood[i] - _goal[i]
		if left <= DONE * 0.8:
			continue
		# From one end to the other rather than here and there.
		left -= 0.4 * absf(_along(i) - tip.x)
		if left > most:
			most = left
			place = _from[i]
	return place


## Far enough out to be moved along without touching anything.
func clear() -> float:
	return _bark + 0.04


func turn_by(angle: float) -> void:
	spin = fposmod(spin + angle, TAU)
	_turning.rotation.y = spin


func _along(slice: int) -> float:
	return (slice + 0.5) * THIN - LONG / 2.0


func _rounding(away: float) -> float:
	return away * away * ROUND


## The slices that the tool covers.
func _under(x: float) -> Array:
	return range(maxi(ceili((x - NOSE + LONG / 2.0) / THIN - 0.5), 0), mini(floori((x + NOSE + LONG / 2.0) / THIN - 0.5), SLICES - 1) + 1)


## How far in the tool gets at a place before some part of it touches that shape.
func _stop(shape: PackedFloat32Array, x: float) -> float:
	var out := 0.1
	for i: int in _under(x):
		out = maxf(out, shape[i] - _rounding(_along(i) - x))
	return out


func _would_take(at: Vector2) -> float:
	var gone := 0.0
	for i: int in _under(at.x):
		var left := at.y + _rounding(_along(i) - at.x)
		if left < _wood[i]:
			gone += (_wood[i] * _wood[i] - left * left) * THIN
	return gone


## Takes what is in the way of the tool there, or a part of it if that is more than `most`.
func _cut(at: Vector2, most: float) -> float:
	var gone := _would_take(at)
	if gone == 0.0:
		return 0.0
	var share := minf(most / gone, 1.0)
	for i: int in _under(at.x):
		var left := at.y + _rounding(_along(i) - at.x)
		if left < _wood[i]:
			_wood[i] = sqrt(lerpf(_wood[i] * _wood[i], left * left, share))
			_draw_slice(i)
	return gone * share


func _draw_wood() -> void:
	for i in SLICES:
		_draw_slice(i)


## Bark, then dark wood, and pale where it is finished.
func _draw_slice(i: int) -> void:
	_mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(_wood[i], 1.0, _wood[i])), Vector3(0, _along(i), 0)))
	var color := S.HEART.darkened(0.12 * (i % 2))
	if _wood[i] - _goal[i] <= DONE:
		color = S.PALE
	elif _wood[i] > _bark - 0.012:
		color = S.BARK
	_mesh.set_instance_color(i, color)
