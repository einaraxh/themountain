class_name SwingMark
extends MeshInstance3D
## The white crescent of a swing, as in a comic. It sweeps round, thins out and is
## gone. Only for show.

const PIECES := 28

@export var seconds := 0.2

var _age := 0.0
var _ink := ShaderMaterial.new()


## `side` is 1 for a swing from right to left, -1 for left to right.
static func show_on(player: Player, forward: Vector3, reach: float, degrees: float, side: float, slash: bool) -> void:
	var mark := SwingMark.new()
	mark.seconds = 0.28 if slash else 0.18
	mark.mesh = _crescent(reach * 0.85, degrees, 0.3)
	mark.set_meta(&"no_look", true)
	mark.cast_shadow = SHADOW_CASTING_SETTING_OFF
	mark._ink.shader = preload("res://shaders/swing.gdshader")
	mark.material_override = mark._ink
	player.add_child(mark)
	# Strikes slant, each the other way, and tip up towards the camera. The slash is wide and nearly level.
	var tilt := 0.12 if slash else 0.75
	var tip := 0.22 if slash else 0.45
	mark.basis = Basis.looking_at(forward, Vector3.UP) * Basis(Vector3.RIGHT, tip) \
			* Basis(Vector3.BACK, side * tilt) * Basis.from_scale(Vector3(side, 1, 1))
	mark.position = Vector3.UP * 0.05 if slash else Vector3.UP * 0.15


func _process(delta: float) -> void:
	_age += delta / seconds
	if _age >= 1.0:
		queue_free()
		return
	_ink.set_shader_parameter(&"age", _age)


## A flat sickle in front (-Z), thickest in the middle. UV.x runs along it, UV.y across.
static func _crescent(reach: float, degrees: float, thickness: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Array] = []
	for i in PIECES + 1:
		var t := float(i) / PIECES
		var a := deg_to_rad(lerpf(-degrees / 2.0, degrees / 2.0, t))
		var out := Vector3(-sin(a), 0, -cos(a))
		# Leans forward: the leading end is the thickest.
		var wide := thickness * reach * sin(PI * pow(t, 0.75))
		rows.append([out * (reach - wide), out * reach, t])
	for i in PIECES:
		for corner: Vector2i in [Vector2i(i, 0), Vector2i(i, 1), Vector2i(i + 1, 1), Vector2i(i, 0), Vector2i(i + 1, 1), Vector2i(i + 1, 0)]:
			tool.set_uv(Vector2(rows[corner.x][2], corner.y))
			tool.add_vertex(rows[corner.x][corner.y])
	return tool.commit()
