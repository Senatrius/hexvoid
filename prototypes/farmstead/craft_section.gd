class_name CraftSection
extends VBoxContainer
## Panel section for one kind of craft building: build it, see its product and
## buy its upgrades. Builds its controls from the definition, so new kinds of
## building need no new UI.

signal build_pressed

var _definition: CraftBuildingDefinition
var _build_button := Button.new()
var _stock_label := Label.new()
var _upgrade_buttons: Dictionary[UpgradeDefinition, Button] = {}


func setup(definition: CraftBuildingDefinition, on_upgrade_pressed: Callable) -> void:
	_definition = definition
	add_theme_constant_override("separation", 6)
	_build_button.custom_minimum_size.y = 36.0
	_build_button.pressed.connect(build_pressed.emit)
	add_child(_build_button)
	add_child(_stock_label)
	for upgrade in definition.upgrades:
		var button := Button.new()
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(on_upgrade_pressed.bind(definition, upgrade))
		add_child(button)
		_upgrade_buttons[upgrade] = button


func refresh(sim: FarmSim, is_placing: bool) -> void:
	_build_button.text = "Cancel placement" if is_placing else "%s (%d food, %d wood)" % [
			_definition.display_name, sim.get_craft_building_cost(_definition),
			sim.get_craft_building_wood_cost(_definition)]
	_build_button.disabled = not is_placing and not sim.can_afford_craft_building(_definition)

	var is_built := sim.count_craft_buildings(_definition) > 0
	_stock_label.visible = is_built
	_stock_label.text = "%s: %d" % [_definition.product_name, sim.get_product_count(_definition)]
	for upgrade in _upgrade_buttons:
		var button := _upgrade_buttons[upgrade]
		button.visible = is_built
		button.disabled = not sim.can_buy_upgrade(_definition, upgrade)
		button.text = _describe_upgrade(sim, upgrade)


func _describe_upgrade(sim: FarmSim, upgrade: UpgradeDefinition) -> String:
	var level := sim.get_upgrade_level(upgrade)
	var price := "done" if level >= upgrade.max_level else "%d %s" % [
			sim.get_upgrade_cost(upgrade), _definition.product_name.to_lower()]
	return "%s %d/%d (%s)\n%s" % [
			upgrade.display_name, level, upgrade.max_level, price, upgrade.description]
