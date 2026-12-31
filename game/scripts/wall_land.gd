@tool
class_name WallLand
extends HighBasinLand
## The land around the first wall of the mountain: the high basin as it is in the model
## viewer, but with a wall that can be climbed. The arch, the height and the places of the
## ledges are the same. Pale rock holds pitons, everything else does not.
##
## Everything on the wall is told as Z along it (more is to the right) and the height.

enum { FIRST, SECOND, HALFWAY, FOURTH, TINY }

## Z of the middle, height, half the width, and how far it sticks out.
const STEPS: Array[Vector4] = [Vector4(-49, 24.5, 4.4, 4.0), Vector4(-32, 32.0, 4.2, 3.7), Vector4(-11, 38.0, 8.5, 5.4), Vector4(-27, 46.0, 3.4, 3.6), Vector4(-57, 38.5, 1.8, 2.6)]
## The pale lanes that hold pitons. The last two are the short, steep way.
const LANES: Array[Array] = [
	[Vector2(-47, 17.0), Vector2(-48.5, 24.5)], [Vector2(-46.5, 25.4), Vector2(-34, 32.0)], [Vector2(-31, 33.0), Vector2(-18.5, 38.0)],
	[Vector2(-17, 39.0), Vector2(-25.5, 46.0)], [Vector2(-28, 47.0), Vector2(-37, 52.5)],
	[Vector2(-51.5, 25.4), Vector2(-57, 38.5)], [Vector2(-57, 39.4), Vector2(-52, 52.5)],
]
const LANE_WIDE := 2.1
const TOP := HIGH_VALLEY
## A ledge thins out downwards over this many times its depth.
const TAPER := 3.2
const GRID := 1.5

## Only the wall, to stand beside other land that has the same origin, seed and roughness.
## Set it before this goes into the scene.
@export var alone := false


func rebuild() -> void:
	if alone:
		_queued = false
		_noise.seed = shape_seed
		_noise.frequency = 0.02
		_build_wall()
		return
	super()
	for title: String in ["Ground", "Rock", "Buildings"]:
		_part(title).add_to_group(&"no_climb")
	_build_wall()


## Where the bare wall stands, as X, without its ledges.
func wall_x(z: float, y: float) -> float:
	return _face_x(z, y)


## How far a ledge sticks out at its edge, at a place along it. Goes to nothing at its sides.
func depth(which: int, z: float) -> float:
	var step := STEPS[which]
	var side := absf(z - step.x)
	if side <= step.z:
		return step.w * (1.0 - 0.2 * pow(side / step.z, 4.0))
	return maxf(step.w * 0.8 - (side - step.z), 0.0)


## A place on a ledge, `inward` from its edge. Below 0 it is in the air beside it.
func at_edge(which: int, z: float, inward: float) -> Vector3:
	var y := STEPS[which].y
	return Vector3(_face_x(z, y) - depth(which, z) + inward, y, z)


func at_top(z: float, inward: float) -> Vector3:
	return Vector3(_face_x(z, TOP) + inward, TOP, z)


func at_foot(z: float, out: float) -> Vector3:
	return Vector3(_face_x(z, ENTRANCE) - out, ENTRANCE + 0.05, z)


func _is_pale(p: Vector3) -> bool:
	for lane in LANES:
		if Geometry2D.get_closest_point_to_segment(Vector2(p.z, p.y), lane[0], lane[1]).distance_to(Vector2(p.z, p.y)) < LANE_WIDE:
			return true
	return false


func _build_wall() -> void:
	var pale := FacetBuilder.new(shape_seed)
	pale.side_color = PALE
	pale.top_color = PALE
	var dark := FacetBuilder.new(shape_seed + 1)
	var across := roundi((FACE.y - FACE.x) / GRID)
	var up := roundi((TOP - 14.0) / GRID)
	_net(pale, dark, across, up, func(i: int, k: int) -> Vector3:
		var z := lerpf(FACE.x, FACE.y, float(i) / across)
		var y := lerpf(14.0, TOP, float(k) / up)
		return Vector3(_face_x(z, y), y, z))
	dark.top_color = HEATH
	for i in across:
		var a := at_top(lerpf(FACE.x, FACE.y, float(i) / across), 0.0)
		var b := at_top(lerpf(FACE.x, FACE.y, float(i + 1) / across), 0.0)
		dark.quad(a, b, Vector3(122.2, TOP, b.z), Vector3(122.2, TOP, a.z), Vector3.UP)
	for which in STEPS.size():
		_build_step(pale, dark, which)
	pale.commit(_part("PaleWall"))
	_part("PaleWall").add_to_group(&"climbable")
	dark.commit(_part("DarkWall"))
	_part("DarkWall").add_to_group(&"no_climb")


func _net(pale: FacetBuilder, dark: FacetBuilder, across: int, up: int, point: Callable) -> void:
	dark.side_color = ROCK.darkened(0.12)
	dark.top_color = dark.side_color
	for k in up:
		for i in across:
			var a: Vector3 = point.call(i, k)
			var b: Vector3 = point.call(i + 1, k)
			var c: Vector3 = point.call(i + 1, k + 1)
			var d: Vector3 = point.call(i, k + 1)
			for corners: Array in [[a, b, c], [a, c, d]]:
				var rock := pale if _is_pale((corners[0] + corners[1] + corners[2]) / 3.0) else dark
				rock.tri(corners[0], corners[1], corners[2], Vector3.LEFT)


## A flat top, and rock under it that runs back into the wall.
func _build_step(pale: FacetBuilder, dark: FacetBuilder, which: int) -> void:
	var step := STEPS[which]
	var half := step.z + step.w * 0.8 + 0.3
	var tall := step.w * TAPER
	var across := roundi(half * 2.0 / 1.2)
	var up := maxi(roundi(tall / GRID), 3)
	_net(pale, dark, across, up, func(i: int, k: int) -> Vector3:
		var z := step.x + lerpf(-half, half, float(i) / across)
		var share := float(k) / up
		var y := step.y - tall * (1.0 - share)
		# Its rim starts a little inside the wall, so that there is no gap.
		return Vector3(_face_x(z, y) - depth(which, z) * share + (0.0 if i > 0 and i < across and k > 0 else 0.4), y, z))
	dark.top_color = GRASS if which == HALFWAY else ROCK.lightened(0.2)
	for i in across:
		var a := at_edge(which, step.x + lerpf(-half, half, float(i) / across), 0.0)
		var b := at_edge(which, step.x + lerpf(-half, half, float(i + 1) / across), 0.0)
		dark.quad(a, b, Vector3(119.0, step.y, b.z), Vector3(119.0, step.y, a.z), Vector3.UP)


# --- What the model has here and this map does not ------------------------------------

func _face(_rock_builder: FacetBuilder) -> void:
	pass


func _other_buildings(build: FacetBuilder) -> void:
	_paint(build, TIMBER)
	_beam(build, Vector3(-83.5, 35.6, -166), Vector3(-68.5, 35.6, -163), 3.0, 3.0)


func _build_marks() -> void:
	pass
