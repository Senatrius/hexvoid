class_name StepperRow extends HBoxContainer
## A line of text with a minus and a plus button, and a number between them if there
## is one.

signal added
signal removed

const BUTTON_WIDTH := 34.0

var add_button := Button.new()
var remove_button := Button.new()

var _label := Label.new()
var _count_label := Label.new()


func _init() -> void:
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_count_label.custom_minimum_size.x = 28.0
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	remove_button.text = "-"
	remove_button.pressed.connect(removed.emit)
	add_button.text = "+"
	add_button.pressed.connect(added.emit)
	for button: Button in [remove_button, add_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = BUTTON_WIDTH
	for control: Control in [_label, remove_button, _count_label, add_button]:
		add_child(control)


func show_state(text: String, can_remove: bool, can_add: bool, count := "") -> void:
	_label.text = text
	_count_label.text = count
	_count_label.visible = not count.is_empty()
	remove_button.disabled = not can_remove
	add_button.disabled = not can_add
