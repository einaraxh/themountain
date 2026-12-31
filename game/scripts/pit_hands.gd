extends WallHands
## In the quarry the dwarf also hangs from the crane (pit_crane.gd), which decides by itself what E
## does.

const Crane := preload("res://scripts/pit_crane.gd")


func _physics_process(delta: float) -> void:
	super(delta)
	if cargo and prompt.begins_with("E: put down"):
		prompt = "E: put it down"


func work(delta: float) -> void:
	if helm is Crane:
		helm.steer(self, delta)
	else:
		super(delta)


## Taking out another tool doesn't make him let go of the crane.
func empty() -> void:
	if not helm is Crane:
		super()
