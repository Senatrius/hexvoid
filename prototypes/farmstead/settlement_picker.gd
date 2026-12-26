class_name SettlementPicker extends OptionButton
## Names the settlement on screen and switches to another one. Only there once
## there is more than one.

signal picked(settlement: Settlement)

var _shown: Array[Settlement] = []


func _ready() -> void:
	visible = false
	item_selected.connect(func(index: int) -> void: picked.emit(_shown[index]))


func refresh(world: World) -> void:
	visible = world.settlements.size() > 1
	if _shown != world.settlements:
		_shown = world.settlements.duplicate()
		clear()
		for settlement in _shown:
			add_item(world.get_settlement_name(settlement))
	selected = _shown.find(world.current)
