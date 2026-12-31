extends LightBaker
## Also lets torches that were set out later light whoever moves about.

func tint_at(at: Vector3) -> Vector3:
	var total := super(at)
	for torch: Node3D in Engine.get_main_loop().get_nodes_in_group(&"torches"):
		var from: Vector3 = torch.flame()
		var share: float = 1.0 - at.distance_to(from) / torch.reach
		if share > 0.0 and (at.distance_to(from) < 0.8 or _hit(at, from + (at - from).normalized() * 0.5).is_empty()):
			total += _linear(torch.light_color) * share * share
	# Never brighter than the paint can take.
	return total / maxf(1.0, maxf(total.x, maxf(total.y, total.z)))
