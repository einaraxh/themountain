class_name PulleyCog
extends WallCog
## The cog in a net, which the winch's hook takes hold of, see PulleyRig.

var _net := MeshInstance3D.new()


func _ready() -> void:
	super()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var made := FacetBuilder.new(2)
	WallBasket._color(made, Color(0.82, 0.24, 0.16))
	for i in 4:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0) * 0.55
		made.box(Transform3D(Basis.looking_at(Vector3(0, 1.0, 0) - way), (way + Vector3(0, 1.0, 0)) / 2.0), Vector3(0.05, 0.05, 1.15))
		made.box(Transform3D(Basis(Vector3.UP, TAU * i / 4.0), Vector3.DOWN * 0.14), Vector3(1.1, 0.05, 0.05))
	_net.mesh = made.to_mesh()
	_net.material_override = made.material()
	_net.set_meta(&"no_look", true)
	add_child(_net)


func start_at(at: Vector3) -> void:
	_net.show()
	global_transform = Transform3D(Basis.IDENTITY, at)
	_home = at


func to_back() -> void:
	_net.hide()
	super()


func put_down(at: Vector3) -> void:
	_net.show()
	super(at)
	global_basis = Basis.IDENTITY


func put_in(where: LoadSeat) -> void:
	_net.hide()
	super(where)
