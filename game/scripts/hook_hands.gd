class_name HookHands
extends WallHands
## In the quarry the dwarf also hangs from the crane (HookCrane), which decides by itself what E
## does. Heavy loads are only ever put down, never thrown.


func _physics_process(delta: float) -> void:
	super(delta)
	if cargo and prompt.begins_with("E: put down"):
		prompt = "E: put it down"


func work(delta: float) -> void:
	if helm is HookCrane:
		helm.steer(self, delta)
	else:
		super(delta)


## Taking out another tool doesn't make him let go of the crane.
func empty() -> void:
	if not helm is HookCrane:
		super()
