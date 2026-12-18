class_name BuildingSection
extends VBoxContainer
## Everything about the selected building in one place: what it makes, its
## workers, its better version, the research that improves it and a way to take
## it down. Also shows fields.

signal worker_added
signal worker_removed
signal improve_pressed
## The supply route switch of a gathering building, or a craft building's
## button that routes everything in reach to it.
signal route_pressed
signal upgrade_pressed
signal demolish_confirmed

var _description := Label.new()
var _staff_row := HBoxContainer.new()
var _worker_label := Label.new()
var _remove_button := Button.new()
var _add_button := Button.new()
var _improve_button := Button.new()
var _route_button := Button.new()
var _upgrade_button := Button.new()
var _demolish_button := Button.new()
# The first press only asks, because there is no way back.
var _is_asking := false
var _shown_hex: Vector2i
var _research_buttons: Dictionary[ResearchDefinition, ResearchButton] = {}


func setup(all_research: Array[ResearchDefinition], on_bought: Callable) -> void:
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_description)

	_worker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remove_button.text = "-"
	_remove_button.pressed.connect(worker_removed.emit)
	_add_button.text = "+"
	_add_button.pressed.connect(worker_added.emit)
	_staff_row.add_child(_worker_label)
	for button: Button in [_remove_button, _add_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = 40.0
		_staff_row.add_child(button)
	add_child(_staff_row)

	_route_button.focus_mode = Control.FOCUS_NONE
	_route_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_route_button.add_theme_font_size_override("font_size", 13)
	_route_button.pressed.connect(route_pressed.emit)
	add_child(_route_button)

	_upgrade_button.focus_mode = Control.FOCUS_NONE
	_upgrade_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_upgrade_button.add_theme_font_size_override("font_size", 13)
	_upgrade_button.pressed.connect(upgrade_pressed.emit)
	add_child(_upgrade_button)

	_improve_button.focus_mode = Control.FOCUS_NONE
	_improve_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_improve_button.add_theme_font_size_override("font_size", 13)
	_improve_button.pressed.connect(improve_pressed.emit)
	add_child(_improve_button)
	for research in all_research:
		var button := ResearchButton.new()
		button.setup(research, on_bought)
		add_child(button)
		_research_buttons[research] = button

	_demolish_button.focus_mode = Control.FOCUS_NONE
	_demolish_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_demolish_button.add_theme_font_size_override("font_size", 13)
	_demolish_button.add_theme_color_override("font_color", Color("ff9a8a"))
	_demolish_button.pressed.connect(_on_demolish_pressed)
	_demolish_button.mouse_exited.connect(_stop_asking)
	add_child(_demolish_button)


## [param next_tier_text] is empty if there is nothing better to rebuild into,
## [param upgrade_text] if the building can't be upgraded, [param route_text] if
## it has no supply route button. A route text starting with "-" is shown
## without the dash and can't be pressed.
func refresh(sim: FarmSim, hex: Vector2i, amount: BuyAmount, description: String,
		upgrade_text: String, next_tier_text: String, demolish_text: String,
		route_text := "") -> void:
	_route_button.visible = not route_text.is_empty()
	_route_button.disabled = route_text.begins_with("-")
	_route_button.text = route_text.trim_prefix("-")
	_upgrade_button.visible = not upgrade_text.is_empty()
	_upgrade_button.text = upgrade_text
	_upgrade_button.disabled = sim.plan_upgrades(hex, amount).levels == 0
	if hex != _shown_hex:
		_shown_hex = hex
		_is_asking = false
	_demolish_button.text = ("Press again: " if _is_asking else "") + demolish_text
	_demolish_button.disabled = \
			sim.get_demolish_problem(hex) != FarmSim.DemolishProblem.NONE
	_description.text = description
	var workplace := sim.get_workplace(hex)
	_staff_row.visible = workplace != null
	if workplace != null:
		_worker_label.text = "Workers: %d" % workplace.worker_count
		if sim.farmsteads.has(hex) or sim.lumber_camps.has(hex):
			_worker_label.text += " (can use %d)" % sim.get_useful_worker_count(hex)
		_remove_button.disabled = workplace.worker_count == 0
		_add_button.disabled = sim.idle_worker_count == 0
	_improve_button.visible = not next_tier_text.is_empty()
	_improve_button.text = "Rebuild: " + next_tier_text
	_improve_button.disabled = not sim.can_improve(hex)
	var available := sim.get_research_at(hex)
	for research in _research_buttons:
		_research_buttons[research].visible = available.has(research)
		_research_buttons[research].refresh(sim, amount)


func _on_demolish_pressed() -> void:
	if _is_asking:
		_is_asking = false
		demolish_confirmed.emit()
	else:
		_is_asking = true
		_demolish_button.text = "Press again: " + _demolish_button.text


func _stop_asking() -> void:
	_is_asking = false
	_demolish_button.text = _demolish_button.text.trim_prefix("Press again: ")
