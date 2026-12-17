class_name BuildingSection
extends VBoxContainer
## Everything about the selected building in one place: what it makes, its
## workers, its better version and the upgrades that improve it.

signal worker_added
signal worker_removed
signal improve_pressed

var _description := Label.new()
var _staff_row := HBoxContainer.new()
var _worker_label := Label.new()
var _remove_button := Button.new()
var _add_button := Button.new()
var _improve_button := Button.new()
var _upgrade_buttons: Dictionary[UpgradeDefinition, UpgradeButton] = {}


func setup(upgrades: Array[UpgradeDefinition], on_bought: Callable) -> void:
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

	_improve_button.focus_mode = Control.FOCUS_NONE
	_improve_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_improve_button.add_theme_font_size_override("font_size", 13)
	_improve_button.pressed.connect(improve_pressed.emit)
	add_child(_improve_button)
	for upgrade in upgrades:
		var button := UpgradeButton.new()
		button.setup(upgrade, on_bought)
		add_child(button)
		_upgrade_buttons[upgrade] = button


## [param next_tier_text] is empty if there is nothing better to rebuild into.
func refresh(sim: FarmSim, hex: Vector2i, description: String, next_tier_text: String) -> void:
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
	var upgrades := sim.get_upgrades_at(hex)
	for upgrade in _upgrade_buttons:
		_upgrade_buttons[upgrade].visible = upgrades.has(upgrade)
		_upgrade_buttons[upgrade].refresh(sim)
