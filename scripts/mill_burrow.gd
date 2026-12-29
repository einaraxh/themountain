class_name MillBurrow
extends Node3D
## A hole that large spiders come out of until something heavy lies over it. Beside each one
## something does: a rack of logs, held by a wedge, or what hangs from the crane, held by a
## rope. A few strokes of the axe, and it comes down.

signal covered(burrow: MillBurrow)

const RADIUS := 1.7

## From here to what is to be cut. With `hanging` the load comes from above, and the cut
## place is the rope's; otherwise logs roll in from a rack that stands `rack` away.
var hanging := false
var cut_at := Vector3.ZERO
var rack := Vector3.ZERO
## How much a stroke of the axe does here.
var stroke := 1

var hold: Choppable
var is_covered := false
## Seconds until the next one may come out.
var rest := 0.0
var _logs: Array[Node3D] = []
var _rope: Node3D
var _lid := StaticBody3D.new()


func _ready() -> void:
	var hole := TileBuilder.new(9)
	hole.use(TilePaint.PLAIN, Color(0.06, 0.06, 0.08))
	hole.turned([Vector2(0.14, RADIUS), Vector2(0.10, 0.0)], 11)
	hole.use(TilePaint.DARK_ROCK)
	for i in 11:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 11.0)
		hole.stone(out * (RADIUS + 0.2) + Vector3.UP * 0.08, Vector3(0.7, 0.3 + 0.12 * (i % 3), 0.55), 7)
	hole.use(TilePaint.PLAIN, MillEgg.WEB * 2.4)
	for i in 7:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0)
		hole.rope(out * (RADIUS + 0.6) + Vector3.UP * 0.5, out.rotated(Vector3.UP, 2.6) * (RADIUS + 0.4) + Vector3.UP * 0.45, 0.025, 0.2, 3)
	add_child(MillEgg.show_mesh(hole))
	var shape := CollisionShape3D.new()
	var lid := CylinderShape3D.new()
	lid.radius = RADIUS
	lid.height = 0.9
	shape.shape = lid
	shape.position.y = 0.45
	_lid.collision_layer = 0
	_lid.add_child(shape)
	add_child(_lid)
	hold = Choppable.new()
	hold.full_health = stroke * 3
	hold.position = cut_at
	add_child(hold)
	if hanging:
		_hang()
	else:
		_stack()
	hold.cut.connect(func(_from: Vector3) -> void: _come_down())


## Turned so that its +Z looks from the rack at the hole.
static func facing(from: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(-from.x, -from.z))


static func trunk(number: int) -> Node3D:
	return TileKit.piece(func(works: ConceptWorks) -> void: works.rack_log(), Node3D.new(), number)


func _stack() -> void:
	var turned_to := facing(rack)
	var frame := TileKit.piece(func(works: ConceptWorks) -> void: works.rack())
	frame.transform = Transform3D(turned_to, rack)
	add_child(frame)
	for i in 6:
		var one := trunk(i + 1)
		one.transform = Transform3D(turned_to, rack + turned_to * ConceptWorks.rack_place(i))
		add_child(one)
		_logs.append(one)


func _hang() -> void:
	var load := Node3D.new()
	load.position.y = 5.4
	add_child(load)
	for i in 5:
		var one := trunk(i + 40)
		one.position = Vector3(0, 0.54 if i >= 3 else 0.0, [-0.62, 0.0, 0.62, -0.31, 0.31][i])
		load.add_child(one)
	_logs.append(load)
	var tip := MillYard.crane_tip() - position
	var ropes := TileBuilder.new(14)
	ropes.use(TilePaint.ROPE)
	ropes.rope(tip, Vector3(0, 6.9, 0), 0.06)
	for x: float in [-1.1, 1.1]:
		ropes.rope(Vector3(0, 6.9, 0), Vector3(x, 5.6, 0), 0.05)
	_rope = MillEgg.show_mesh(ropes)
	add_child(_rope)
	var stay := TileBuilder.new(15)
	stay.use(TilePaint.RED)
	stay.timber(Vector3(0, -0.3, 0), Vector3(0, 0.95, 0), 0.3)
	stay.use(TilePaint.ROPE)
	stay.rope(Vector3(0, 0.85, 0), MillYard.CRANE + Vector3(0, 5.9, 0) - position - cut_at, 0.05)
	hold.add_child(MillEgg.show_mesh(stay))


## Whether it is done to it now, or was before.
func _come_down(quietly := false) -> void:
	if is_covered:
		return
	is_covered = true
	_lid.collision_layer = 4
	hold.visible = false
	if _rope:
		_rope.visible = false
	var stage := get_parent() as Node3D
	var land := func(loud: float) -> void:
		Effects.dust(stage, global_position + Vector3.UP * 0.3, Vector3.UP, 1.1, Color(0.62, 0.56, 0.46))
		Effects.play(stage, global_position, DuelSounds.thud(), 0.7, loud)
	if hanging:
		if quietly:
			_logs[0].position.y = 0.5
		else:
			var drop := create_tween()
			drop.tween_property(_logs[0], "position:y", 0.5, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			drop.tween_callback(land.bind(6.0))
	else:
		for i in _logs.size():
			var one := _logs[i]
			var goal := facing(rack) * Vector3(0, 0.45 + (0.52 if i >= 4 else 0.0), [-1.15, -0.38, 0.38, 1.15, -0.4, 0.4][i])
			if quietly:
				one.position = goal
				continue
			var way := create_tween()
			way.tween_interval(0.12 * i)
			way.tween_property(one, "position", goal, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			way.parallel().tween_property(one.get_child(0), "rotation:x", TAU, 0.6)
			way.tween_callback(land.bind(0.0))
	if not quietly:
		covered.emit(self)


func cover_quietly() -> void:
	hold.health = 0
	hold.remove_from_group(&"choppable")
	_come_down(true)


func offer_itself(yes: bool) -> void:
	if yes and not is_covered:
		hold.add_to_group(&"choppable")
	else:
		hold.remove_from_group(&"choppable")
