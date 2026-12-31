class_name LanternTool
extends Tool
## A lantern the dwarf holds up in front of him. On the wall, where he needs both hands, it
## hangs from his belt and still shines.
##
## The painted looks have no moving lights of their own, so there the lantern tells the
## shaders where it is. The other looks get a normal light.

@export var light_color := Color(1.0, 0.66, 0.32)
@export var light_energy := 2.0
## How far it shines, in metres.
@export var light_range := 11.0
## The same for the normal light, which fades in another way.
@export var plain_energy := 2.6

@export_group("Holding")
## Where his fist is, seen from his middle.
@export var hold_at := Vector3(0.74, 0.36, -0.26)
## Where the ring hangs on his belt while he climbs.
@export var belt_at := Vector3(0.52, 0.0, 0.14)
## Seconds to move it from one to the other.
@export var move_time := 0.2

var _belted := 0.0
var _light := OmniLight3D.new()

@onready var _body: Node3D = $Body
@onready var _flame: Node3D = $Body/Flame


func _ready() -> void:
	add_to_group(&"moving_lights")
	process_physics_priority = 2 # After his body has moved.
	_light.light_color = light_color
	_light.light_energy = plain_energy
	_light.omni_range = light_range
	_light.omni_attenuation = 1.0
	var look := Look.running()
	fit_look(look != null and look.is_painted())


func _exit_tree() -> void:
	_tell_shaders(Vector3.ZERO, 0.0)


## A normal light would be baked into the rock where it happens to be, so in the painted
## looks it is not there at all.
func fit_look(painted: bool) -> void:
	if painted and _light.get_parent():
		_flame.remove_child(_light)
	elif not painted and _light.get_parent() == null:
		_flame.add_child(_light)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_light) and _light.get_parent() == null:
		_light.free()


## Where his right hand has to be.
func grip() -> Vector3:
	return hold_at


## Follows his torso, like everything else he holds.
func follow(torso: Transform3D) -> void:
	position = (torso * hold_at).lerp(torso * belt_at, smoothstep(0.0, 1.0, _belted))


func _physics_process(delta: float) -> void:
	var climbing := player.state == Player.State.CLIMB or (player.state == Player.State.SCRIPTED and _belted > 0.0)
	_belted = move_toward(_belted, 1.0 if climbing else 0.0, delta / move_time)
	# It is heavy: it hangs straight down, however he leans.
	_body.global_basis = Basis(Vector3.UP, player.visual.global_rotation.y)


func _process(_delta: float) -> void:
	_tell_shaders(_flame.get_global_transform_interpolated().origin, light_range if is_visible_in_tree() else 0.0)


## A range of 0 is no light.
func _tell_shaders(at: Vector3, reach: float) -> void:
	RenderingServer.global_shader_parameter_set(&"lantern_place", Vector4(at.x, at.y, at.z, reach))
	var tone := light_color.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"lantern_color", Vector3(tone.r, tone.g, tone.b) * light_energy)
