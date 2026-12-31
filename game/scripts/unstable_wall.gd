class_name UnstableWall
extends Node3D
## A tall, tempting wall that comes apart from being hammered on. Every blow loosens it a
## little for good, and with scrap pitons, which sit close together, it takes far too many
## to get to the top. Better gear, with fewer blows and longer reach, will make it.

const OUT := Vector3(0.966, 0.0, 0.259)
## The foot of the wall, and the ledge at the top with something behind it.
const FOOT := Vector3(-95.4, 3.0, -22.0)
const HIGH := 13.5
const WIDE := 9.0
const NICHE := Vector3(-95.6, 17.2, -22.1)

var rock := LooseRock.new()


func build(land: BasinLand) -> void:
	var ground := land.on(FOOT.x + OUT.x * 1.5, FOOT.z + OUT.z * 1.5).y - 1.0
	var side := Vector3.UP.cross(OUT)
	# LooseRock cuts its patch out of a wall made by a plain FacetBuilder.
	var wall := FacetBuilder.new(12)
	wall.top_color = BasinLand.PALE.lightened(0.05)
	var columns := 7
	var rows := 9
	var points: Array[PackedVector3Array] = []
	var top := NICHE.y - 0.35
	for r in rows + 1:
		var row := PackedVector3Array()
		for c in columns + 1:
			var x := (float(c) / columns - 0.5) * (WIDE + 3.0)
			var y := lerpf(ground, top, float(r) / rows)
			var bulge := 0.9 * (1.0 - pow(absf(x) / (WIDE / 2.0 + 1.5), 3.0)) + BasinPlan.noise(x * 30.0, y * 22.0) * 0.7 + (1.0 - float(r) / rows) * 0.8
			if c == 0 or c == columns:
				bulge = -4.0
			row.append(Vector3(FOOT.x, y, FOOT.z) + side * x + OUT * bulge)
		points.append(row)
	for r in rows:
		for c in columns:
			var tone := BasinLand.PALE.lerp(Color(0.80, 0.60, 0.44), 0.3 + 0.35 * sin(r * 2.3))
			wall.side_color = tone
			wall.quad(points[r][c], points[r][c + 1], points[r + 1][c + 1], points[r + 1][c], OUT)
	for c in columns:
		wall.tri(points[rows][c], points[rows][c + 1], NICHE - OUT * 5.0, Vector3.UP)
	wall.commit(self)
	add_to_group(&"climbable")
	rock.size = Vector2(WIDE, top - ground - 1.6)
	rock.transform = Transform3D(Basis(side, Vector3.UP, OUT), Vector3(FOOT.x, (ground + top) / 2.0 + 0.6, FOOT.z) + OUT * 0.6)
	rock.patience = 75.0
	# A scrap piton takes three perfect blows and the top is at least two pitons away. Six
	# blows and the time it takes to climb are more than it stands. One blow each would do.
	rock.blow_shakes = [0.4, 0.22, 0.16]
	rock.settle_time = 100000.0
	rock.bare_time = 14.0
	add_child(rock)
