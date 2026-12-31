class_name MillEgg
extends Choppable
## A spider egg as tall as he is. One stroke breaks it. A green one is full of acid: hit, it
## swells for a moment and then bursts, and that costs him more than half his health if he
## stands beside it. It eats spiders and other eggs just as well.

signal broke(egg: MillEgg)

const SHELL := Color(0.98, 0.86, 0.72)
const GREEN := Color(0.66, 0.90, 0.16)
const WEB := Color(0.90, 0.92, 0.94)

## Seconds from the blow until it bursts, how far it reaches, and what it costs him.
const FUSE := 0.75
const SPLASH := 3.3
const BURN := 36.0

static var _skin: ShaderMaterial

var toxic := false
var number := 0
## Whoever breaks it. Without him nothing is hurt.
var player: Player
var _solid := StaticBody3D.new()
var _fuse := -1.0
var _time := randf() * 9.0


func _ready() -> void:
	full_health = 1
	soft = true
	chips = GREEN if toxic else SHELL
	super()
	offer_itself(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = number + 3
	var tall := rng.randf_range(1.35, 1.7) * (1.1 if toxic else 1.0)
	var fat := tall * (0.44 if toxic else 0.38)
	extra_height = tall - 0.9
	var shell := TileBuilder.new(number + 1)
	shell.wobble = 0.03
	# Its material is plain, and the colour does the work.
	var color := chips * 2.0
	shell.use(TilePaint.PLAIN, Color(color.r, color.g, color.b))
	shell.turned([Vector2(-0.1, fat * 0.6), Vector2(tall * 0.18, fat * 0.93), Vector2(tall * 0.42, fat), Vector2(tall * 0.72, fat * 0.72), Vector2(tall * 0.93, fat * 0.32), Vector2(tall, 0.0)], 9)
	if toxic:
		shell.use(TilePaint.PLAIN, Color(0.75, 1.0, 0.2))
		for i in 7:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0)
			shell.stone(out * fat * 0.9 + Vector3.UP * tall * (0.22 + 0.2 * (i % 3)), Vector3.ONE * 0.15, 6)
	shaky = Node3D.new()
	add_child(shaky)
	shaky.rotation = Vector3(rng.randf_range(-0.14, 0.14), rng.randf() * TAU, rng.randf_range(-0.14, 0.14))
	var skin := show_mesh(shell)
	skin.material_override = _bright()
	shaky.add_child(skin)
	var threads := TileBuilder.new(number + 50)
	threads.use(TilePaint.PLAIN, WEB * 2.4)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0 + rng.randf() * 0.6)
		threads.rope(out * fat * 0.7 + Vector3.UP * tall * 0.5, out * (fat + rng.randf_range(0.5, 1.1)) + Vector3.UP * 0.03, 0.025)
	add_child(show_mesh(threads))
	if toxic:
		add_child(MillAcid.puddle(fat + 0.7, number))
	var shape := CollisionShape3D.new()
	var body := CylinderShape3D.new()
	body.radius = fat * 0.85
	body.height = tall
	shape.shape = body
	shape.position.y = tall / 2.0
	_solid.collision_layer = 4
	_solid.add_child(shape)
	add_child(_solid)


## The paint of everything else, but lighter, so that eggs show from afar.
static func _bright() -> ShaderMaterial:
	if _skin == null:
		_skin = TilePaint.surface().duplicate()
		_skin.set_shader_parameter(&"brightness", 2.1)
	return _skin


static func show_mesh(from: TileBuilder) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = from.to_mesh()
	part.material_override = TilePaint.surface()
	return part


## The axe goes for what is nearest, so eggs step aside while a spider is on him. Only the
## green ones are marked for the crossbow.
func offer_itself(yes: bool) -> void:
	var group := &"enemies" if toxic else &"choppable"
	remove_from_group(&"choppable")
	if yes and health > 0 and _fuse < 0.0:
		add_to_group(group)
	else:
		remove_from_group(group)


func is_whole() -> bool:
	return health > 0


func _process(delta: float) -> void:
	_time += delta
	if _fuse >= 0.0:
		return
	var beat := 1.0 + 0.025 * sin(_time * (3.4 if toxic else 2.0))
	shaky.scale = Vector3(beat, 2.0 - beat, beat)


func _physics_process(delta: float) -> void:
	if _fuse < 0.0:
		return
	_fuse += delta
	var share := _fuse / FUSE
	shaky.scale = Vector3.ONE * (1.0 + 0.45 * share) + Vector3(1, -0.6, 1) * 0.06 * sin(_fuse * 60.0)
	if share >= 1.0:
		_burst()


func take_hit(from: Vector3, _damage: int, _knockback: float, _swing := 0.0, _kind := 0) -> void:
	if health <= 0 or _fuse >= 0.0:
		return
	if toxic:
		_fuse = 0.0
		offer_itself(false)
		Effects.play(get_parent() as Node3D, global_position, DuelSounds.hiss(), 0.7, 4.0)
		return
	var stage := get_parent() as Node3D
	var at := global_position + Vector3.UP * 0.7
	for color: Color in [SHELL, SHELL.darkened(0.25), Color(0.80, 0.86, 0.56)]:
		Effects.burst(stage, at, at - from + Vector3.UP, 14, 4.6, 0.11, color, 0.9)
	Effects.play(stage, at, Effects.crack(), 1.25, 1.0)
	Effects.play(stage, at, Effects.splat(), 1.1, 0.0)
	_gone()


func take_blast(from: Vector3, _kind := 0, _swing := 0.0) -> void:
	take_hit(from, 1, 0.0)


func _burst() -> void:
	var acid := MillAcid.new()
	acid.player = player
	acid.position = position
	get_parent().add_child(acid)
	_gone()


func _gone() -> void:
	vanish()
	broke.emit(self)


## Without a sound, as in a saved game. Some threads stay where it was.
func vanish() -> void:
	health = 0
	_fuse = -1.0
	offer_itself(false)
	visible = false
	set_process(false)
	set_physics_process(false)
	_solid.collision_layer = 0
