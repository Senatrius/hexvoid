class_name CraftSection
extends VBoxContainer
## Panel section for one kind of craft building: build it, staff it, see its
## product and buy its upgrades. Builds its controls from the definition, so new
## kinds of building need no new UI.

signal build_pressed
signal worker_added
signal worker_removed
## The player opened this section's upgrade list.
signal expanded

var _definition: CraftBuildingDefinition
var _build_button := Button.new()
var _staff_row := HBoxContainer.new()
var _upgrades_toggle := Button.new()
var _remove_button := Button.new()
var _worker_label := Label.new()
var _add_button := Button.new()
var _upgrade_list := VBoxContainer.new()
var _upgrade_buttons: Dictionary[UpgradeDefinition, Button] = {}


func setup(definition: CraftBuildingDefinition, on_upgrade_pressed: Callable) -> void:
	_definition = definition
	add_theme_constant_override("separation", 4)
	for button: Button in [_build_button, _upgrades_toggle, _remove_button, _add_button]:
		button.focus_mode = Control.FOCUS_NONE
	_build_button.add_theme_font_size_override("font_size", 14)
	_build_button.pressed.connect(build_pressed.emit)
	add_child(_build_button)

	_upgrades_toggle.toggle_mode = true
	_upgrades_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrades_toggle.toggled.connect(_on_upgrades_toggled)
	_remove_button.text = "-"
	_remove_button.custom_minimum_size.x = 32.0
	_remove_button.pressed.connect(worker_removed.emit)
	_worker_label.custom_minimum_size.x = 28.0
	_worker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_button.text = "+"
	_add_button.custom_minimum_size.x = 32.0
	_add_button.pressed.connect(worker_added.emit)
	for control: Control in [_upgrades_toggle, _remove_button, _worker_label, _add_button]:
		_staff_row.add_child(control)
	add_child(_staff_row)

	_upgrade_list.visible = false
	add_child(_upgrade_list)
	for upgrade in definition.upgrades:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(on_upgrade_pressed.bind(definition, upgrade))
		_upgrade_list.add_child(button)
		_upgrade_buttons[upgrade] = button


func collapse() -> void:
	_upgrades_toggle.button_pressed = false


func refresh(sim: FarmSim, is_placing: bool) -> void:
	_build_button.text = "Cancel placement" if is_placing else "%s (%d food, %d wood)" % [
			_definition.display_name, sim.get_craft_building_cost(_definition),
			sim.get_craft_building_wood_cost(_definition)]
	_build_button.disabled = not is_placing and not sim.can_afford_craft_building(_definition)

	var is_built := sim.count_craft_buildings(_definition) > 0
	_staff_row.visible = is_built
	if not is_built:
		collapse()
	_upgrades_toggle.text = "%s: %d" % [
			_definition.product_name, sim.get_product_count(_definition)]
	_upgrades_toggle.tooltip_text = "Show or hide upgrades"
	_worker_label.text = str(sim.count_craft_workers(_definition))
	_remove_button.disabled = sim.count_craft_workers(_definition) == 0
	_add_button.disabled = sim.idle_worker_count == 0
	for upgrade in _upgrade_buttons:
		var button := _upgrade_buttons[upgrade]
		button.disabled = not sim.can_buy_upgrade(_definition, upgrade)
		button.text = _describe_upgrade(sim, upgrade)


func _describe_upgrade(sim: FarmSim, upgrade: UpgradeDefinition) -> String:
	var level := sim.get_upgrade_level(upgrade)
	var price := "done" if level >= upgrade.max_level else "%d %s" % [
			sim.get_upgrade_cost(upgrade), _definition.product_name.to_lower()]
	return "%s %d/%d (%s)\n%s" % [
			upgrade.display_name, level, upgrade.max_level, price, upgrade.description]


func _on_upgrades_toggled(is_open: bool) -> void:
	_upgrade_list.visible = is_open
	if is_open:
		expanded.emit()
