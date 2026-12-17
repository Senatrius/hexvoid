class_name BuyAmountPicker
extends HBoxContainer
## Chooses how much one press on research or an upgrade buys.

signal changed

const CHOICES: Array[String] = ["Buy 1", "Buy 5", "Buy 10", "Buy max", "Spend %"]
const LEVELS: Array[int] = [1, 5, 10, 0]

var _choice := OptionButton.new()
var _percent := SpinBox.new()


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_choice.focus_mode = Control.FOCUS_NONE
	_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice.add_theme_font_size_override("font_size", 13)
	for text in CHOICES:
		_choice.add_item(text)
	_choice.tooltip_text = "How much one press on research or an upgrade buys"
	_choice.item_selected.connect(func(_index: int) -> void: _on_changed())
	add_child(_choice)
	_percent.min_value = 1
	_percent.max_value = 100
	_percent.step = 1
	_percent.value = 25
	_percent.suffix = "%"
	_percent.tooltip_text = "Spend at most this share of the stock on each press"
	_percent.value_changed.connect(func(_value: float) -> void: _on_changed())
	add_child(_percent)
	_on_changed()


func get_amount() -> BuyAmount:
	if _choice.selected < LEVELS.size():
		return BuyAmount.levels(LEVELS[_choice.selected])
	return BuyAmount.share_of_stock(_percent.value / 100.0)


func _on_changed() -> void:
	_percent.visible = _choice.selected >= LEVELS.size()
	changed.emit()
