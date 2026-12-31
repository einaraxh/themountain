@tool
class_name Valley
extends MeshInstance3D
## Distant scenery. Nobody ever gets here, so it is one cheap mesh and some cones.

const SIZE := 5200.0
const CELLS := 110
const FLOOR_Y := -220.0


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.0016
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var step := SIZE / CELLS
	for i in CELLS:
		for j in CELLS:
			var x := i * step - SIZE / 2.0
			var z := j * step - SIZE / 2.0
			var a := _point(noise, x, z)
			var b := _point(noise, x + step, z)
			var c := _point(noise, x + step, z + step)
			var d := _point(noise, x, z + step)
			for v: Vector3 in [a, b, c, a, c, d]:
				# Red marks where the river is allowed to be drawn.
				tool.set_color(Color(1.0 - smoothstep(1100.0, 1500.0, Vector2(v.x, v.z).length()), 0, 0))
				tool.add_vertex(v)
	tool.generate_normals()
	mesh = tool.commit()
	_plant_trees(noise)


func _point(noise: FastNoiseLite, x: float, z: float) -> Vector3:
	var distance := Vector2(x, z).length()
	var rise := smoothstep(750.0, 2000.0, distance)
	var ridge := noise.get_noise_2d(x, z) * 0.5 + 0.5
	var bank := smoothstep(30.0, 200.0, absf(x - _river(z)))
	return Vector3(x, FLOOR_Y + bank * ridge * 30.0 + rise * ridge * 560.0, z)


## Keep in step with river_center() in valley.gdshader.
func _river(z: float) -> float:
	return 330.0 + 95.0 * sin(z / 150.0) + 40.0 * sin(z / 61.0 + 1.0)


func _plant_trees(noise: FastNoiseLite) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 5.0
	cone.height = 20.0
	cone.radial_segments = 5
	cone.rings = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var spots: Array[Transform3D] = []
	while spots.size() < 900:
		var x := rng.randf_range(-900.0, 900.0)
		var z := rng.randf_range(-900.0, 900.0)
		if absf(x - _river(z)) < 40.0 or noise.get_noise_2d(x * 3.0, z * 3.0) < 0.1:
			continue
		var size := rng.randf_range(0.6, 1.4)
		var at := _point(noise, x, z) + Vector3.UP * 8.0 * size
		spots.append(Transform3D(Basis.from_scale(Vector3.ONE * size), at))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = cone
	multimesh.instance_count = spots.size()
	for i in spots.size():
		multimesh.set_instance_transform(i, spots[i])
		multimesh.set_instance_color(i, Color.BLACK)
	var trees := MultiMeshInstance3D.new()
	trees.multimesh = multimesh
	trees.material_override = material_override
	add_child(trees, false, Node.INTERNAL_MODE_BACK)
