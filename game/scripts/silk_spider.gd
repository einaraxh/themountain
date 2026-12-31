class_name SilkSpider
extends Spitter
## High up on thin legs, shooting web at him. It has nothing to defend itself with: every
## blow takes three legs, so two of them kill it.


func _own_size() -> float:
	return 1.05


func _ready() -> void:
	brood = true
	super()
	extra_height = 0.4


func _build() -> void:
	var looks := BroodBody.new(BroodBody.Kind.SILK, visual)
	_body = looks.body
	_head = looks.head
	_legs = looks.legs


func _stare(size: float) -> void:
	BroodBody.stare(_head, size)


func legs_for(damage: int, _hard: bool) -> int:
	return maxi(damage, 3)
