extends Segment
## The mountainside, with switches for the tricks that hide its base.

@export var flare_when_off := -0.12

@onready var cliff: Cliff = $Cliff
@onready var clouds: Node3D = $Clouds
@onready var environment: Environment = $WorldEnvironment.environment

var _fog := true
var _tapered := true
var _taper := 0.0
var _fog_density := 0.0
var _ledge_tapers := {}


func _ready() -> void:
	_taper = cliff.base_taper
	_fog_density = environment.fog_height_density
	for ledge: Ledge in find_children("*", "Ledge"):
		_ledge_tapers[ledge] = ledge.taper
	super()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fog"):
		_fog = not _fog
		environment.fog_height_density = _fog_density if _fog else 0.0
		hud.say("Height fog: %s" % on_off(_fog))
	elif event.is_action_pressed(&"toggle_clouds"):
		clouds.visible = not clouds.visible
		hud.say("Cloud sheets: %s" % on_off(clouds.visible))
	elif event.is_action_pressed(&"toggle_taper"):
		_tapered = not _tapered
		cliff.base_taper = _taper if _tapered else flare_when_off
		for ledge: Ledge in _ledge_tapers:
			ledge.taper = _ledge_tapers[ledge] if _tapered else 0.0
		LooseRock.cut_again.call_deferred()
		_look.refresh.call_deferred() # Once the rock has been rebuilt.
		hud.say("Base: %s" % ("tapers in" if _tapered else "flares out"))
	else:
		super(event)


func _exit_tree() -> void:
	# The environment is shared between visits, so leave it as it was.
	environment.fog_height_density = _fog_density
