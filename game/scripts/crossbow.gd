class_name Crossbow
extends Shotgun
## Made from scrap, and it shows: a short reach and a long time to wind up. But a spider
## with a wall behind it stays there. With his son on his back it goes faster, for he hands
## him the bolts.

@export var alone_time := 3.4
@export var helped_time := 1.7
## How far behind it the wall may be.
@export var pin_reach := 5.0

## How much it counts that an enemy is above or below the middle of the view, compared with
## how far to the side it is.
@export var height_counts := 0.6

const STEEPEST := 50.0

var _bolt: MeshInstance3D
var _level_turn := aim_turn


func _init() -> void:
	title = "Crossbow"
	shot_range = 10.0
	damage = 15
	knockback = 7.0
	recoil = 1.2
	air_recoil = 1.5
	air_lift = 0.5
	view_kick = 0.8
	ammo_name = BasinGoods.BOLTS
	capacity = 1
	start_ammo = 0
	max_ammo = BasinGoods.MOST[BasinGoods.BOLTS]
	reload_time = alone_time
	shot_interval = 0.5
	var end := Marker3D.new()
	end.name = "Muzzle"
	end.position = Vector3(0, 0.05, -0.62)
	add_child(end)
	add_child(_looks())
	_bolt = _new_bolt()
	_bolt.position = Vector3(0, 0.07, -0.28)
	add_child(_bolt)


## What it looks like, and the bolt that lies in it.
func _looks() -> Node3D:
	return model()


func _new_bolt() -> MeshInstance3D:
	return BasinBuilder.new(1).use(BasinPaint.WOOD, BasinBuildings.PLANK).part_of_bolt()


static func model() -> Node3D:
	var node := Node3D.new()
	var made := BasinBuilder.new(2).use(BasinPaint.WOOD, Color(0.46, 0.30, 0.19))
	made.box(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.12)), Vector3(0.09, 0.09, 0.95))
	made.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.07, 0.3)), Vector3(0.08, 0.16, 0.26))
	made.use(BasinPaint.PALE, BasinGoods.RUST.lerp(BasinGoods.STEEL, 0.45))
	for side: float in [-1.0, 1.0]:
		made.beam(Vector3(0, 0.03, -0.52), Vector3(side * 0.27, 0.03, -0.46), 0.07, 0.05)
		made.beam(Vector3(side * 0.27, 0.03, -0.46), Vector3(side * 0.44, 0.03, -0.3), 0.06, 0.04)
		made.use(BasinPaint.PALE, Color(0.85, 0.80, 0.68))
		made.beam(Vector3(side * 0.43, 0.04, -0.3), Vector3(0, 0.05, -0.12), 0.02)
		made.use(BasinPaint.PALE, BasinGoods.RUST.lerp(BasinGoods.STEEL, 0.45))
	made.beam(Vector3(-0.1, -0.02, 0.05), Vector3(0.1, -0.02, 0.05), 0.05)
	var part := MeshInstance3D.new()
	part.mesh = made.to_mesh()
	part.material_override = made.material()
	node.add_child(part)
	return node


func _physics_process(delta: float) -> void:
	if _reload_left <= 0.0:
		reload_time = helped_time if player.son.state == Son.State.CARRIED else alone_time
	# He points it up or down at whatever he is aiming at.
	var steep := 0.0
	if is_instance_valid(_watched) and not _watched.is_queued_for_deletion():
		var to := _watched.global_position + Vector3.UP * 0.35 - player.global_position
		steep = clampf(rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length())), -STEEPEST, STEEPEST)
	aim_turn.x = lerpf(aim_turn.x, _level_turn.x + steep, 1.0 - exp(-14.0 * delta))
	super(delta)
	_bolt.visible = rounds > 0


## Like the shotgun, but with several enemies in the same direction it takes the one at the
## height he looks at. One high up on a ledge or a wall is found without looking up.
func _pick() -> Node3D:
	var camera := get_viewport().get_camera_3d()
	var view := _view_direction()
	var looks := rad_to_deg(asin(clampf(-camera.global_basis.z.y, -1.0, 1.0)))
	var best: Node3D = null
	var best_rank := INF
	for enemy in _enemies_in_range():
		var to := enemy.global_position + Vector3.UP * 0.35 - camera.global_position
		var level := to * Vector3(1, 0, 1)
		var aside := rad_to_deg(level.angle_to(view))
		var from_him := (enemy.global_position - player.global_position) * Vector3(1, 0, 1)
		if aside > lock_angle / 2.0 or from_him.dot(view) < 0.0:
			continue
		var above := absf(rad_to_deg(atan2(to.y, level.length())) - looks)
		var rank := aside + above * height_counts - (stickiness if enemy == _watched else 0.0)
		if rank < best_rank and _clear_path(enemy):
			best_rank = rank
			best = enemy
	return best


## From his eyes as well as his chest, and to its back as well as its middle: the edge of
## the ledge it sits on doesn't hide it.
func _clear_path(enemy: Node3D) -> bool:
	if super(enemy):
		return true
	var space := get_world_3d().direct_space_state
	for high: float in [0.8, 1.3]:
		var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.6, enemy.global_position + Vector3.UP * high, ROCK | TIMBER, [player.get_rid()])
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or enemy.is_ancestor_of(hit.collider):
			return true
	return false


func _shoot() -> void:
	var forward := aim_direction()
	_kick_back(forward)
	var stage := player.get_parent() as Node3D
	var from := muzzle.global_position
	var end := target.global_position + Vector3.UP * 0.35 if target else _aimed_at()
	Effects.play(stage, from, Effects.twang(), 1.5, 2.0)
	Effects.play(stage, from, Effects.swish(), 1.6)
	var struck := target
	target = null
	var bolt := _new_bolt()
	stage.add_child(bolt)
	var way := (end - from).normalized()
	bolt.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), from)
	var flight := create_tween()
	flight.tween_property(bolt, "global_position", end - way * 0.25, from.distance_to(end) / 55.0)
	if struck == null:
		flight.tween_callback(Effects.play.bind(stage, end, Effects.crack(), 1.6, -4.0))
	flight.tween_interval(12.0)
	flight.tween_callback(bolt.queue_free)
	if struck:
		if _pin(struck, way, bolt, flight):
			_shot_hits.append(struck)
		else:
			_hit(struck, Splatter.Kind.CHOP)


## Nails it to whatever is behind it, if the shot kills it.
func _pin(struck: Node3D, way: Vector3, bolt: Node3D, flight: Tween) -> bool:
	var spider := struck as Spider
	if spider == null or spider.health > damage:
		return false
	var from := spider.global_position + Vector3.UP * 0.35
	var level := (way * Vector3(1, 0, 1)).normalized()
	var ray := PhysicsRayQueryParameters3D.create(from, from + level * pin_reach, ROCK | TIMBER, [player.get_rid(), spider.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.normal.y) > 0.6:
		return false
	flight.kill()
	bolt.global_transform = Transform3D(Basis.looking_at(level, Vector3.UP), hit.position - level * 0.3)
	var stay := bolt.create_tween()
	stay.tween_interval(16.0)
	stay.tween_callback(bolt.queue_free)
	spider.pin(hit.position, hit.normal)
	return true
