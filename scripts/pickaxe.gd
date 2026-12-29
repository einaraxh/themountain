class_name Pickaxe
extends Tool
## Breaks heavy blocks out of a vein. The blow lands halfway through the swing. Hold
## the button to keep going.

@export var reach := 2.3
@export var swing_time := 0.62
## When in the swing the point meets the rock, as a share of it.
@export_range(0.1, 0.9) var lands_at := 0.42

var _since := 100.0
var _landed := true

@onready var _rest := transform


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fire"):
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		swing()


func swing() -> void:
	if _since < swing_time or player.busy or player.state != Player.State.GROUND:
		return
	_since = 0.0
	_landed = false
	var vein := nearest_vein()
	if vein:
		player.turn_towards(vein.global_position)
	else:
		player.visual.rotation.y = player.camera_yaw
	Effects.play(player.get_parent(), player.global_position, Effects.swish(), 0.75, -8.0)


func _physics_process(delta: float) -> void:
	_since += delta
	if not equipped:
		return
	var vein := nearest_vein()
	prompt = "Click: mine the %s" % Cargo.NAMES[vein.kind] if vein and vein.left > 0 else ""
	if not _landed and _since >= swing_time * lands_at:
		_landed = true
		_land(vein)
	if Input.is_action_pressed(&"fire") and _since >= swing_time and _since < swing_time + 0.2:
		swing()


func _land(vein: Vein) -> void:
	if vein:
		vein.strike(player)
		return
	# Bare rock: sparks, and nothing to show for it.
	var ahead := -player.visual.global_basis.z
	var hit := player.probe(player.global_position, ahead * 1.6)
	if not hit.is_empty():
		Effects.burst(player.get_parent(), hit.position, hit.normal, 5, 3.0, 0.025, Color(0.8, 0.84, 0.92), 0.3)
		Effects.play(player.get_parent(), hit.position, Effects.clang(), 1.5, -10.0)


func nearest_vein() -> Vein:
	var best: Vein = null
	var nearest := reach
	for vein: Vein in get_tree().get_nodes_in_group(&"veins"):
		var to := vein.global_position - player.global_position
		var distance := Vector2(to.x, to.z).length()
		if distance < nearest + vein.radius and absf(to.y) < 2.0 and vein.left > 0:
			nearest = distance - vein.radius
			best = vein
	return best


## Up behind his shoulder, down hard, and slowly back.
func _process(_delta: float) -> void:
	var share := clampf(_since / swing_time, 0.0, 1.0)
	var lift := smoothstep(0.0, lands_at * 0.6, share) * (1.0 - smoothstep(lands_at * 0.65, lands_at, share))
	var down := smoothstep(lands_at * 0.65, lands_at, share) * (1.0 - smoothstep(0.6, 1.0, share))
	if equipped:
		transform = Transform3D(Basis(Vector3.RIGHT, lift * 0.9 - down * 1.5), _rest.origin + Vector3(-0.2 * down, 0.35 * lift, -0.25 * down))
