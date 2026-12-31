extends Segment
## A dark corridor made with the cave tools, to try out torches in. He has nothing with him but
## those. The corridor is the node Cave, a scene in maps/.

const TorchLook := preload("res://scripts/torch_look.gd")
const TorchTool := preload("res://scripts/torch_tool.gd")
const Torch := preload("res://scripts/torch.gd")
## As many as MOST in torch_rock.gdshader.
const MOST := 24
## The cosine of 40 degrees.
const CREASE := 0.77

@export var wall_tile: Texture2D
@export var floor_tile: Texture2D
## Metres into the corridor where he begins.
@export var begins := 5.0

var tool: TorchTool
var _sights := Texture2DArray.new()

@onready var cave: CaveMap = $Cave


func _init() -> void:
	_look.free()
	_look = TorchLook.new()


func _ready() -> void:
	cave.lined = false
	cave.ropes.visible = false
	cave.paint.shader = preload("res://shaders/torch_rock.gdshader")
	cave.paint.set_shader_parameter(&"wall_tile", CaveMap.with_far(wall_tile))
	cave.paint.set_shader_parameter(&"floor_tile", CaveMap.with_far(floor_tile))
	_round_off(cave.get_child(-1, true).get_node(^"Skin").get_child(0))
	for ground in cave.grounds:
		_round_off(ground.get_child(0))
	for body in cave.solids:
		body.add_to_group(&"no_climb")
		body.add_to_group(&"walkable")
	var blank: Array[Image] = []
	for i in MOST:
		blank.append(Image.create_empty(Torch.SIGHT.x, Torch.SIGHT.y, false, Image.FORMAT_RH))
	_sights.create_from_images(blank)
	cave.paint.set_shader_parameter(&"sight", _sights)

	var way: CaveTunnel = cave.tunnels()[0]
	var here := way.at(begins)
	var ahead := way.at(begins + 2.0) - here
	var turn := atan2(-ahead.x, -ahead.z)
	var ground := Vector3(here.x, way.floor_at(begins), here.z)
	player.place(Transform3D(Basis(Vector3.UP, turn), ground + Vector3.UP * (Player.HALF_HEIGHT + 0.4)))
	player.visual.rotation.y = turn
	super()
	rig.snap_behind()
	player.leave_tools()
	tool = TorchTool.new()
	player.learn(tool)
	hud.say("Look where the torch should go and click", 6.0)
	tool.placed.connect(func(_torch: Node3D) -> void: _tell_sights())


## The light falls as on round rock: every corner looks the average way of the faces round it. Where
## two faces meet at more than CREASE it stays sharp, so that slabs and cracks show.
func _round_off(rock: MeshInstance3D) -> void:
	var made := rock.mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
	var normals := PackedVector3Array()
	var around := {}
	for i in range(0, corners.size(), 3):
		var out := (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i])
		for k in 3:
			around.get_or_add(corners[i + k], []).append(out)
	for i in corners.size():
		var own: Vector3 = around[corners[i]][0]
		var from := i - i % 3
		own = (corners[from + 2] - corners[from]).cross(corners[from + 1] - corners[from])
		var sum := Vector3.ZERO
		for out: Vector3 in around[corners[i]]:
			if out.normalized().dot(own.normalized()) > CREASE:
				sum += out
		normals.append(sum.normalized())
	made[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	rock.mesh = mesh


## Each torch's layer is its number among those that burn.
func _tell_sights() -> void:
	var all := get_tree().get_nodes_in_group(&"torches")
	for i in mini(all.size(), MOST):
		_sights.update_layer(all[i].sight, i)


var _burning := 0

func _process(_delta: float) -> void:
	var all := get_tree().get_nodes_in_group(&"torches")
	if all.size() < _burning:
		_tell_sights() # One was taken, and those after it have moved up.
	_burning = all.size()
	var places := PackedVector4Array()
	places.resize(MOST)
	for i in mini(all.size(), MOST):
		var at: Vector3 = all[i].flame()
		places[i] = Vector4(at.x, at.y, at.z, all[i].reach_now())
	cave.paint.set_shader_parameter(&"torches", places)
	cave.paint.set_shader_parameter(&"torch_count", mini(all.size(), MOST))
