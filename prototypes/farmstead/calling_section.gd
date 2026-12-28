class_name CallingSection extends VBoxContainer
## What a settlement away from home makes its living from, and what else its land
## would suit.

signal picked(calling: CallingDef)

var _title := Label.new()
# By calling, made once: a button that is made anew loses the click on it.
var _buttons: Dictionary[CallingDef, Button] = {}


func _init() -> void:
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_title)


func refresh(world: World) -> void:
	var settlement := world.current
	var calling := world.callings.get_calling(settlement.region)
	var choices := world.callings.get_choices(settlement.region)
	_title.text = "What will people here live from?" if calling == null \
			else "Calling: %s\n%s" % [calling.display_name, calling.description]
	for choice in choices:
		if not _buttons.has(choice):
			_add_button(choice)
	var cost := world.callings.get_cost(settlement.region)
	for choice in _buttons:
		var button := _buttons[choice]
		button.visible = choices.has(choice) and choice != calling
		button.disabled = not world.callings.can_take_up(choice, settlement)
		button.text = "%s\n%s" % [choice.display_name, choice.description] if calling == null \
				else "Become %s instead, for %s" % [
				choice.display_name.to_lower(), CostText.cost(cost)]


func _add_button(calling: CallingDef) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(picked.emit.bind(calling))
	add_child(button)
	_buttons[calling] = button
