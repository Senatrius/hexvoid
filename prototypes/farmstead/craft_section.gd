class_name CraftSection extends VBoxContainer
## Panel section for one kind of production building: build it, staff it and see
## what it made. Builds its controls from the definition, so new kinds need no new
## UI.

signal build_pressed
signal worker_added
signal worker_removed

var _definition: BuildingDef
var _build_button := Button.new()
var _staff_row := StepperRow.new()


func setup(definition: BuildingDef) -> void:
	_definition = definition
	add_theme_constant_override("separation", 4)
	_build_button.focus_mode = Control.FOCUS_NONE
	_build_button.add_theme_font_size_override("font_size", 14)
	_build_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_button.pressed.connect(build_pressed.emit)
	add_child(_build_button)

	_staff_row.added.connect(worker_added.emit)
	_staff_row.removed.connect(worker_removed.emit)
	add_child(_staff_row)


func refresh(settlement: Settlement, is_placing: bool) -> void:
	var count := settlement.buildings.count(_definition)
	visible = settlement.construction.is_known(_definition) or count > 0
	_build_button.text = "Cancel placement" if is_placing else "%s (%s)" % [
			_definition.display_name, CostText.cost(
					settlement.construction.prices.get_building_cost(_definition))]
	_build_button.disabled = not is_placing and not settlement.construction.can_afford(_definition)

	_staff_row.visible = count > 0
	var stocks := PackedStringArray()
	for recipe in _definition.production.recipes:
		for resource in recipe.output:
			if settlement.storage.known.has(resource.id) or stocks.is_empty():
				stocks.append("%s: %s/%s" % [resource.display_name,
						CostText.amount(settlement.storage.get_amount(resource.id)),
						CostText.amount(settlement.storage.get_capacity(resource))])
	var workers := settlement.workforce.count_at(_definition)
	_staff_row.show_state("\n".join(stocks), workers > 0,
			settlement.workforce.get_idle_count() > 0, str(workers))
