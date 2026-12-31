extends Segment
## The mine hall: fills up with spiders, and fills up again once they are gone.

@export var spider_scene: PackedScene
@export var respawn_seconds := 5.0

## The size of the spider at each spot, from 1 to 4.
@export var sizes: Array[int] = [1, 1, 2, 3, 1, 2, 3, 4]

var _alive := 0


func _ready() -> void:
	super()
	_spawn()


func _spawn() -> void:
	for spot: Node3D in $SpiderSpawns.get_children():
		var spider: Spider = spider_scene.instantiate()
		spider.toughness = sizes[spot.get_index() % sizes.size()]
		spider.prey = player
		spider.position = spot.position
		spider.rotation.y = randf() * TAU
		spider.died.connect(_on_spider_died)
		add_child(spider)
		_alive += 1


func _on_spider_died() -> void:
	_alive -= 1
	if _alive == 0:
		hud.say("Quiet. More spiders in %d seconds." % roundi(respawn_seconds))
		await get_tree().create_timer(respawn_seconds, false).timeout
		_spawn()
