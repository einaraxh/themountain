class_name SawGoods
extends Cog
## What comes out of the saw machine: a cog or a wheel. He carries it on his back like any
## other cog. A wheel counts as one too, so a lift that must not take it has to ask `goods`.

var goods: Dictionary = SawShapes.GOODS[0]


static func create(what: Dictionary, for_player: Player) -> SawGoods:
	var made := SawGoods.new()
	made.goods = what
	made.player = for_player
	return made


## Not `super()`: that would build the painted cog as well.
func _ready() -> void:
	add_to_group(&"usable")
	SawShapes.finished(self, goods)


func offer(hands: Hands) -> String:
	return super(hands).replace("the cog", "the %s" % goods.title)
