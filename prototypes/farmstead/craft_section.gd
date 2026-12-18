class_name CraftSection
extends VBoxContainer
## Panel section for one kind of craft building: build it, staff it and see how
## much it made. Builds its controls from the definition, so new kinds of
## building need no new UI.

signal build_pressed
signal worker_added
signal worker_removed

var _definition: CraftBuildingDefinition
var _build_button := Button.new()
var _staff_row := HBoxContainer.new()
var _product_label := Label.new()
var _remove_button := Button.new()
var _worker_label := Label.new()
var _add_button := Button.new()


func setup(definition: CraftBuildingDefinition) -> void:
	_definition = definition
	add_theme_constant_override("separation", 4)
	for button: Button in [_build_button, _remove_button, _add_button]:
		button.focus_mode = Control.FOCUS_NONE
	_build_button.add_theme_font_size_override("font_size", 14)
	_build_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_button.pressed.connect(build_pressed.emit)
	add_child(_build_button)

	_product_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remove_button.text = "-"
	_remove_button.custom_minimum_size.x = 32.0
	_remove_button.pressed.connect(worker_removed.emit)
	_worker_label.custom_minimum_size.x = 28.0
	_worker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_button.text = "+"
	_add_button.custom_minimum_size.x = 32.0
	_add_button.pressed.connect(worker_added.emit)
	for control: Control in [_product_label, _remove_button, _worker_label, _add_button]:
		_staff_row.add_child(control)
	add_child(_staff_row)


func refresh(sim: FarmSim, is_placing: bool) -> void:
	_build_button.text = "Cancel placement" if is_placing else "%s (%s)" % [
			_definition.display_name, CostText.cost(sim.get_craft_building_cost(_definition),
			sim.get_craft_building_wood_cost(_definition),
			sim.get_materials(ResearchDefinition.Place.CRAFT_BUILDINGS, _definition))]
	_build_button.disabled = not is_placing and not sim.can_afford_craft_building(_definition)

	_staff_row.visible = sim.count_craft_buildings(_definition) > 0
	_product_label.text = "%s: %s/%s" % [_definition.product_name,
			CostText.amount(sim.get_product_count(_definition)),
			CostText.amount(sim.get_storage(_definition))]
	_worker_label.text = str(sim.count_craft_workers(_definition))
	_remove_button.disabled = sim.count_craft_workers(_definition) == 0
	_add_button.disabled = sim.idle_worker_count == 0
